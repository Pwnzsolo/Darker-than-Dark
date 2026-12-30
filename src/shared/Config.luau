--!strict
-- R1 playtest settings. Gameplay numbers live in /Data; this file is only for the prototype harness.
return table.freeze({
	Class = "warrior", -- what a new player starts as; they pick another in the stash window
	-- Lent to anyone who goes in without a weapon, in Worn quality (Core/Carry). No slot: on the belt.
	Kits = table.freeze({
		warrior = {
			{ slot = "chest", template = "arm_gambeson" },
			{ slot = "head", template = "arm_leather_cap" },
			{ slot = "primary", template = "wpn_arming_sword" },
			{ slot = "utility1", template = "use_torch" },
			{ template = "use_bandage", quantity = 3 },
		},
		mage = {
			{ slot = "chest", template = "arm_robe" },
			{ slot = "head", template = "arm_cloth_hood" },
			{ slot = "primary", template = "wpn_ash_staff" },
			{ slot = "utility1", template = "use_torch" },
			{ template = "use_bandage", quantity = 3 },
		},
		-- no torch: a Rogue who carries a light can't hide
		rogue = {
			{ slot = "chest", template = "arm_leather_jerkin" },
			{ slot = "head", template = "arm_leather_cap" },
			{ slot = "primary", template = "wpn_dirk" },
			{ template = "use_bandage", quantity = 3 },
		},
		ranger = {
			{ slot = "chest", template = "arm_leather_jerkin" },
			{ slot = "head", template = "arm_leather_cap" },
			{ slot = "primary", template = "wpn_short_bow" },
			{ slot = "utility1", template = "use_torch" },
			{ template = "use_bandage", quantity = 3 },
		},
		cleric = {
			{ slot = "chest", template = "arm_gambeson" },
			{ slot = "head", template = "arm_leather_cap" },
			{ slot = "primary", template = "wpn_flanged_mace" },
			{ slot = "offhand", template = "off_buckler" },
			{ slot = "utility1", template = "use_torch" },
			{ template = "use_bandage", quantity = 2 },
		},
		necromancer = {
			{ slot = "chest", template = "arm_robe" },
			{ slot = "head", template = "arm_cloth_hood" },
			{ slot = "primary", template = "wpn_ash_staff" },
			{ slot = "utility1", template = "use_torch" },
			{ template = "use_bandage", quantity = 3 },
		},
		paladin = {
			{ slot = "chest", template = "arm_gambeson" },
			{ slot = "head", template = "arm_mail_coif" },
			{ slot = "primary", template = "wpn_arming_sword" },
			{ slot = "offhand", template = "off_heater_shield" },
			{ slot = "utility1", template = "use_torch" },
			{ template = "use_bandage", quantity = 2 },
		},
		shadow_knight = {
			{ slot = "chest", template = "arm_gambeson" },
			{ slot = "head", template = "arm_mail_coif" },
			{ slot = "primary", template = "wpn_longsword" },
			{ slot = "utility1", template = "use_torch" },
			{ template = "use_bandage", quantity = 2 },
		},
	}),
	-- Every class can be played without earning it, for test builds. The Class Book still says how each one will be earned.
	-- Switch it off before the game is published.
	AllClasses = true,
	StartLevel = 1, -- in Studio only: the level every class starts at, to try abilities and talents
	-- New players start in the Town Square and enter the dungeon through the raid gate.
	StartInTown = true,
	-- Trading between players in the village (Services/TradeService). Off until the game is published and the checks in
	-- SPEC_ITEM_LEDGER section 8 have passed: only then does a trade outlive the server. Set it to true to try it in Studio.
	Trading = false,
	RespawnDelayS = 8,
	StudsPerMetre = 3.5,
	LootRange = 10, -- studs; server rejects loot requests from further away
	Layer = 1, -- which floor a raid starts on, to try a lower one (shared/Floors)
	FloorApart = 1600, -- studs between the middles of two floors: far enough that one never streams in with another
	-- Raid map (Core/Layout): 0 = a new seed every server; set a number to replay one map.
	LayoutSeed = 0,
	DarknessSpeed = 1, -- for tests: 10 closes the floors ten times as fast (Data/Raid/darkness.csv has the times)
	LayoutSize = 0, -- cells per side (minimum 4; a cell is 40 studs); 0 = as dungeons.csv says
	Season = "", -- "" = by the calendar (seasons.csv), "halloween" to try it now, "none" for no season
	DoorLockS = 3, -- seconds to lock or unlock a door
	DoorReach = 10, -- studs from a doorway to use its door
	ChestCheckS = 3, -- seconds to look a chest over for traps before opening it
	LightReach = 18, -- studs to a lamp or fire that a player can put out or light
	LightRelightS = 1, -- lighting one takes this long; putting it out is quick
})
