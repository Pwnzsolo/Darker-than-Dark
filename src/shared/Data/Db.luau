--!strict
-- One place that loads generated data and builds the lookups the Core modules need.
local Generated = script.Parent:WaitForChild("Generated")
local Core = script.Parent.Parent:WaitForChild("Core")

local Combat = require(Core:WaitForChild("Combat"))
local Loot = require(Core:WaitForChild("Loot"))
local Inventory = require(Core:WaitForChild("Inventory"))
local Extraction = require(Core:WaitForChild("Extraction"))
local Hollowed = require(Core:WaitForChild("Hollowed"))
local Abilities = require(Core:WaitForChild("Abilities"))
local Affixes = require(Core:WaitForChild("Affixes"))
local Crafting = require(Core:WaitForChild("Crafting"))
local HubModel = require(Core:WaitForChild("HubModel"))
local Merchant = require(Core:WaitForChild("Merchant"))
local Profile = require(Core:WaitForChild("Profile"))
local Progression = require(Core:WaitForChild("Progression"))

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

local townRules: { [string]: number } = {}
for _, r in g("Town", "TownRules") do
	townRules[r.param] = r.value
end

local consumables = {}
for _, c in g("Items", "Consumables") do
	consumables[c.item] = c
end

local rarityByIndex = {}
for _, r in g("Items", "Rarities") do
	rarityByIndex[r.rarity] = r
end

local combat = Combat.rules(g("Combat", "CombatRules"), g("Combat", "Attacks"))

-- What each class starts with at level 1 (unlocks.csv, in its order): four abilities, the ultimate, perks.
local abilityRules = Abilities.rules(
	g("Classes", "Abilities"),
	g("Classes", "Effects"),
	g("Classes", "Perks"),
	g("Classes", "ClassRules"),
	combat
)
export type Starter = { abilities: { string }, perks: { string }, ultimate: string? }
local starters: { [string]: Starter } = {}
for _, u in g("Classes", "Unlocks") do
	if u.level == 1 then
		local s: Starter = starters[u.class] or { abilities = {}, perks = {}, ultimate = nil }
		starters[u.class] = s
		local a = abilityRules.abilities[u.unlock]
		if a == nil then
			table.insert(s.perks, u.unlock)
		elseif a.slot == "ultimate" then
			s.ultimate = u.unlock
		else
			table.insert(s.abilities, u.unlock)
		end
	end
end

-- Only affixes with an effect in the raid are found, sold or added by the smith (Inventory.AFFIX_STATS).
local affixRows = {}
for _, a in g("Items", "Affixes") do
	if Inventory.AFFIX_STATS[a.stat] then
		table.insert(affixRows, a)
	end
end
local rarityRows, classRows = g("Items", "Rarities"), g("Classes", "Classes")
local items = Inventory.db(templates, g("Items", "Bags"), g("Items", "CarryRules"), rarityRows, affixRows)
local affixes = Affixes.db(affixRows, rarityRows)
local profile = Profile.db(items, g("Profile", "Rules"), classRows, rarityRows)

-- What the town needs (Core/HubModel, TownModel and Carry).
local stalls = {
	hub = HubModel.db(
		profile,
		Progression.db(
			g("Classes", "XpRules"),
			g("Classes", "XpCurve"),
			g("Classes", "Unlocks"),
			classRows,
			g("Enemies", "Enemies"),
			abilityRules
		),
		classRows,
		rarityRows,
		affixRows
	),
	merchant = Merchant.db(
		profile,
		affixes,
		templates,
		g("Loot", "Families"),
		g("Town", "Merchants"),
		g("Town", "Stock"),
		g("Town", "TownRules")
	),
	crafting = Crafting.db(profile, g("Town", "Recipes")),
}

return table.freeze({
	combat = combat,
	abilities = abilityRules,
	starters = starters,
	loot = Loot.index({
		templates = templates,
		rarities = g("Items", "Rarities"),
		rarityWeights = g("Loot", "RarityWeights"),
		lootTables = g("Loot", "LootTables"),
		families = g("Loot", "Families"),
	}),
	items = items,
	affixes = affixes,
	stalls = stalls,
	extractions = Extraction.rows(g("Raid", "Extractions")),
	classes = classes,
	enemies = enemies,
	ai = Hollowed.rules(g("Enemies", "AiRules")),
	rarities = rarityByIndex,
	town = townRules, -- town_rules.csv: parties and the queue
	consumables = consumables, -- by item template id (consumables.csv)
})
