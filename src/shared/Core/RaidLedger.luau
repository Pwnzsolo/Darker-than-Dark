--!strict
-- Item ownership rules for raids, on top of session-locked player profiles.
-- Port of the Go ledger's guarantees (docs/specs/SPEC_ITEM_LEDGER.md) to Roblox:
--   * every item has a unique id (uid) and lives in exactly one profile;
--   * queueing marks the loadout as in a raid; extraction moves carried items to the extractor;
--   * dead players lose everything still marked for the raid when it closes;
--   * a crashed raid returns marked items and grants nothing (D-007);
--   * when an item moves between two profiles, the giver's profile is saved before the receiver's,
--     so a crash between the two saves can lose that item but can never duplicate it. The same goes for
--     units moved from one player's stack to another's (merged).
-- Pure logic: no Roblox services. The game uses `escrow` and the types. Instead of saving the giver first it claims
-- what changed hands (Core/RaidClaims, D-046), because the giver's save may be on another server by then.

local RaidLedger = {}

export type Item = {
	uid: string,
	templateId: string,
	rarity: number,
	quantity: number,
	affixes: { [string]: number }?,
	wear: number?, -- durability used up; nil when as new (Core/Upgrade)
	raid: string?, -- raid id while the item is escrowed
}

export type Profile = {
	userId: number,
	items: { [string]: Item },
	activeRaid: string?,
}

export type MintBudget = { [number]: number } -- rarity -> max new items this raid may create

export type Raid = {
	id: string,
	players: { [number]: boolean },
	extracted: { [number]: boolean },
	owners: { [string]: number }, -- uid -> userId currently holding it (raid pool)
	mintUsed: { [number]: number },
	mintBudget: MintBudget,
	closed: boolean,
	quarantine: { Item },
	flags: { string },
	drained: { [number]: boolean }, -- players with units now in someone else's stack: not saved yet
}

export type SavePlan = { number } -- userIds in the order their profiles must be saved

local function count(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end
RaidLedger.count = count

function RaidLedger.newRaid(id: string, budget: MintBudget): Raid
	return {
		id = id,
		players = {},
		extracted = {},
		owners = {},
		mintUsed = {},
		mintBudget = budget,
		closed = false,
		quarantine = {},
		flags = {},
		drained = {},
	}
end

-- Lanternhold, before teleport: mark the chosen items as in this raid. An item left behind in an
-- earlier raid that is still running is refused: someone there may yet loot it.
function RaidLedger.escrow(profile: Profile, raidId: string, uids: { string }): (boolean, string?)
	if profile.activeRaid ~= nil then
		return false, "already_in_raid"
	end
	local seen = {}
	for _, uid in uids do
		local it = profile.items[uid]
		if not it or seen[uid] then
			return false, "not_owned"
		end
		if it.raid ~= nil then
			return false, "item_in_raid"
		end
		seen[uid] = true
	end
	for _, uid in uids do
		profile.items[uid].raid = raidId
	end
	profile.activeRaid = raidId
	return true, nil
end

-- Raid server, when a player's profile loads: register their escrowed items in the raid pool.
function RaidLedger.join(raid: Raid, profile: Profile): (boolean, string?)
	if raid.closed then
		return false, "raid_closed"
	end
	if profile.activeRaid ~= raid.id then
		return false, "wrong_raid"
	end
	raid.players[profile.userId] = true
	for uid, it in profile.items do
		if it.raid == raid.id then
			if raid.owners[uid] ~= nil and raid.owners[uid] ~= profile.userId then
				table.insert(raid.flags, "duplicate_uid_on_join:" .. uid)
				return false, "duplicate_uid"
			end
			raid.owners[uid] = profile.userId
		end
	end
	return true, nil
end

-- Stacks. Core/Inventory moves the units; these record it. Items the raid server minted are not in the
-- pool until someone extracts with them, and need no record.

local function dropIfEmpty(raid: Raid, owner: Profile?, item: Item)
	if owner and item.quantity <= 0 then
		owner.items[item.uid] = nil
		raid.owners[item.uid] = nil
	end
end

-- Units went from one stack to another. If the first belonged to another player, that player is saved
-- before anyone who might now have the units.
function RaidLedger.merged(raid: Raid, profiles: { [number]: Profile }, from: Item, to: Item)
	local fromId = raid.owners[from.uid]
	if fromId ~= nil then
		if raid.owners[to.uid] ~= fromId then
			raid.drained[fromId] = true
		end
		dropIfEmpty(raid, profiles[fromId], from)
	end
end

-- A stack was split: the new part belongs to the same player. Refused if the uid is taken.
function RaidLedger.split(raid: Raid, profiles: { [number]: Profile }, from: Item, new: Item): boolean
	local ownerId = raid.owners[from.uid]
	if ownerId == nil then
		return true
	end
	local owner = profiles[ownerId]
	if raid.owners[new.uid] ~= nil or owner.items[new.uid] ~= nil then
		table.insert(raid.flags, "split_duplicate:" .. new.uid)
		return false
	end
	owner.items[new.uid] = new
	raid.owners[new.uid] = ownerId
	return true
end

-- Units were used up (a potion, a key).
function RaidLedger.spent(raid: Raid, profiles: { [number]: Profile }, item: Item)
	local ownerId = raid.owners[item.uid]
	if ownerId ~= nil then
		dropIfEmpty(raid, profiles[ownerId], item)
	end
end

-- Raid server, on extraction. `profiles` holds every loaded profile in the raid.
-- carried: uids of raid-pool items leaving with the extractor (their own or looted).
-- minted: items found in the raid (new uids), checked against the raid's mint budget.
-- Returns the order in which profiles must be saved.
function RaidLedger.extract(
	raid: Raid,
	profiles: { [number]: Profile },
	userId: number,
	carried: { string },
	minted: { Item }
): (boolean, string?, SavePlan?)
	if raid.closed then
		return false, "raid_closed", nil
	end
	if not raid.players[userId] then
		return false, "not_in_raid", nil
	end
	if raid.extracted[userId] then
		return false, "already_extracted", nil
	end
	local extractor = profiles[userId]
	-- Validate everything before changing anything.
	local seen = {}
	for _, uid in carried do
		if seen[uid] or raid.owners[uid] == nil then
			table.insert(raid.flags, "bad_carry:" .. uid)
			return false, "item_not_in_raid", nil
		end
		local owner = profiles[raid.owners[uid]]
		if not owner or not owner.items[uid] or owner.items[uid].raid ~= raid.id then
			table.insert(raid.flags, "carry_state_mismatch:" .. uid)
			return false, "item_not_in_raid", nil
		end
		seen[uid] = true
	end
	for _, it in minted do
		if seen[it.uid] or raid.owners[it.uid] ~= nil or extractor.items[it.uid] ~= nil then
			table.insert(raid.flags, "minted_duplicate:" .. it.uid)
			return false, "duplicate_uid", nil
		end
		seen[it.uid] = true
	end

	-- Move carried items. Givers (other players) must be saved first.
	local givers: { [number]: boolean } = {}
	for _, uid in carried do
		local fromId = raid.owners[uid]
		local from = profiles[fromId]
		local it = from.items[uid]
		from.items[uid] = nil
		it.raid = nil
		extractor.items[uid] = it
		raid.owners[uid] = nil
		if fromId ~= userId then
			givers[fromId] = true
		end
	end
	for _, it in minted do
		local used = raid.mintUsed[it.rarity] or 0
		it.raid = nil
		if used >= (raid.mintBudget[it.rarity] or 0) then
			table.insert(raid.quarantine, it)
			table.insert(raid.flags, "mint_over_budget:" .. it.uid)
		else
			raid.mintUsed[it.rarity] = used + 1
			extractor.items[it.uid] = it
		end
	end
	-- Anything of the extractor's still marked for this raid was left behind: it stays in the pool
	-- (others may loot it) and is removed at close.
	extractor.activeRaid = nil
	raid.extracted[userId] = true

	-- Units from these players' stacks may be leaving in someone else's.
	for drainedId in raid.drained do
		if drainedId ~= userId then
			givers[drainedId] = true
		end
	end
	raid.drained = {}

	local plan: SavePlan = {}
	for giverId in givers do
		table.insert(plan, giverId)
	end
	table.sort(plan)
	table.insert(plan, userId)
	return true, nil, plan
end

-- Raid server, normal end: everything still marked for this raid is destroyed.
function RaidLedger.close(raid: Raid, profiles: { [number]: Profile }): number
	local destroyed = 0
	for _, p in profiles do
		for uid, it in p.items do
			if it.raid == raid.id then
				p.items[uid] = nil
				destroyed += 1
			end
		end
		if p.activeRaid == raid.id then
			p.activeRaid = nil
		end
	end
	raid.owners = {}
	raid.closed = true
	return destroyed
end

-- Lanternhold, when a profile loads: any item still marked for a raid that no longer exists
-- (the server crashed) goes back to normal; nothing new is granted (D-007). This also covers items an
-- extracted player left behind in a raid that later crashed.
function RaidLedger.recover(profile: Profile, raidAlive: (string) -> boolean): number
	local returned = 0
	local alive: { [string]: boolean } = {}
	for _, it in profile.items do
		local raidId = it.raid
		if raidId ~= nil then
			if alive[raidId] == nil then
				alive[raidId] = raidAlive(raidId)
			end
			if not alive[raidId] then
				it.raid = nil
				returned += 1
			end
		end
	end
	if profile.activeRaid ~= nil and not raidAlive(profile.activeRaid) then
		profile.activeRaid = nil
	end
	return returned
end

return RaidLedger
