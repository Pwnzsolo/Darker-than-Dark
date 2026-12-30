--!strict
-- Gear between the village and a raid: what a player takes in, and what comes back out. Pure: no Roblox services.
--
-- `enter` marks the loadout (worn, belt, keyring) as in the raid and gives the raid copies to play with; the
-- marked items keep their place in the stash. `leave` settles up from what the player really carries out: their own
-- things are unmarked, anything else they carry is theirs now, and what they don't carry is gone. A thing that
-- changed hands is one table in one inventory, so only the player who carries it out can keep it.
--
-- In the beginners' dungeon everything they fight with is lent: their own things stay at home, and what is lent goes
-- back afterwards whoever carries it. Only what they found is theirs, so there is nothing to lose.
--
-- What happens to those marks when a save fails or the server crashes is up to Core/RaidClaims and Core/Saves (D-046).
local Belt = require("./Belt")
local HubModel = require("./HubModel")
local Inventory = require("./Inventory")
local Merchant = require("./Merchant")
local Profile = require("./Profile")
local RaidLedger = require("./RaidLedger")

local Carry = {}

-- `slot` is an equipment slot; without one the item goes on the belt.
export type Kit = { { slot: string?, template: string, quantity: number? } }

-- Nothing saved yet: an empty stash and no gold.
function Carry.new(userId: number, classId: string, db: HubModel.Db): HubModel.Hub
	local profile = Profile.new(userId, db.profile)
	profile.classId = classId
	return HubModel.open(profile, db)
end

local WORN, COMMON = 0, 1

local function copyItem(item: RaidLedger.Item): any
	local out: any = table.clone(item)
	out.affixes = if item.affixes then table.clone(item.affixes) else nil
	out.raid = nil
	return out
end

-- Someone without a weapon is lent the basic kit.
function Carry.needsKit(hub: HubModel.Hub): boolean
	return hub.loadouts[hub.classId].equipped.primary == nil
end

-- Into raid `raidId`. Returns the hub to keep and the inventory to play with. The kit fills empty places only, and
-- its things are Worn: they count as found in the raid, so they are the player's once carried out. With `lent` the
-- player's own things stay at home, and they get the whole kit in Common quality to give back.
function Carry.enter(
	hub: HubModel.Hub,
	raidId: string,
	kit: Kit,
	db: HubModel.Db,
	newUid: () -> string,
	lent: boolean?
): (HubModel.Hub?, Inventory.Inventory?, string?)
	if hub.profile.deal ~= nil then
		return nil, nil, "trading"
	end
	local profile: Profile.Profile = table.clone(hub.profile)
	local marked = Profile.snapshot(profile)
	local ok, why = RaidLedger.escrow(marked, raidId, if lent then {} else HubModel.raidItems(hub))
	if not ok then
		return nil, nil, why
	end
	profile.items, profile.activeRaid = marked.items, marked.activeRaid

	local inv = Inventory.new(db.profile.items, db.profile.classes[hub.classId])
	local mine: any = if lent then { equipped = {}, belt = {}, keys = {} } else hub.loadouts[hub.classId]
	for slot, uid in mine.equipped do
		local fits, err = Inventory.equip(inv, copyItem(profile.items[uid]), slot)
		if not fits then
			return nil, nil, err
		end
	end
	for slot, uid in mine.belt do
		inv.belt[tonumber(slot) :: number] = copyItem(profile.items[uid])
	end
	for _, uid in mine.keys do
		inv.keys[uid] = copyItem(profile.items[uid])
	end
	if lent or Carry.needsKit(hub) then
		for _, k in kit do
			local item: Inventory.Item = {
				uid = newUid(),
				templateId = k.template,
				rarity = if lent then COMMON else WORN,
				quantity = k.quantity or 1,
				lent = if lent then true else nil,
			}
			if k.slot == nil then
				for slot = 1, Belt.SLOTS do
					if inv.belt[slot] == nil then
						Belt.add(inv, item, slot, newUid())
						break
					end
				end
			elseif inv.equipped[k.slot] == nil then
				Inventory.equip(inv, item, k.slot)
			end
		end
	end
	local out = table.clone(hub)
	out.profile = profile
	return out, inv, nil
end

-- An item as the save wants it: in stacks no bigger than stacks may be. The first keeps its id.
local function stacks(item: Inventory.Item, db: Profile.Db, taken: { [string]: any }): { RaidLedger.Item }
	local first: any = copyItem(item :: any)
	local out = { first }
	local t = db.items.templates[item.templateId]
	local rest = if t then item.quantity - t.stack_max else 0
	if rest <= 0 or rest ~= rest or rest > 1e5 then
		return out
	end
	first.quantity = t.stack_max
	local n = 0
	while rest > 0 do
		n += 1
		local uid = `{item.uid}~{n}`
		if taken[uid] == nil then
			local part = copyItem(first)
			part.uid, part.quantity = uid, math.min(rest, t.stack_max)
			table.insert(out, part)
			rest -= part.quantity
		end
	end
	return out
end

-- Out of the raid with everything in `inv`, or without anything when it is nil (death). What was worn stays worn,
-- and coins go into the purse. Lent things are left out; what was found and worn instead of them is put on at home if
-- that place is empty there. Returns the new hub and the gold banked; last, what couldn't be saved. One bad item never
-- costs the rest: a stack that is too big becomes several, and what the save would refuse is left out.
function Carry.leave(
	hub: HubModel.Hub,
	inv: Inventory.Inventory?,
	db: HubModel.Db,
	merchant: Merchant.Db,
	lent: boolean? -- as they went in
): (HubModel.Hub?, number, string?, { string })
	local faults: { string } = {}
	local raidId = hub.profile.activeRaid
	if raidId == nil then
		return nil, 0, "not_in_raid", faults
	end
	local result: Profile.RaidResult = {
		raidId = raidId,
		userId = hub.profile.userId,
		ended = true,
		kept = {},
		gained = {},
		reduced = nil,
		lost = {},
	}
	local carried: { [string]: boolean } = {}
	for _, item in if inv then Inventory.allItems(inv) else {} do
		if item.quantity > 0 and not item.lent then
			local own = hub.profile.items[item.uid]
			local mine = own ~= nil and own.raid == raidId
			for i, part in stacks(item, db.profile, hub.profile.items) do
				local why = Profile.fault(part, db.profile)
				if why == nil and carried[part.uid] then
					why = "carried twice: " .. part.uid
				elseif why == nil and i == 1 and own ~= nil and not mine then
					why = "already at home: " .. part.uid
				end
				if why then
					table.insert(faults, why)
				else
					carried[part.uid] = true
					if i == 1 and mine then
						table.insert(
							result.kept,
							{ uid = part.uid, quantity = part.quantity, wear = part.wear }
						)
					else
						table.insert(result.gained, part)
					end
				end
			end
		end
	end
	for uid, item in hub.profile.items do
		if item.raid == raidId and not carried[uid] then
			table.insert(result.lost, uid)
		end
	end
	local profile, why = Profile.applyRaidResult(hub.profile, result, db.profile)
	if profile == nil then
		return nil, 0, why, faults
	end
	local banked = Merchant.bankCoins(profile, merchant) or profile

	local out = table.clone(hub)
	if inv and lent then
		local mine = table.clone(hub.loadouts[hub.classId])
		mine.equipped = table.clone(mine.equipped)
		for slot, item in inv.equipped do
			if not item.lent and mine.equipped[slot] == nil then
				mine.equipped[slot] = item.uid
			end
		end
		out.loadouts = table.clone(hub.loadouts)
		out.loadouts[hub.classId] = mine
	elseif inv then
		local mine = table.clone(hub.loadouts[hub.classId])
		mine.equipped, mine.belt, mine.keys = {}, {}, {}
		for slot, item in inv.equipped do
			mine.equipped[slot] = item.uid
		end
		for slot, item in inv.belt do
			mine.belt[tostring(slot)] = item.uid
		end
		for uid in inv.keys do
			if #mine.keys < Profile.MAX_KEYS then
				table.insert(mine.keys, uid)
			end
		end
		out.loadouts = table.clone(hub.loadouts)
		out.loadouts[hub.classId] = mine
	end
	return HubModel.withProfile(out, banked, db), banked.gold - hub.profile.gold, nil, faults
end

return Carry
