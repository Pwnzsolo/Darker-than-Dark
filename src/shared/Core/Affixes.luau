--!strict
-- The affix budget (K-17): which affixes an item may have, how many, and how high each may roll. Rarity
-- sets the budget (rarities.csv), affixes.csv the pool. Shared by whoever creates gear (loot, merchants)
-- and by the smith, so upgraded gear can never pass found gear. Pure: no Roblox services.
local Affixes = {}

export type Set = { [string]: number } -- affix id -> value

export type Db = {
	list: { any }, -- affixes.csv, in file order
	byId: { [string]: any },
	rarities: { [number]: any },
}

function Affixes.db(affixRows: { any }, rarityRows: { any }): Db
	local db: Db = { list = affixRows, byId = {}, rarities = {} }
	for _, a in affixRows do
		db.byId[a.id] = a
	end
	for _, r in rarityRows do
		db.rarities[r.rarity] = r
	end
	return db
end

-- Weapons, armour, shields and jewellery. Bags, consumables and valuables never have affixes.
function Affixes.isGear(t: any): boolean
	return t.slot ~= "loot" and t.slot ~= "utility" and t.slot ~= "back"
end

-- How many affixes an item of this template and rarity may have.
function Affixes.most(t: any, rarity: number, db: Db): number
	return if Affixes.isGear(t) then db.rarities[rarity].affixes_max else 0
end

local function overlaps(a: { string }, b: { string }): boolean
	for _, v in a do
		if v == "any" or table.find(b, v) or table.find(b, "any") then
			return true
		end
	end
	return false
end

-- Can this affix be on this template at all? `families` in affixes.csv holds item families and slots.
function Affixes.suits(affix: any, t: any): boolean
	if not Affixes.isGear(t) or not overlaps(affix.classes, t.classes) then
		return false
	end
	for _, f in affix.families do
		if f == "any" or f == t.family or f == t.slot or (f == "gauntlets" and t.slot == "hands") then
			return true
		end
	end
	return false
end

local function groupTaken(affix: any, have: Set, db: Db): boolean
	for id in have do
		local other = db.byId[id]
		if
			id == affix.id or (affix.exclusive_group ~= "" and other.exclusive_group == affix.exclusive_group)
		then
			return true
		end
	end
	return false
end

-- The affixes that could still be added.
function Affixes.pool(t: any, have: Set, db: Db): { any }
	local out = {}
	for _, a in db.list do
		if Affixes.suits(a, t) and not groupTaken(a, have, db) then
			table.insert(out, a)
		end
	end
	return out
end

-- Add one random affix from the pool, or nothing if the pool is empty. Better rarities never roll the
-- lowest values (affix_roll_floor).
function Affixes.addOne(rng: any, t: any, rarity: number, have: Set, db: Db): string?
	local pool = Affixes.pool(t, have, db)
	local total = 0
	for _, a in pool do
		total += a.weight
	end
	if total == 0 then
		return nil
	end
	local n = rng:int(0, total - 1)
	for _, a in pool do
		n -= a.weight
		if n < 0 then
			local low = math.ceil(a.min + (a.max - a.min) * db.rarities[rarity].affix_roll_floor)
			have[a.id] = rng:int(low, a.max)
			return a.id
		end
	end
	return nil
end

-- The affixes for a new item. nil if it has none, which is how items without affixes are stored.
function Affixes.roll(rng: any, t: any, rarity: number, db: Db): Set?
	local r = db.rarities[rarity]
	local have: Set = {}
	if Affixes.isGear(t) then
		for _ = 1, rng:int(r.affixes_min, r.affixes_max) do
			Affixes.addOne(rng, t, rarity, have, db)
		end
	end
	return if next(have) then have else nil
end

-- nil if the affixes are within the budget, or why not.
function Affixes.check(t: any, rarity: number, have: Set?, db: Db): string?
	local count = 0
	local groups = {}
	for id, value in have or {} do
		local a = db.byId[id]
		count += 1
		if a == nil or not Affixes.suits(a, t) then
			return "wrong_affix"
		elseif value < a.min or value > a.max then
			return "bad_roll"
		elseif a.exclusive_group ~= "" and groups[a.exclusive_group] then
			return "exclusive"
		end
		groups[a.exclusive_group] = true
	end
	return if count > Affixes.most(t, rarity, db) then "over_budget" else nil
end

return Affixes
