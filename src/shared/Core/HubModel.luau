--!strict
-- What the hub screen shows and does (K-9, K-10): stash, equipment, class, abilities, talents and readiness to
-- queue. Pure: no Roblox services. The UI draws HubModel.view and sends actions; the server runs the
-- same actions on its own copy and is the one that counts.
--
-- Actions return a changed copy, or nil and a reason, and leave the original alone.
--
-- Equipping does not move an item. It keeps its place in the stash and the loadout points at it, just
-- as an item in a raid does (see Core/Profile), so taking it off again can never fail. The belt and the
-- keyring work the same way.
--
-- Loadouts are saved with the profile: HubModel.save writes them, HubModel.open restores them.
local Belt = require("./Belt")
local Inventory = require("./Inventory")
local Profile = require("./Profile")
local Progression = require("./Progression")
local RaidLedger = require("./RaidLedger")

local HubModel = {}

export type Loadout = Profile.Loadout

export type Hub = {
	profile: Profile.Profile,
	classId: string,
	loadouts: { [string]: Loadout }, -- by class, so switching back and forth loses nothing
}

export type Db = {
	profile: Profile.Db,
	progression: Progression.Db,
	classes: { any }, -- in the order the screen lists them
	rarities: { [number]: any },
	affixes: { [string]: any },
	talentGold: number, -- what taking back one talent costs, for each level of the class
}

export type ItemView = {
	uid: string,
	templateId: string, -- for the picture
	name: string,
	rarity: number,
	color: string, -- hex, from rarities.csv
	w: number, -- cells, as it lies in the stash
	h: number,
	quantity: number,
	stats: string, -- one short line
	tooltip: string,
	slot: string?, -- where the current class has it: a slot name, "belt1" to "belt5" or "keys"
	inRaid: boolean, -- left behind in a raid that is still running: show it, but it can't be used
	usable: boolean, -- the current class can take it along: worn, on the belt or on the keyring
}

export type StashView = ItemView & { x: number, y: number, rotated: boolean }

export type ClassView = {
	id: string,
	name: string,
	role: string,
	selected: boolean,
	level: number,
	xp: number,
	xpToNext: number, -- 0 at the cap
	progress: number, -- 0 to 1; 1 at the cap
}

-- What the build window shows for the current class (HubModel.build).
export type TalentView = { id: string, name: string, description: string, taken: boolean }

export type AbilityView = {
	id: string,
	name: string,
	description: string,
	ultimate: boolean,
	known: boolean, -- started with it or chose it
	slot: number?, -- 1 to 4 on the bar, 5 for the ultimate
	cost: number,
	resource: string, -- "" for an ultimate
	cooldown: number,
	talents: { TalentView }, -- one of them can be taken, once the ability is known
}

export type BuildView = {
	classId: string,
	className: string,
	level: number,
	gold: number,
	abilities: { AbilityView }, -- what the class starts with first, ultimates last
	passives: { TalentView },
	choices: number, -- new abilities to choose now
	nextChoice: number?, -- the level that gives the next one
	points: number, -- talent points, spent or not
	talentGold: number, -- for each talent taken back
}

export type View = {
	gold: number,
	stash: { w: number, h: number, items: { StashView } },
	overflow: { ItemView },
	equipped: { [string]: ItemView }, -- by slot
	belt: { [number]: ItemView }, -- 1 to 5; empty slots are missing
	keys: { ItemView }, -- on the keyring
	classes: { ClassView },
	ready: boolean,
	blocked: string?, -- why not ready
}

-- Equipment slots in the order they are filled.
HubModel.SLOT_ORDER = {
	"head",
	"chest",
	"hands",
	"legs",
	"feet",
	"primary",
	"secondary",
	"offhand",
	"neck",
	"ring1",
	"ring2",
	"utility1",
	"utility2",
	"utility3",
	"back",
}

-- Build the lookups from Profile.db, Progression.db and the generated Classes, Rarities, Affixes and TownRules tables.
function HubModel.db(
	profile: Profile.Db,
	progression: Progression.Db,
	classRows: { any },
	rarityRows: { any },
	affixRows: { any },
	townRows: { any }
): Db
	local db: Db = {
		profile = profile,
		progression = progression,
		classes = classRows,
		rarities = {},
		affixes = {},
		talentGold = 0,
	}
	for _, r in townRows do
		if r.param == "talent_change_gold" then
			db.talentGold = r.value
		end
	end
	for _, r in rarityRows do
		db.rarities[r.rarity] = r
	end
	for _, a in affixRows do
		db.affixes[a.id] = a
	end
	return db
end

local function levelOf(profile: Profile.Profile, classId: string): number
	local c = profile.classes[classId]
	return if c then c.level else 1
end

local function learnedBy(profile: Profile.Profile, classId: string): { string }
	local c = profile.classes[classId]
	return if c then c.learned else {}
end

-- What a new class starts with fills every slot (D-027), so it is also the default pick.
local function starting(classId: string, db: Db): Loadout
	local first = db.progression.starters[classId]
	return {
		equipped = {},
		belt = {},
		keys = {},
		abilities = table.clone(first.abilities),
		talents = {},
		ultimate = first.ultimate,
	}
end

local function copy(hub: Hub): (Hub, Loadout)
	local out: Hub = table.clone(hub)
	out.loadouts = table.clone(hub.loadouts)
	local mine: Loadout = table.clone(hub.loadouts[hub.classId])
	mine.equipped = table.clone(mine.equipped)
	mine.belt = table.clone(mine.belt)
	mine.keys = table.clone(mine.keys)
	out.loadouts[hub.classId] = mine
	return out, mine
end

-- The item if it can go into a raid from here, or why not.
local function usable(profile: Profile.Profile, uid: string): (RaidLedger.Item?, string?)
	local item = profile.items[uid]
	if item == nil then
		return nil, "not_owned"
	elseif item.raid ~= nil then
		return nil, "in_raid"
	elseif profile.stash[uid] == nil then
		return nil, "in_overflow"
	end
	return item, nil
end

-- Take an item out of wherever the loadout has it.
local function release(mine: Loadout, uid: string)
	for slot, other in mine.equipped do
		if other == uid then
			mine.equipped[slot] = nil
		end
	end
	for slot, other in mine.belt do
		if other == uid then
			mine.belt[slot] = nil
		end
	end
	local at = table.find(mine.keys, uid)
	if at then
		table.remove(mine.keys, at)
	end
end

-- Where may this item go? nil if so, or why not.
local function wrongSlot(t: any, slot: string, classId: string, db: Db): string?
	if Inventory.SLOTS[slot] == nil or Inventory.SLOTS[slot] ~= t.slot then
		return "wrong_slot"
	end
	return if Inventory.canClassUse(db.profile.classes[classId], t) then nil else "class_cannot_use"
end

local function wrongBelt(t: any, classId: string, db: Db): string?
	if Belt.limit(db.profile.items, t.id) == 0 then
		return "not_a_belt_item"
	end
	return if Inventory.canClassUse(db.profile.classes[classId], t) then nil else "class_cannot_use"
end

-- State --------------------------------------------------------------------------------------------

-- The picks that are still allowed. One that isn't makes way for a starting one, so no slot goes empty
-- that the player had filled.
local function keepPicks(saved: { string }, first: { string }, open: { string }, slots: number): { string }
	local out = {}
	local count = math.min(#saved, slots)
	for _, list in { saved, first } do
		for _, id in list do
			if #out < count and table.find(open, id) and not table.find(out, id) then
				table.insert(out, id)
			end
		end
	end
	return out
end

-- A loadout with everything left out that can't be used now: items that are gone, stuck in a raid or in
-- the overflow, in a place they don't fit (the data may have changed), or in two places; and picks the
-- class's level doesn't allow.
local function restore(old: Loadout, classId: string, profile: Profile.Profile, db: Db): Loadout
	local first = starting(classId, db)
	local new: Loadout = starting(classId, db)
	local used: { [string]: boolean } = {}
	local function template(uid: string): any
		local item = usable(profile, uid)
		if item == nil or used[uid] then
			return nil
		end
		return db.profile.items.templates[item.templateId]
	end
	for _, slot in HubModel.SLOT_ORDER do
		local uid = old.equipped[slot]
		local t = if uid then template(uid) else nil
		if t and wrongSlot(t, slot, classId, db) == nil then
			new.equipped[slot] = uid
			used[uid] = true
		end
	end
	for slot = 1, Belt.SLOTS do
		local uid = old.belt[tostring(slot)]
		local t = if uid then template(uid) else nil
		if
			t
			and wrongBelt(t, classId, db) == nil
			and profile.items[uid].quantity <= Belt.limit(db.profile.items, t.id)
		then
			new.belt[tostring(slot)] = uid
			used[uid] = true
		end
	end
	for _, uid in old.keys do
		local t = template(uid)
		if t and t.family == "key" then
			table.insert(new.keys, uid)
			used[uid] = true
		end
	end

	local class = db.profile.classes[classId]
	local learned = learnedBy(profile, classId)
	local have = Progression.known(classId, learned, db.progression)
	new.abilities = keepPicks(old.abilities, first.abilities, have.abilities, class.ability_slots)
	new.ultimate = if old.ultimate == nil or table.find(have.ultimates, old.ultimate)
		then old.ultimate
		else first.ultimate
	-- a talent that is gone or no longer fits gives its point back
	local level = levelOf(profile, classId)
	for _, id in old.talents do
		local more = table.clone(new.talents)
		table.insert(more, id)
		if Progression.validLoadout(classId, level, learned, {}, more, nil, db.progression) then
			new.talents = more
		end
	end
	return new
end

-- Start from a saved profile: the class last played, and each class's saved loadout as far as it can
-- still be used. Run RaidLedger.recover on the profile first, or gear a crashed raid gives back is
-- missing from the loadout.
function HubModel.open(profile: Profile.Profile, db: Db): Hub
	local hub: Hub = { profile = profile, classId = db.classes[1].id, loadouts = {} }
	for _, class in db.classes do
		local saved = profile.loadouts[class.id]
		hub.loadouts[class.id] = if saved
			then restore(saved, class.id, profile, db)
			else starting(class.id, db)
		if class.id == profile.classId then
			hub.classId = class.id
		end
	end
	return hub
end

-- The profile with the current class and loadouts in it. Save this one, also right before a raid: then
-- the same loadout is back after it, less what was lost.
function HubModel.save(hub: Hub): Profile.Profile
	local out: Profile.Profile = table.clone(hub.profile)
	out.classId = hub.classId
	out.loadouts = table.clone(hub.loadouts)
	return out
end

-- Carry on with a changed profile (after a raid or a trade), with the same rules as HubModel.open.
function HubModel.withProfile(hub: Hub, profile: Profile.Profile, db: Db): Hub
	local out: Hub = { profile = profile, classId = hub.classId, loadouts = {} }
	for classId, old in hub.loadouts do
		out.loadouts[classId] = restore(old, classId, profile, db)
	end
	return out
end

-- Actions ------------------------------------------------------------------------------------------

-- Move an item within the stash, or from the overflow into it.
function HubModel.move(hub: Hub, uid: string, x: number, y: number, rotated: boolean, db: Db): (Hub?, string?)
	local profile, err = Profile.move(hub.profile, db.profile, uid, x, y, rotated)
	if profile == nil then
		return nil, err
	end
	local out = table.clone(hub)
	out.profile = profile
	return out, nil
end

-- Put an item from the stash in a slot. Without a slot it takes the first free one that fits, or else
-- replaces what is in the first one. An item already in another slot moves over.
function HubModel.equip(hub: Hub, uid: string, slot: string?, db: Db): (Hub?, string?)
	local item, err = usable(hub.profile, uid)
	if item == nil then
		return nil, err
	end
	local t = db.profile.items.templates[item.templateId]
	local out, mine = copy(hub)
	local target = slot
	if target == nil then
		for _, name in HubModel.SLOT_ORDER do
			if Inventory.SLOTS[name] == t.slot then
				local holds = mine.equipped[name]
				if holds == nil or holds == uid then
					target = name
					break
				end
				target = target or name
			end
		end
	end
	if target == nil then
		return nil, "wrong_slot"
	end
	local why = wrongSlot(t, target, hub.classId, db)
	if why then
		return nil, why
	end
	release(mine, uid)
	mine.equipped[target] = uid
	return out, nil
end

function HubModel.unequip(hub: Hub, slot: string): (Hub?, string?)
	local out, mine = copy(hub)
	if mine.equipped[slot] == nil then
		return nil, "empty_slot"
	end
	mine.equipped[slot] = nil
	return out, nil
end

-- Put a stack from the stash on the belt (slot 1 to 5). What was there comes off, or swaps places if the
-- stack was on the belt already. A stack too big for the belt is split first, and the belt gets the new
-- one, named `newUid`; the rest stays where it was.
function HubModel.toBelt(hub: Hub, uid: string, slot: number, newUid: string, db: Db): (Hub?, string?)
	local item, err = usable(hub.profile, uid)
	if item == nil then
		return nil, err
	elseif slot % 1 ~= 0 or slot < 1 or slot > Belt.SLOTS then
		return nil, "unknown_slot"
	end
	local t = db.profile.items.templates[item.templateId]
	local why = wrongBelt(t, hub.classId, db)
	if why then
		return nil, why
	end
	local out, mine = copy(hub)
	local limit = Belt.limit(db.profile.items, item.templateId)
	if item.quantity > limit then
		local profile, problem = Profile.split(hub.profile, db.profile, uid, limit, newUid)
		if profile == nil then
			return nil, problem
		end
		out.profile = profile
		mine.belt[tostring(slot)] = newUid
		return out, nil
	end
	local was: string? = nil
	for name, other in mine.belt do
		if other == uid then
			was = name
		end
	end
	local there = mine.belt[tostring(slot)]
	release(mine, uid)
	if was and there then
		mine.belt[was] = there
	end
	mine.belt[tostring(slot)] = uid
	return out, nil
end

function HubModel.offBelt(hub: Hub, slot: number): (Hub?, string?)
	local out, mine = copy(hub)
	if mine.belt[tostring(slot)] == nil then
		return nil, "empty_slot"
	end
	mine.belt[tostring(slot)] = nil
	return out, nil
end

-- Take a key along on the keyring. Keys left in the stash are safe there.
function HubModel.takeKey(hub: Hub, uid: string, db: Db): (Hub?, string?)
	local item, err = usable(hub.profile, uid)
	if item == nil then
		return nil, err
	elseif db.profile.items.templates[item.templateId].family ~= "key" then
		return nil, "not_a_key"
	end
	local out, mine = copy(hub)
	release(mine, uid)
	if #mine.keys >= Profile.MAX_KEYS then
		return nil, "keyring_full"
	end
	table.insert(mine.keys, uid)
	return out, nil
end

function HubModel.leaveKey(hub: Hub, uid: string): (Hub?, string?)
	local out, mine = copy(hub)
	local at = table.find(mine.keys, uid)
	if at == nil then
		return nil, "not_on_keyring"
	end
	table.remove(mine.keys, at)
	return out, nil
end

-- Switch class. Each class keeps its own equipment and picks.
function HubModel.pickClass(hub: Hub, classId: string): (Hub?, string?)
	if hub.loadouts[classId] == nil then
		return nil, "unknown_class"
	end
	local out = table.clone(hub)
	out.classId = classId
	return out, nil
end

-- Choose a new ability for the current class. It stays chosen for good.
function HubModel.learn(hub: Hub, id: string, db: Db): (Hub?, string?)
	if hub.profile.activeRaid ~= nil then
		return nil, "in_raid"
	end
	local classId = hub.classId
	local level, learned = levelOf(hub.profile, classId), learnedBy(hub.profile, classId)
	local why = Progression.cannotLearn(classId, level, learned, id, db.progression)
	if why then
		return nil, why
	end
	local now = table.clone(hub.profile.classes[classId])
	now.learned = table.clone(learned)
	table.insert(now.learned, id)
	local out = table.clone(hub)
	out.profile = table.clone(hub.profile)
	out.profile.classes = table.clone(hub.profile.classes)
	out.profile.classes[classId] = now
	return out, nil
end

-- Put abilities on the bar, in the order of the slots, and pick the ultimate. Free. The reason comes from
-- Progression.validLoadout.
function HubModel.pick(hub: Hub, abilities: { string }, ultimate: string?, db: Db): (Hub?, string?)
	if hub.profile.activeRaid ~= nil then
		return nil, "in_raid"
	end
	local level, learned = levelOf(hub.profile, hub.classId), learnedBy(hub.profile, hub.classId)
	local ok, err =
		Progression.validLoadout(hub.classId, level, learned, abilities, {}, ultimate, db.progression)
	if not ok then
		return nil, err
	end
	local out, mine = copy(hub)
	mine.abilities, mine.ultimate = table.clone(abilities), ultimate
	return out, nil
end

-- What it costs in gold to go from the current talents to these. Only taking a point back costs something.
function HubModel.talentCost(hub: Hub, talents: { string }, db: Db): number
	local gone = 0
	for _, id in hub.loadouts[hub.classId].talents do
		if table.find(talents, id) == nil then
			gone += 1
		end
	end
	return gone * db.talentGold * levelOf(hub.profile, hub.classId)
end

-- Take exactly these talents for the current class and pay for the ones taken back. `expect` is the price the player saw.
function HubModel.setTalents(hub: Hub, talents: { string }, expect: number, db: Db): (Hub?, string?)
	if hub.profile.activeRaid ~= nil then
		return nil, "in_raid"
	end
	local level, learned = levelOf(hub.profile, hub.classId), learnedBy(hub.profile, hub.classId)
	local ok, err = Progression.validLoadout(hub.classId, level, learned, {}, talents, nil, db.progression)
	if not ok then
		return nil, err
	end
	local cost = HubModel.talentCost(hub, talents, db)
	if cost ~= expect then
		return nil, "price_changed"
	end
	local out, mine = copy(hub)
	if cost > 0 then
		local profile, problem = Profile.trade(hub.profile, db.profile, { gold = -cost })
		if profile == nil then
			return nil, problem
		end
		out.profile = profile
	end
	mine.talents = table.clone(talents)
	return out, nil
end

-- Queueing -----------------------------------------------------------------------------------------

-- May the player queue for a raid like this? The server asks again before RaidLedger.escrow.
function HubModel.canQueue(hub: Hub, db: Db): (boolean, string?)
	if hub.profile.activeRaid ~= nil then
		return false, "already_in_raid"
	elseif not Profile.canQueue(hub.profile) then
		return false, "overflow_not_empty"
	end
	local mine = hub.loadouts[hub.classId]
	for _, uid in HubModel.raidItems(hub) do
		local item, err = usable(hub.profile, uid)
		if item == nil then
			return false, err
		end
	end
	local level = levelOf(hub.profile, hub.classId)
	return Progression.validLoadout(
		hub.classId,
		level,
		learnedBy(hub.profile, hub.classId),
		mine.abilities,
		mine.talents,
		mine.ultimate,
		db.progression
	)
end

-- The uids to give RaidLedger.escrow: worn, on the belt and on the keyring. The raid server puts them in
-- the same places in Core/Inventory from the loadout.
function HubModel.raidItems(hub: Hub): { string }
	local mine = hub.loadouts[hub.classId]
	local out = table.clone(mine.keys)
	for _, places in { mine.equipped, mine.belt } do
		for _, uid in places do
			table.insert(out, uid)
		end
	end
	table.sort(out)
	return out
end

-- Display ------------------------------------------------------------------------------------------

function HubModel.itemName(item: RaidLedger.Item, db: Db): string
	local rarity = if item.rarity == 1 then "" else db.rarities[item.rarity].name .. " "
	return rarity .. db.profile.items.templates[item.templateId].name
end

-- One short line, such as "Damage 18  ·  1.4 kg".
function HubModel.statsText(item: RaidLedger.Item, db: Db): string
	local t = db.profile.items.templates[item.templateId]
	local bits = {}
	local damage, armor = Inventory.power(db.profile.items, item :: any)
	if damage > 0 then
		table.insert(bits, string.format("Damage %d", math.floor(damage + 0.5)))
	end
	if armor > 0 then
		table.insert(bits, string.format("Armour %d", math.floor(armor + 0.5)))
	end
	if t.slot == "back" then
		table.insert(bits, string.format("Holds %d x %d", Inventory.bagSize(db.profile.items, item :: any)))
	end
	if t.armor_mag > 0 then
		table.insert(bits, string.format("Magic armour %d", t.armor_mag))
	end
	local kg = t.weight_kg * item.quantity
	table.insert(bits, string.format(if kg < 0.1 then "%.2f kg" else "%.1f kg", kg))
	return table.concat(bits, "  \u{B7}  ")
end

-- Everything the player should know about an item, one fact per line, starting with its name.
function HubModel.tooltip(item: RaidLedger.Item, db: Db): string
	local t = db.profile.items.templates[item.templateId]
	local name = HubModel.itemName(item, db)
	local lines = { if item.quantity > 1 then name .. " x" .. item.quantity else name }
	table.insert(lines, HubModel.statsText(item, db))
	local affixes = {}
	for id, value in item.affixes or {} do
		local a = db.affixes[id]
		if a then
			local stat = string.gsub(string.gsub(a.stat, "_pct$", ""), "_", " ")
			local amount = if value % 1 == 0 then string.format("%d", value) else string.format("%.1f", value)
			table.insert(
				affixes,
				`{if value < 0 then "" else "+"}{amount}{if a.unit == "pct" then "%" else ""} {stat}`
			)
		end
	end
	table.sort(affixes)
	table.move(affixes, 1, #affixes, #lines + 1, lines)
	if (item :: any).lent then
		table.insert(lines, "Lent to you: it goes back after the raid")
	end
	if item.wear ~= nil and t.durability > 0 then
		local left = math.ceil((1 - item.wear / t.durability) * 100)
		table.insert(lines, if left > 0 then `Condition {left}%` else "Worn out: half as good until repaired")
	end
	if t.classes[1] ~= "any" then
		local names = {}
		for _, class in db.classes do
			if table.find(t.classes, class.id) then
				table.insert(names, class.name)
			end
		end
		table.insert(lines, "Classes: " .. table.concat(names, ", "))
	end
	if item.raid ~= nil then
		table.insert(lines, "Still in a raid")
	end
	return table.concat(lines, "\n")
end

local function itemView(hub: Hub, uid: string, rotated: boolean, db: Db): ItemView
	local item = hub.profile.items[uid]
	local t = db.profile.items.templates[item.templateId]
	local mine = hub.loadouts[hub.classId]
	local slot: string? = if table.find(mine.keys, uid) then "keys" else nil
	for name, equipped in mine.equipped do
		if equipped == uid then
			slot = name
		end
	end
	for n, belted in mine.belt do
		if belted == uid then
			slot = "belt" .. n
		end
	end
	local fits = t.family == "key" or t.belt_stack > 0
	for _, wants in Inventory.SLOTS do
		fits = fits or wants == t.slot
	end
	return {
		uid = uid,
		templateId = item.templateId,
		name = HubModel.itemName(item, db),
		rarity = item.rarity,
		color = db.rarities[item.rarity].color_hex,
		w = if rotated then t.grid_h else t.grid_w,
		h = if rotated then t.grid_w else t.grid_h,
		quantity = item.quantity,
		stats = HubModel.statsText(item, db),
		tooltip = HubModel.tooltip(item, db),
		slot = slot,
		inRaid = item.raid ~= nil,
		usable = fits and Inventory.canClassUse(db.profile.classes[hub.classId], t),
	}
end

-- The current class's abilities and talents, for the build window.
function HubModel.build(hub: Hub, db: Db): BuildView
	local classId, mine = hub.classId, hub.loadouts[hub.classId]
	local level, learned = levelOf(hub.profile, classId), learnedBy(hub.profile, classId)
	local prog = db.progression
	local rules = prog.rules
	local on: { [string]: { TalentView } } = {} -- by ability; "" for the passives
	local order: { any } = {}
	for _, t in rules.talents do
		if t.class == classId then
			table.insert(order, t)
		end
	end
	table.sort(order, function(a: any, b: any): boolean
		return a.id < b.id
	end)
	for _, t in order do
		on[t.ability] = on[t.ability] or {}
		table.insert(on[t.ability], {
			id = t.id,
			name = t.name,
			description = t.description,
			taken = table.find(mine.talents, t.id) ~= nil,
		})
	end
	local known = Progression.known(classId, learned, prog)
	local first = prog.starters[classId]
	local abilities: { AbilityView } = {}
	local function list(ids: { string }, ultimates: boolean)
		for _, id in ids do
			local a = rules.abilities[id]
			if (a.slot == "ultimate") == ultimates then
				table.insert(abilities, {
					id = id,
					name = a.name,
					description = a.description,
					ultimate = ultimates,
					known = table.find(if ultimates then known.ultimates else known.abilities, id) ~= nil,
					slot = if ultimates
						then (if mine.ultimate == id then 5 else nil)
						else table.find(mine.abilities, id),
					cost = a.cost,
					resource = if ultimates then "" else a.cost_resource,
					cooldown = a.cooldown_s,
					talents = on[id] or {},
				})
			end
		end
	end
	for _, ultimates in { false, true } do
		list(first.abilities, ultimates)
		list({ first.ultimate }, ultimates)
		list(prog.pool[classId], ultimates)
	end
	local every = rules.p.ability_every_levels
	local nextChoice = (level // every + 1) * every
	return {
		classId = classId,
		className = db.profile.classes[classId].name,
		level = level,
		gold = hub.profile.gold,
		abilities = abilities,
		passives = on[""] or {},
		choices = math.max(0, Progression.choices(level, prog) - #learned),
		nextChoice = if nextChoice <= #prog.curve then nextChoice else nil,
		points = Progression.points(level, prog),
		talentGold = db.talentGold * level,
	}
end

-- Everything the screen draws.
function HubModel.view(hub: Hub, db: Db): View
	local profile, mine = hub.profile, hub.loadouts[hub.classId]
	local ready, blocked = HubModel.canQueue(hub, db)
	local view: View = {
		gold = profile.gold,
		stash = { w = db.profile.p.stash_w, h = db.profile.p.stash_h, items = {} },
		overflow = {},
		equipped = {},
		belt = {},
		keys = {},
		classes = {},
		ready = ready,
		blocked = blocked,
	}
	for uid, spot in profile.stash do
		local item: any = itemView(hub, uid, spot.rotated, db)
		item.x, item.y, item.rotated = spot.x, spot.y, spot.rotated
		table.insert(view.stash.items, item)
	end
	-- Reading order, so the UI can update the same list in place.
	table.sort(view.stash.items, function(a: StashView, b: StashView): boolean
		return if a.y == b.y then a.x < b.x else a.y < b.y
	end)
	for _, uid in profile.overflow do
		table.insert(view.overflow, itemView(hub, uid, false, db))
	end
	for slot, uid in mine.equipped do
		view.equipped[slot] = itemView(hub, uid, false, db)
	end
	for slot, uid in mine.belt do
		view.belt[tonumber(slot) :: number] = itemView(hub, uid, false, db)
	end
	for _, uid in mine.keys do
		table.insert(view.keys, itemView(hub, uid, false, db))
	end
	for _, c in db.classes do
		local now = profile.classes[c.id] or { level = 1, xp = 0, learned = {} }
		local need = db.progression.curve[now.level]
		table.insert(view.classes, {
			id = c.id,
			name = c.name,
			role = c.role,
			selected = c.id == hub.classId,
			level = now.level,
			xp = now.xp,
			xpToNext = need,
			progress = if need > 0 then math.min(now.xp / need, 1) else 1,
		})
	end
	return view
end

return HubModel
