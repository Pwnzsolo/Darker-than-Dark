--!strict
-- R0 smoke test: proves Rojo sync, shared modules and generated data all load on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Core = Shared:WaitForChild("Core")
local Generated = Shared:WaitForChild("Data"):WaitForChild("Generated")

local Rng = require(Core:WaitForChild("Rng"))
local Loot = require(Core:WaitForChild("Loot"))

local function data(folder: string, name: string): any
	return require(Generated:WaitForChild(folder):WaitForChild(name))
end

local idx = Loot.index({
	templates = data("Items", "ItemTemplates"),
	rarities = data("Items", "Rarities"),
	rarityWeights = data("Loot", "RarityWeights"),
	lootTables = data("Loot", "LootTables"),
	families = data("Loot", "Families"),
})

local drops = Loot.roll(idx, Rng.new(os.time()), "lt_container_large", "container_large", 1)
local names = {}
for _, d in drops do
	table.insert(names, string.format("%s (rarity %d) x%d", d.templateId, d.rarity, d.quantity))
end
print(
	string.format(
		"[Lewter] server boot OK: %d item templates; sample chest: %s",
		#idx.data.templates,
		table.concat(names, ", ")
	)
)
