local Rng = require("../../src/shared/Core/Rng")
local Loot = require("../../src/shared/Core/Loot")
local G = "../../src/shared/Data/Generated/"
local data = {
	templates = require(G .. "Items/ItemTemplates"),
	rarities = require(G .. "Items/Rarities"),
	rarityWeights = require(G .. "Loot/RarityWeights"),
	lootTables = require(G .. "Loot/LootTables"),
	families = require(G .. "Loot/Families"),
}

return function(T)
	local idx = Loot.index(data)

	T.test("every loot table produces valid drops", function()
		local rng = Rng.new(1)
		for tableId in idx.tables do
			for _ = 1, 200 do
				for _, d in Loot.roll(idx, rng, tableId, "container_large", 3) do
					T.ok(idx.templateById[d.templateId], "unknown template " .. d.templateId)
					T.ok(d.rarity >= 0 and d.rarity <= 5)
					T.ok(d.quantity >= 1)
				end
			end
		end
	end)

	T.test("loot lies in stacks a save accepts, and none of it is lost", function()
		local rng = Rng.new(5)
		for tableId in idx.tables do
			for _ = 1, 200 do
				local rolled = Loot.roll(idx, rng, tableId, "container_large", 3)
				local units, value = 0, 0
				for _, d in rolled do
					units += d.quantity
					value += d.value
				end
				for _, d in Loot.stacks(idx, rolled) do
					T.ok(d.quantity >= 1 and d.quantity <= idx.templateById[d.templateId].stack_max, tableId)
					units -= d.quantity
					value -= d.value
				end
				T.eq(units, 0)
				T.ok(math.abs(value) < 1e-6)
			end
		end
	end)

	T.test("boss drops are far richer than basic monsters (matches Go balance report)", function()
		local rng = Rng.new(2)
		local function avg(tbl, tier)
			local total = 0
			for _ = 1, 3000 do
				for _, d in Loot.roll(idx, rng, tbl, tier, 3) do
					total += d.value
				end
			end
			return total / 3000
		end
		local boss, elite, basic =
			avg("lt_abbess", "boss"), avg("lt_bulwark", "monster_elite"), avg("lt_hollowed", "monster_basic")
		T.ok(
			boss > 3 * elite and elite > 3 * basic,
			string.format("boss %.0f elite %.0f basic %.0f", boss, elite, basic)
		)
	end)

	T.test("layer 1 small containers almost never give legendaries", function()
		local rng = Rng.new(3)
		local legendary = 0
		for _ = 1, 20000 do
			if Loot.rollRarity(idx, rng, "container_small", 1) == 5 then
				legendary += 1
			end
		end
		T.eq(legendary, 0, "layer-1 small container legendary weight is 0")
	end)
end
