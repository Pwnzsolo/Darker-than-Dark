--!strict
-- Raid inventory: equipment slots, a grid bag, stacking, weight and the stats gear gives a character.
-- Pure: no Roblox services. The raid server owns one Inventory per character; clients only see copies.
-- Items are RaidLedger items ({ uid, templateId, rarity, quantity }); this module never creates or
-- destroys uids, it only moves items between slots, bags and containers (bodies, chests). The one
-- exception is splitting a stack, where the caller supplies the new uid (see split).
--
-- Items are shared by reference with the player's profile in the raid, so quantities change in both at
-- once. Set `hooks` to have RaidLedger record units that moved between stacks.

local Inventory = {}

export type Item = { uid: string, templateId: string, rarity: number, quantity: number, [string]: any }

export type Db = {
	templates: { [string]: any },
	bags: { [string]: any },
	carry: { [string]: number },
	rarities: { [number]: any }, -- empty: rarity and affixes change nothing
	affixes: { [string]: any },
}

type Placement = { item: Item, x: number, y: number, w: number, h: number, rotated: boolean }

export type Grid = {
	w: number,
	h: number,
	cells: { [number]: string }, -- (y-1)*w + x -> uid
	placed: { [string]: Placement },
}

export type Hooks = {
	merged: (from: Item, to: Item) -> (), -- after the units moved; `from` may be left with 0
	split: (from: Item, new: Item) -> (),
}

export type Inventory = {
	db: Db,
	class: any,
	equipped: { [string]: Item },
	bag: Grid,
	belt: { [number]: Item }, -- slots 1 to 5, see Core/Belt
	keys: { [string]: Item }, -- by uid, see Core/Keyring
	hooks: Hooks?,
}

-- A loose pile of items: a body, a chest, the floor.
export type Container = { items: { Item } }

-- Equipment slots and the template slot each accepts.
Inventory.SLOTS = {
	head = "head",
	chest = "chest",
	hands = "hands",
	legs = "legs",
	feet = "feet",
	primary = "primary",
	secondary = "secondary",
	offhand = "offhand",
	neck = "neck",
	ring1 = "ring",
	ring2 = "ring",
	utility1 = "utility",
	utility2 = "utility",
	utility3 = "utility",
	back = "back",
}

local ARMOR = { head = true, chest = true, hands = true, legs = true, feet = true }
local WEAPON = { primary = true, secondary = true, offhand = true }

-- The affix stats that do something in a raid (Inventory.stats adds them up). Data/Db leaves the other affixes
-- out, so nobody finds, buys or pays the smith for a property without an effect. Add a stat here once it works.
local AFFIX_STATS: { [string]: boolean } = {
	physical_damage = true,
	physical_damage_pct = true,
	armor_phys = true,
	max_health = true,
	max_stamina = true,
	stamina_regen_pct = true,
	move_speed_pct = true,
	noise_reduction = true,
	carry_capacity_kg = true,
}
Inventory.AFFIX_STATS = AFFIX_STATS

function Inventory.db(
	templates: { any },
	bags: { any },
	carryRules: { any },
	rarityRows: { any }?,
	affixRows: { any }?
): Db
	local db: Db = { templates = {}, bags = {}, carry = {}, rarities = {}, affixes = {} }
	for _, r in rarityRows or {} :: { any } do
		db.rarities[r.rarity] = r
	end
	for _, a in affixRows or {} :: { any } do
		db.affixes[a.id] = a
	end
	for _, t in templates do
		db.templates[t.id] = t
	end
	for _, b in bags do
		db.bags[b.id] = b
	end
	for _, r in carryRules do
		db.carry[r.param] = r.value
	end
	return db
end

local function newGrid(w: number, h: number): Grid
	return { w = w, h = h, cells = {}, placed = {} }
end

function Inventory.new(db: Db, classRow: any): Inventory
	return {
		db = db,
		class = classRow,
		equipped = {},
		bag = newGrid(db.carry.pocket_w, db.carry.pocket_h),
		belt = {},
		keys = {},
		hooks = nil,
	}
end

local function contains(list: { string }, v: string): boolean
	return table.find(list, v) ~= nil
end

-- Class and family rules (same as tools/datacheck CanEquip).
function Inventory.canClassUse(classRow: any, t: any): boolean
	if not (contains(t.classes, "any") or contains(t.classes, classRow.id)) then
		return false
	end
	if ARMOR[t.slot] then
		return contains(classRow.armor_families, t.family)
	elseif WEAPON[t.slot] then
		return contains(classRow.weapon_families, t.family)
	end
	return true
end

-- Grid ------------------------------------------------------------------------------------------

local function fits(g: Grid, x: number, y: number, w: number, h: number, ignore: string?): boolean
	if x < 1 or y < 1 or x + w - 1 > g.w or y + h - 1 > g.h then
		return false
	end
	for cy = y, y + h - 1 do
		for cx = x, x + w - 1 do
			local occupant = g.cells[(cy - 1) * g.w + cx]
			if occupant ~= nil and occupant ~= ignore then
				return false
			end
		end
	end
	return true
end

local function fill(g: Grid, p: Placement, uid: string?)
	for cy = p.y, p.y + p.h - 1 do
		for cx = p.x, p.x + p.w - 1 do
			g.cells[(cy - 1) * g.w + cx] = uid :: any
		end
	end
end

local function size(t: any, rotated: boolean): (number, number)
	if rotated then
		return t.grid_h, t.grid_w
	end
	return t.grid_w, t.grid_h
end

local function put(g: Grid, item: Item, t: any, x: number, y: number, rotated: boolean): boolean
	local w, h = size(t, rotated)
	if not fits(g, x, y, w, h) then
		return false
	end
	local p = { item = item, x = x, y = y, w = w, h = h, rotated = rotated }
	g.placed[item.uid] = p
	fill(g, p, item.uid)
	return true
end

local function firstFit(g: Grid, item: Item, t: any): boolean
	for _, rotated in { false, true } do
		local w, h = size(t, rotated)
		for y = 1, g.h - h + 1 do
			for x = 1, g.w - w + 1 do
				if put(g, item, t, x, y, rotated) then
					return true
				end
			end
		end
	end
	return false
end

local function take(g: Grid, uid: string): Item?
	local p = g.placed[uid]
	if not p then
		return nil
	end
	fill(g, p, nil)
	g.placed[uid] = nil
	return p.item
end

-- The same grid rules for other storage (Core/Profile's stash).
Inventory.grid = { new = newGrid, put = put, firstFit = firstFit, take = take }

-- Stacks ----------------------------------------------------------------------------------------

-- May these two share a stack? Lent things (Core/Carry) never mix with what a player found.
function Inventory.sameKind(a: Item, b: Item): boolean
	return a.templateId == b.templateId and a.rarity == b.rarity and a.lent == b.lent
end

-- Move n units from one stack to another of the same kind. The caller drops `from` if it is empty.
function Inventory.merge(inv: Inventory, from: Item, to: Item, n: number)
	from.quantity -= n
	to.quantity += n
	if inv.hooks then
		inv.hooks.merged(from, to)
	end
end

-- Take n units off a stack as a new item.
function Inventory.split(inv: Inventory, from: Item, n: number, newUid: string): Item
	assert(n > 0 and n < from.quantity and newUid ~= from.uid, "bad split")
	local new = table.clone(from)
	new.uid, new.quantity = newUid, n
	from.quantity -= n
	if inv.hooks then
		inv.hooks.split(from, new)
	end
	return new
end

-- Bag -------------------------------------------------------------------------------------------

-- Put an item in the bag: top up matching stacks first, then the first free spot (rotating if needed).
-- Returns true when the whole item is stored. On false, item.quantity holds what did not fit; any
-- quantity merged into stacks stays merged (and keeps the receiving stack's uid). Keys go on the keyring.
function Inventory.addToBag(inv: Inventory, item: Item): boolean
	local t = inv.db.templates[item.templateId]
	if not t then
		return false
	end
	if t.family == "key" then
		inv.keys[item.uid] = item
		return true
	end
	if t.stack_max > 1 then
		for _, p in inv.bag.placed do
			local other = p.item
			if Inventory.sameKind(other, item) and other.quantity < t.stack_max then
				local moved = math.min(item.quantity, t.stack_max - other.quantity)
				Inventory.merge(inv, item, other, moved)
				if item.quantity == 0 then
					return true
				end
			end
		end
	end
	return firstFit(inv.bag, item, t)
end

-- Place at an exact cell (drag and drop).
function Inventory.placeInBag(inv: Inventory, item: Item, x: number, y: number, rotated: boolean): boolean
	local t = inv.db.templates[item.templateId]
	return t ~= nil and inv.bag.placed[item.uid] == nil and put(inv.bag, item, t, x, y, rotated)
end

-- Move an item already in the bag to another cell.
function Inventory.moveInBag(inv: Inventory, uid: string, x: number, y: number, rotated: boolean): boolean
	local p = inv.bag.placed[uid]
	if not p then
		return false
	end
	local t = inv.db.templates[p.item.templateId]
	local w, h = size(t, rotated)
	if not fits(inv.bag, x, y, w, h, uid) then
		return false
	end
	fill(inv.bag, p, nil)
	p.x, p.y, p.w, p.h, p.rotated = x, y, w, h, rotated
	fill(inv.bag, p, uid)
	return true
end

function Inventory.removeFromBag(inv: Inventory, uid: string): Item?
	return take(inv.bag, uid)
end

function Inventory.bagItems(inv: Inventory): { Item }
	local out = {}
	for _, p in inv.bag.placed do
		table.insert(out, p.item)
	end
	return out
end

-- How many columns and rows a bag item holds: better rarities are wider.
function Inventory.bagSize(
	db: Db,
	item: { templateId: string, rarity: number, [string]: any }
): (number, number)
	local b = db.bags[item.templateId]
	if not b then
		return 0, 0
	end
	return b.cap_w + math.max(0, item.rarity - 1) * db.carry.bag_cols_per_rarity, b.cap_h
end

-- Repack every bag item into a new grid; fails (changing nothing) if they don't all fit.
local function rebag(inv: Inventory, w: number, h: number): boolean
	local g = newGrid(w, h)
	local items = Inventory.bagItems(inv)
	table.sort(items, function(a, b)
		local ta, tb = inv.db.templates[a.templateId], inv.db.templates[b.templateId]
		return ta.grid_w * ta.grid_h > tb.grid_w * tb.grid_h
	end)
	for _, it in items do
		if not firstFit(g, it, inv.db.templates[it.templateId]) then
			return false
		end
	end
	inv.bag = g
	return true
end

-- Equipment -------------------------------------------------------------------------------------

-- Equip into a slot. Returns ok, error, and the item that was in the slot (the caller puts it
-- somewhere: the bag, the floor). Swapping bags repacks the contents and fails if they don't fit.
function Inventory.equip(inv: Inventory, item: Item, slot: string): (boolean, string?, Item?)
	local want = Inventory.SLOTS[slot]
	local t = inv.db.templates[item.templateId]
	if not want then
		return false, "unknown slot", nil
	end
	if not t or t.slot ~= want then
		return false, "wrong slot", nil
	end
	if not Inventory.canClassUse(inv.class, t) then
		return false, "class cannot use", nil
	end
	if slot == "back" then
		local w, h = Inventory.bagSize(inv.db, item)
		if w == 0 or not rebag(inv, w, h) then
			return false, "bag contents do not fit", nil
		end
	end
	local previous = inv.equipped[slot]
	inv.equipped[slot] = item
	return true, nil, previous
end

function Inventory.unequip(inv: Inventory, slot: string): (Item?, string?)
	local item = inv.equipped[slot]
	if not item then
		return nil, nil
	end
	if slot == "back" and not rebag(inv, inv.db.carry.pocket_w, inv.db.carry.pocket_h) then
		return nil, "bag contents do not fit in pockets"
	end
	inv.equipped[slot] = nil
	return item, nil
end

-- Everything the character carries (equipped, bag, belt and keyring).
function Inventory.allItems(inv: Inventory): { Item }
	local out = Inventory.bagItems(inv)
	for _, list in { inv.equipped, inv.belt :: any, inv.keys } do
		for _, it in list do
			table.insert(out, it)
		end
	end
	return out
end

-- Stats -----------------------------------------------------------------------------------------

export type Stats = {
	weightKg: number,
	armorPhys: number,
	armorMag: number,
	movePenaltyPct: number,
	noise: number,
	plate: boolean,
	speed: number, -- class move_speed units (cm/s), after armour and weight
	weaponDamage: number,
	maxHealth: number, -- added by affixes, like the next two
	maxStamina: number,
	staminaRegenPct: number,
}

-- What an item's affixes give for one stat.
local function affix(db: Db, item: Item, stat: string): number
	local sum = 0
	for id, value in item.affixes or {} do
		local a = db.affixes[id]
		if a and a.stat == stat then
			sum += value
		end
	end
	return sum
end

-- Used up completely: it works badly until the smith repairs it.
function Inventory.wornOut(db: Db, item: Item): boolean
	local t = db.templates[item.templateId]
	return t.durability > 0 and (item.wear or 0) >= t.durability
end

-- The damage and armour of this very item, with its rarity, affixes and wear.
function Inventory.power(db: Db, item: Item): (number, number)
	local t = db.templates[item.templateId]
	local r = db.rarities[item.rarity]
	local base = if r then r.base_power_mult else 1
	local worn = if Inventory.wornOut(db, item) then db.carry.worn_out_mult else 1
	local damage = 0
	if t.damage > 0 then
		damage = (t.damage * base + affix(db, item, "physical_damage"))
			* (1 + affix(db, item, "physical_damage_pct") / 100)
	end
	return damage * worn, (t.armor_phys * base + affix(db, item, "armor_phys")) * worn
end

function Inventory.stats(inv: Inventory): Stats
	local db = inv.db
	local s: Stats = {
		weightKg = 0,
		armorPhys = 0,
		armorMag = 0,
		movePenaltyPct = 0,
		noise = 0,
		plate = false,
		speed = 0,
		weaponDamage = 0,
		maxHealth = 0,
		maxStamina = 0,
		staminaRegenPct = 0,
	}
	local carryKg, speedPct = db.carry.free_carry_kg, 0
	for _, it in Inventory.allItems(inv) do
		s.weightKg += db.templates[it.templateId].weight_kg * it.quantity
	end
	for slot, it in inv.equipped do
		local t = db.templates[it.templateId]
		s.armorPhys += select(2, Inventory.power(db, it))
		s.armorMag += t.armor_mag
		s.movePenaltyPct += t.move_penalty_pct
		s.noise += math.max(0, t.noise - affix(db, it, "noise_reduction"))
		s.maxHealth += affix(db, it, "max_health")
		s.maxStamina += affix(db, it, "max_stamina")
		s.staminaRegenPct += affix(db, it, "stamina_regen_pct")
		speedPct += affix(db, it, "move_speed_pct")
		carryKg += affix(db, it, "carry_capacity_kg")
		if slot == "chest" and t.family == "plate" then
			s.plate = true
		end
	end
	local weapon = inv.equipped.primary
	s.weaponDamage = if weapon then (Inventory.power(db, weapon)) else 0
	local over = math.max(0, s.weightKg - carryKg)
	local mult = math.max(
		db.carry.min_speed_mult,
		(1 + (speedPct - s.movePenaltyPct) / 100) - over * db.carry.speed_loss_per_kg
	)
	s.speed = inv.class.move_speed * mult
	return s
end

-- Containers (bodies, chests) -------------------------------------------------------------------

-- A dead character becomes a body holding everything they carried.
function Inventory.toBody(inv: Inventory): Container
	local body = { items = Inventory.allItems(inv) }
	inv.equipped, inv.belt, inv.keys = {}, {}, {}
	inv.bag = newGrid(inv.db.carry.pocket_w, inv.db.carry.pocket_h)
	return body
end

-- Move one item from a container into the bag. Partial stacks stay in the container.
function Inventory.lootFrom(inv: Inventory, container: Container, uid: string): boolean
	for i, it in container.items do
		if it.uid == uid then
			local stored = Inventory.addToBag(inv, it)
			if stored then
				table.remove(container.items, i)
			end
			return stored
		end
	end
	return false
end

-- Drop a bag item or a key into a container (the floor or a chest).
function Inventory.dropTo(inv: Inventory, container: Container, uid: string): boolean
	local it = take(inv.bag, uid) or inv.keys[uid]
	inv.keys[uid] = nil
	if not it then
		return false
	end
	table.insert(container.items, it)
	return true
end

return Inventory
