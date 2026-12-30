--!strict
-- Server-side loot roller. Port of tools/datacheck/gamedata (Roll/rollRarity) so the balance
-- report and the game use the same rules. Pure: data tables and RNG are passed in.

local Loot = {}

export type Drop = { templateId: string, rarity: number, quantity: number, value: number }

export type Data = {
	templates: { any },
	rarities: { any },
	rarityWeights: { any },
	lootTables: { any },
	families: { any },
}

local RARITY_COLS = { "worn", "common", "fine", "rare", "relic", "legendary" }

type Index = {
	templateById: { [string]: any },
	tables: { [string]: { any } },
	familyGroup: { [string]: { [string]: boolean } },
	data: Data,
}

-- Build lookup tables once per server.
function Loot.index(data: Data): Index
	local idx: Index = { templateById = {}, tables = {}, familyGroup = {}, data = data }
	for _, t in data.templates do
		idx.templateById[t.id] = t
	end
	for _, e in data.lootTables do
		local list = idx.tables[e.table_id]
		if not list then
			list = {}
			idx.tables[e.table_id] = list
		end
		table.insert(list, e)
	end
	for _, f in data.families do
		local set = {}
		for _, fam in f.template_families do
			set[fam] = true
		end
		idx.familyGroup[f.family_group] = set
	end
	return idx
end

local function pickWeighted(rng: any, entries: { any }): any
	local total = 0
	for _, e in entries do
		total += e.weight
	end
	local n = rng:int(0, total - 1)
	for _, e in entries do
		n -= e.weight
		if n < 0 then
			return e
		end
	end
	return entries[#entries]
end

-- Stackables, valuables and currency don't roll rarity: always Common. A bag's rarity makes it bigger.
local function rollsRarity(t: any): boolean
	return t.slot ~= "loot" and t.slot ~= "utility"
end
Loot.rollsRarity = rollsRarity

function Loot.rollRarity(idx: Index, rng: any, sourceTier: string, layer: number): number
	local row: any = nil
	for _, r in idx.data.rarityWeights do
		if r.source_tier == sourceTier and r.layer <= layer then
			if row == nil or r.layer > row.layer then
				row = r
			end
		end
	end
	if row == nil then
		return 1
	end
	local total = 0
	for _, k in RARITY_COLS do
		total += row[k] :: number
	end
	local n = rng:int(0, total - 1)
	for i, k in RARITY_COLS do
		n -= row[k]
		if n < 0 then
			return i - 1
		end
	end
	return 1
end

local function makeDrop(idx: Index, rng: any, t: any, e: any, sourceTier: string, layer: number): Drop
	local qty = math.max(1, rng:int(e.qty_min, e.qty_max))
	local rarity = if rollsRarity(t) then Loot.rollRarity(idx, rng, sourceTier, layer) else 1
	local mult = idx.data.rarities[rarity + 1].value_mult
	return { templateId = t.id, rarity = rarity, quantity = qty, value = t.base_value * qty * mult }
end

-- Roll a loot table for a source tier ("container_small", "monster_elite", ...) at a dungeon layer.
function Loot.roll(idx: Index, rng: any, tableId: string, sourceTier: string, layer: number): { Drop }
	local entries = idx.tables[tableId]
	local out: { Drop } = {}
	if not entries or #entries == 0 then
		return out
	end
	local rolls = rng:int(entries[1].rolls_min, entries[1].rolls_max)
	for _ = 1, rolls do
		local e = pickWeighted(rng, entries)
		if e.entry_type == "item" then
			table.insert(out, makeDrop(idx, rng, idx.templateById[e.ref], e, sourceTier, layer))
		elseif e.entry_type == "item_family" then
			local fams = idx.familyGroup[e.ref]
			local cands = {}
			for _, t in idx.data.templates do
				if fams[t.family] then
					table.insert(cands, t)
				end
			end
			if #cands > 0 then
				table.insert(out, makeDrop(idx, rng, cands[rng:int(1, #cands)], e, sourceTier, layer))
			end
		end
	end
	return out
end

-- The same drops in stacks no bigger than the game allows: a hoard of 140 coins is three stacks.
function Loot.stacks(idx: Index, drops: { Drop }): { Drop }
	local out: { Drop } = {}
	for _, d in drops do
		local most = idx.templateById[d.templateId].stack_max
		local rest = d.quantity
		while rest > 0 do
			local part = table.clone(d)
			part.quantity = math.min(rest, most)
			part.value = d.value * part.quantity / d.quantity
			table.insert(out, part)
			rest -= part.quantity
		end
	end
	return out
end

return Loot
