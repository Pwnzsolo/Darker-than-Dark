-- The generated data and lookups that the quest and trade tests share.
local Abilities = require("../src/shared/Core/Abilities")
local Affixes = require("../src/shared/Core/Affixes")
local Combat = require("../src/shared/Core/Combat")
local Contracts = require("../src/shared/Core/Contracts")
local Hub = require("../src/shared/Core/HubModel")
local Inventory = require("../src/shared/Core/Inventory")
local Merchant = require("../src/shared/Core/Merchant")
local Profile = require("../src/shared/Core/Profile")
local Progression = require("../src/shared/Core/Progression")
local G = "../src/shared/Data/Generated/"

local classRows: any = require(G .. "Classes/Classes")
local rarityRows: any = require(G .. "Items/Rarities")
local affixRows: any = require(G .. "Items/Affixes")
local templates: any = require(G .. "Items/ItemTemplates")
local townRows: any = require(G .. "Town/TownRules")
local profile = Profile.db(
	Inventory.db(
		templates,
		require(G .. "Items/Bags") :: any,
		require(G .. "Items/CarryRules") :: any,
		rarityRows,
		affixRows
	),
	require(G .. "Profile/Rules") :: any,
	classRows,
	rarityRows
)

return {
	profile = profile,
	hub = Hub.db(
		profile,
		Progression.db(
			require(G .. "Classes/XpRules") :: any,
			require(G .. "Classes/XpCurve") :: any,
			classRows,
			require(G .. "Enemies/Enemies") :: any,
			Abilities.rules(
				require(G .. "Classes/Abilities") :: any,
				require(G .. "Classes/Effects") :: any,
				require(G .. "Classes/Talents") :: any,
				require(G .. "Classes/TalentEffects") :: any,
				require(G .. "Classes/ClassRules") :: any,
				Combat.rules(require(G .. "Combat/CombatRules") :: any, require(G .. "Combat/Attacks") :: any)
			)
		),
		classRows,
		rarityRows,
		affixRows,
		townRows
	),
	merchant = Merchant.db(
		profile,
		Affixes.db(affixRows, rarityRows),
		templates,
		require(G .. "Loot/Families") :: any,
		require(G .. "Town/Merchants") :: any,
		require(G .. "Town/Stock") :: any,
		townRows,
		Contracts.db(
			require(G .. "Town/Contracts") :: any,
			require(G .. "Town/Guilds") :: any,
			require(G .. "Town/GuildRanks") :: any,
			require(G .. "Town/Quests") :: any
		)
	),
}
