-- The promises of docs/balance/LOOT.md, so a later table change can't quietly break them.
local Loot = require("../../src/shared/Core/Loot")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/"
local idx = Loot.index({
	templates = require(G .. "Items/ItemTemplates"),
	rarities = require(G .. "Items/Rarities"),
	rarityWeights = require(G .. "Loot/RarityWeights"),
	lootTables = require(G .. "Loot/LootTables"),
	families = require(G .. "Loot/Families"),
} :: any)

-- Share of empty rolls and average value.
local function measure(tableId: string, tier: string, layer: number): (number, number)
	local rng, empty, gold, n = Rng.new(18 + layer), 0, 0, 10000
	for _ = 1, n do
		local drops = Loot.roll(idx, rng, tableId, tier, layer)
		if #drops == 0 then
			empty += 1
		end
		for _, d in drops do
			gold += d.value
		end
	end
	return empty / n, gold / n
end

return function(T)
	T.test("loot balance: a body is empty at most about 1 time in 4", function()
		for _, e in require(G .. "Enemies/Enemies") :: any do
			local empty = measure(e.loot_table, e.source_tier, 3)
			T.ok(empty <= 0.27, `{e.id}: {empty}`)
			if e.tier ~= "basic" then
				T.eq(empty, 0, e.id)
			end
		end
	end)

	T.test("loot balance: chests always give something", function()
		for tableId, entries in idx.tables do
			if string.find(tableId, "container") or string.find(tableId, "cache") then
				T.ok(entries[1].rolls_min >= 1, tableId)
				for _, e in entries do
					T.ok(e.entry_type ~= "nothing", tableId)
				end
			end
		end
	end)

	T.test("loot balance: every source pays more on a deeper layer", function()
		for _, s in
			{
				{ "lt_container_small", "container_small" },
				{ "lt_container_large", "container_large" },
				{ "lt_sealed_cache", "sealed_cache" },
				{ "lt_hollowed", "monster_basic" },
				{ "lt_lampwraith", "monster_basic" },
				{ "lt_bonewright", "monster_basic" },
				{ "lt_choir_sister", "monster_elite" },
				{ "lt_gloamstalker", "monster_elite" },
				{ "lt_bulwark", "monster_elite" },
			}
		do
			local _, first = measure(s[1], s[2], 1)
			local _, last = measure(s[1], s[2], 3)
			T.ok(last > first * 1.1, `{s[1]}: {first} on layer 1, {last} on layer 3`)
		end
	end)

	T.test("loot balance: rarer sources pay better", function()
		local function value(tableId: string, tier: string): number
			return (select(2, measure(tableId, tier, 3)))
		end
		local body = value("lt_hollowed", "monster_basic")
		local small = value("lt_container_small", "container_small")
		local elite = value("lt_choir_sister", "monster_elite")
		local large = value("lt_container_large", "container_large")
		local cache = value("lt_sealed_cache", "sealed_cache")
		local boss = value("lt_abbess", "boss")
		T.ok(body * 2 < small and small < elite and elite < large and large * 2 < cache and cache < boss)
	end)
end
