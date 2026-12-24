--!strict
-- One place that loads generated data and builds the lookups the Core modules need.
local Generated = script.Parent:WaitForChild("Generated")
local Core = script.Parent.Parent:WaitForChild("Core")

local Combat = require(Core:WaitForChild("Combat"))
local Loot = require(Core:WaitForChild("Loot"))
local Inventory = require(Core:WaitForChild("Inventory"))
local Extraction = require(Core:WaitForChild("Extraction"))
local Hollowed = require(Core:WaitForChild("Hollowed"))

local function g(folder: string, name: string): any
	return (require :: any)(Generated:WaitForChild(folder):WaitForChild(name)) -- path built at runtime
end

local templates = g("Items", "ItemTemplates")

local classes = {}
for _, c in g("Classes", "Classes") do
	classes[c.id] = c
end

local enemies = {}
for _, e in g("Enemies", "Enemies") do
	enemies[e.id] = e
end

local consumables = {}
for _, c in g("Items", "Consumables") do
	consumables[c.item] = c
end

local rarityByIndex = {}
for _, r in g("Items", "Rarities") do
	rarityByIndex[r.rarity] = r
end

return table.freeze({
	combat = Combat.rules(g("Combat", "CombatRules"), g("Combat", "Attacks")),
	loot = Loot.index({
		templates = templates,
		rarities = g("Items", "Rarities"),
		rarityWeights = g("Loot", "RarityWeights"),
		lootTables = g("Loot", "LootTables"),
		families = g("Loot", "Families"),
	}),
	items = Inventory.db(templates, g("Items", "Bags"), g("Items", "CarryRules")),
	extractions = Extraction.rows(g("Raid", "Extractions")),
	classes = classes,
	enemies = enemies,
	ai = Hollowed.rules(g("Enemies", "AiRules")),
	rarities = rarityByIndex,
	consumables = consumables, -- by item template id (consumables.csv)
})
