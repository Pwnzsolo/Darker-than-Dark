--!strict
-- Rolls Core/Loot many times and prints what each source gives, as Markdown (K-18). Run from the repo:
--   lune run tools/loot_report [rolls per source]
-- The hand-written notes around these tables are in docs/balance/LOOT.md.
local process = require("@lune/process")

local Layout = require("../src/shared/Core/Layout")
local Loot = require("../src/shared/Core/Loot")
local Rng = require("../src/shared/Core/Rng")

local enemies: any = require("../src/shared/Data/Generated/Enemies/Enemies")
local idx = Loot.index({
	templates = require("../src/shared/Data/Generated/Items/ItemTemplates") :: any,
	rarities = require("../src/shared/Data/Generated/Items/Rarities") :: any,
	rarityWeights = require("../src/shared/Data/Generated/Loot/RarityWeights") :: any,
	lootTables = require("../src/shared/Data/Generated/Loot/LootTables") :: any,
	families = require("../src/shared/Data/Generated/Loot/Families") :: any,
})
local rules = Layout.rules(
	require("../src/shared/Data/Generated/World/LayoutRules") :: any,
	require("../src/shared/Data/Generated/World/LayoutKinds") :: any,
	require("../src/shared/Data/Generated/World/LayoutPacks") :: any
)

local ROLLS = tonumber(process.args[1]) or 20000
local MAPS = 300

type Source = { name: string, table: string, tier: string }
type Stats = { empty: number, items: number, gold: number, gear: { number } }

local sources: { Source } = {
	{ name = "Small chest", table = "lt_container_small", tier = "container_small" },
	{ name = "Large chest", table = "lt_container_large", tier = "container_large" },
	{ name = "Sealed cache", table = "lt_sealed_cache", tier = "sealed_cache" },
}
for _, e in enemies do
	table.insert(sources, { name = e.name, table = e.loot_table, tier = e.source_tier })
end

local function measure(s: Source, layer: number): Stats
	local rng = Rng.new(1000 + layer)
	local out: Stats = { empty = 0, items = 0, gold = 0, gear = { 0, 0, 0, 0, 0, 0 } }
	for _ = 1, ROLLS do
		local drops = Loot.roll(idx, rng, s.table, s.tier, layer)
		if #drops == 0 then
			out.empty += 1 / ROLLS
		end
		for _, d in drops do
			out.items += 1 / ROLLS
			out.gold += d.value / ROLLS
			if Loot.rollsRarity(idx.templateById[d.templateId]) then
				out.gear[d.rarity + 1] += 1 / ROLLS
			end
		end
	end
	return out
end

local results: { [string]: { Stats } } = {}
-- A tier without rarity weights at a layer isn't met there (the boss is only on layer 3).
local function met(s: Source, layer: number): boolean
	for _, r in idx.data.rarityWeights do
		if r.source_tier == s.tier and r.layer <= layer then
			return true
		end
	end
	return false
end

local function value(s: Source, layer: number): string
	return if met(s, layer) then string.format("%.0f", results[s.name][layer].gold) else "-"
end

for _, s in sources do
	results[s.name] = { measure(s, 1), measure(s, 2), measure(s, 3) }
end

print(`{ROLLS} rolls per source.\n`)
print("| Source | Empty | Items | Value, layer 1 | Layer 2 | Layer 3 |\n|---|---|---|---|---|---|")
for _, s in sources do
	local r = results[s.name]
	print(
		string.format(
			"| %s | %.0f%% | %.1f | %s | %s | %s |",
			s.name,
			r[1].empty * 100,
			r[1].items,
			value(s, 1),
			value(s, 2),
			value(s, 3)
		)
	)
end

print("\nShare of the gear that is each rarity, layer 1 then layer 3:\n")
print(
	"| Source | Gear pieces | Worn | Common | Fine | Rare | Relic | Legendary |\n|---|---|---|---|---|---|---|---|"
)
for _, s in sources do
	local a, b = results[s.name][1].gear, results[s.name][3].gear
	local na, nb = 0, 0
	for i = 1, 6 do
		na += a[i]
		nb += b[i]
	end
	local cells = {}
	for i = 1, 6 do
		local first = if met(s, 1) then string.format("%.1f%%", a[i] / math.max(na, 1e-9) * 100) else "-"
		table.insert(cells, string.format("%s / %.1f%%", first, b[i] / math.max(nb, 1e-9) * 100))
	end
	print(string.format("| %s | %.2f | %s |", s.name, na, table.concat(cells, " | ")))
end

-- A full clear of the 4x4 map: count what Core/Layout places, then add up the averages.
local byId: { [string]: string } = {}
for _, e in enemies do
	byId[e.id] = e.name
end
local count: { [string]: number } = {}
for seed = 1, MAPS do
	local layout = Layout.generate(seed, { width = 4, height = 4, players = 4, rules = rules })
	for _, room in layout.rooms do
		for _, chest in room.chests do
			local name = if chest.large then "Large chest" else "Small chest"
			count[name] = (count[name] or 0) + 1 / MAPS
		end
		for _, pack in room.packs do
			local name = byId[pack.enemy]
			count[name] = (count[name] or 0) + pack.count / MAPS
		end
	end
end
print(`\nFull clear of a 4x4 map, average of {MAPS} maps:\n`)
print("| Source | On the map | Value, layer 1 | Layer 2 | Layer 3 |\n|---|---|---|---|---|")
local total, things = { 0, 0, 0 }, 0
for _, s in sources do
	local n = count[s.name]
	if n then
		local v = {}
		for layer = 1, 3 do
			v[layer] = n * results[s.name][layer].gold
			total[layer] += v[layer]
		end
		things += n * results[s.name][1].items
		print(string.format("| %s | %.1f | %.0f | %.0f | %.0f |", s.name, n, v[1], v[2], v[3]))
	end
end
print(
	string.format(
		"| **Total** | %.0f items | **%.0f** | **%.0f** | **%.0f** |",
		things,
		total[1],
		total[2],
		total[3]
	)
)
