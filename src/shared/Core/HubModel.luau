--!strict
-- What the hub screen shows and does (K-9): stash, equipment, class, abilities, perks and readiness to
-- queue. Pure: no Roblox services. The UI draws HubModel.view and sends actions; the server runs the
-- same actions on its own copy and is the one that counts.
--
-- Actions return a changed copy, or nil and a reason, and leave the original alone.
--
-- Equipping does not move an item. It keeps its place in the stash and the loadout points at it, just
-- as an item in a raid does (see Core/Profile), so taking it off again can never fail.
local Inventory = require("./Inventory")
local Profile = require("./Profile")
local Progression = require("./Progression")
local RaidLedger = require("./RaidLedger")

local HubModel = {}

export type Loadout = {
	equipped: { [string]: string }, -- slot -> uid
	abilities: { string },
	perks: { string },
	ultimate: string?,
}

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
}

export type ItemView = {
	uid: string,
	name: string,
	rarity: number,
	color: string, -- hex, from rarities.csv
	w: number, -- cells, as it lies in the stash
	h: number,
	quantity: number,
	stats: string, -- one short line
	tooltip: string,
	slot: string?, -- where the current class has it equipped
	inRaid: boolean, -- left behind in a raid that is still running: show it, but it can't be used
	usable: boolean, -- the current class can equip it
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

export type ChoiceView = { -- an ability, an ultimate or a perk
	id: string,
	name: string,
	description: string,
	path: string,
	level: number, -- unlocks at
	unlocked: boolean,
	picked: boolean,
}

export type View = {
	gold: number,
	stash: { w: number, h: number, items: { StashView } },
	overflow: { ItemView },
	equipped: { [string]: ItemView }, -- by slot
	classes: { ClassView },
	abilities: { ChoiceView },
	perks: { ChoiceView },
	ultimates: { ChoiceView }, -- one can be picked
	abilitySlots: number,
	perkSlots: number,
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

-- Build the lookups from Profile.db, Progression.db and the generated Classes, Rarities and Affixes tables.
function HubModel.db(
	profile: Profile.Db,
	progression: Progression.Db,
	classRows: { any },
	rarityRows: { any },
	affixRows: { any }
): Db
	local db: Db =
		{ profile = profile, progression = progression, classes = classRows, rarities = {}, affixes = {} }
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

-- What a new class starts with fills every slot (D-027), so it is also the default pick.
local function starting(classId: string, db: Db): Loadout
	local first = Progression.unlocked(classId, 1, db.progression)
	return { equipped = {}, abilities = first.abilities, perks = first.perks, ultimate = first.ultimates[1] }
end

local function copy(hub: Hub): (Hub, Loadout)
	local out: Hub = table.clone(hub)
	out.loadouts = table.clone(hub.loadouts)
	local mine: Loadout = table.clone(hub.loadouts[hub.classId])
	mine.equipped = table.clone(mine.equipped)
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

-- State --------------------------------------------------------------------------------------------

-- Start from a saved profile, with the first class picked and nothing equipped.
function HubModel.open(profile: Profile.Profile, db: Db): Hub
	local hub: Hub = { profile = profile, classId = db.classes[1].id, loadouts = {} }
	for _, class in db.classes do
		hub.loadouts[class.id] = starting(class.id, db)
	end
	return hub
end

-- Carry on with a changed profile (after a raid or a trade). Items that are gone or stuck in a raid
-- come off, and picks that are no longer allowed go back to the starting ones.
function HubModel.withProfile(hub: Hub, profile: Profile.Profile, db: Db): Hub
	local out: Hub = { profile = profile, classId = hub.classId, loadouts = {} }
	for classId, old in hub.loadouts do
		local new = table.clone(old)
		new.equipped = {}
		for slot, uid in old.equipped do
			if usable(profile, uid) then
				new.equipped[slot] = uid
			end
		end
		local level = levelOf(profile, classId)
		if
			not Progression.validLoadout(
				classId,
				level,
				new.abilities,
				new.perks,
				new.ultimate,
				db.progression
			)
		then
			local first = starting(classId, db)
			new.abilities, new.perks, new.ultimate = first.abilities, first.perks, first.ultimate
		end
		out.loadouts[classId] = new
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
	if target == nil or Inventory.SLOTS[target] ~= t.slot then
		return nil, "wrong_slot"
	end
	if not Inventory.canClassUse(db.profile.classes[hub.classId], t) then
		return nil, "class_cannot_use"
	end
	for name, other in hub.loadouts[hub.classId].equipped do
		if other == uid then
			mine.equipped[name] = nil
		end
	end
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

-- Switch class. Each class keeps its own equipment and picks.
function HubModel.pickClass(hub: Hub, classId: string): (Hub?, string?)
	if hub.loadouts[classId] == nil then
		return nil, "unknown_class"
	end
	local out = table.clone(hub)
	out.classId = classId
	return out, nil
end

-- Pick abilities, perks and the ultimate for the current class. The reason comes from Progression.validLoadout.
function HubModel.pick(
	hub: Hub,
	abilities: { string },
	perks: { string },
	ultimate: string?,
	db: Db
): (Hub?, string?)
	local level = levelOf(hub.profile, hub.classId)
	local ok, err = Progression.validLoadout(hub.classId, level, abilities, perks, ultimate, db.progression)
	if not ok then
		return nil, err
	end
	local out, mine = copy(hub)
	mine.abilities, mine.perks, mine.ultimate = table.clone(abilities), table.clone(perks), ultimate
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
	for _, uid in mine.equipped do
		local item, err = usable(hub.profile, uid)
		if item == nil then
			return false, err
		end
	end
	local level = levelOf(hub.profile, hub.classId)
	return Progression.validLoadout(
		hub.classId,
		level,
		mine.abilities,
		mine.perks,
		mine.ultimate,
		db.progression
	)
end

-- The uids to give RaidLedger.escrow.
function HubModel.raidItems(hub: Hub): { string }
	local out = {}
	for _, uid in hub.loadouts[hub.classId].equipped do
		table.insert(out, uid)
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
	if t.damage > 0 then
		table.insert(bits, string.format("Damage %d", t.damage))
	end
	if t.armor_phys > 0 then
		table.insert(bits, string.format("Armour %d", t.armor_phys))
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
	local slot: string? = nil
	for name, equipped in hub.loadouts[hub.classId].equipped do
		if equipped == uid then
			slot = name
		end
	end
	local fits = false
	for _, wants in Inventory.SLOTS do
		fits = fits or wants == t.slot
	end
	return {
		uid = uid,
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

-- Every ability, ultimate or perk of the class in the order it unlocks.
local function choices(hub: Hub, slot: string, picked: { string }, db: Db): { ChoiceView }
	local level = levelOf(hub.profile, hub.classId)
	local rules = db.progression.rules
	local out = {}
	for _, u in db.progression.unlocks[hub.classId] do
		local ability = rules.abilities[u.unlock]
		local row = ability or rules.perks[u.unlock]
		if (if ability then ability.slot else "perk") == slot then
			table.insert(out, {
				id = u.unlock,
				name = row.name,
				description = row.description,
				path = row.path,
				level = u.level,
				unlocked = u.level <= level,
				picked = table.find(picked, u.unlock) ~= nil,
			})
		end
	end
	return out
end

-- Everything the screen draws.
function HubModel.view(hub: Hub, db: Db): View
	local profile, mine = hub.profile, hub.loadouts[hub.classId]
	local class = db.profile.classes[hub.classId]
	local ready, blocked = HubModel.canQueue(hub, db)
	local view: View = {
		gold = profile.gold,
		stash = { w = db.profile.p.stash_w, h = db.profile.p.stash_h, items = {} },
		overflow = {},
		equipped = {},
		classes = {},
		abilities = choices(hub, "ability", mine.abilities, db),
		perks = choices(hub, "perk", mine.perks, db),
		ultimates = choices(hub, "ultimate", { mine.ultimate :: any }, db),
		abilitySlots = class.ability_slots,
		perkSlots = class.perk_slots,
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
	for _, c in db.classes do
		local now = profile.classes[c.id] or { level = 1, xp = 0 }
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
