--!strict
-- R1 playtest settings. Gameplay numbers live in /Data; this file is only for the prototype harness.
return table.freeze({
	Class = "warrior",
	-- Starting loadout for every player (template ids from item_templates.csv).
	Kit = table.freeze({
		{ slot = "chest", template = "arm_gambeson" },
		{ slot = "head", template = "arm_leather_cap" },
		{ slot = "primary", template = "wpn_arming_sword" },
		{ slot = "utility1", template = "use_torch" },
		{ slot = "back", template = "bag_satchel" },
		{ bag = true, template = "use_bandage", quantity = 3 },
	}),
	-- Respawn with a fresh kit after death or extraction (playtest only; the real raid has no respawns).
	RespawnForTesting = true,
	-- New players start in the Town Square and enter the dungeon through the raid gate.
	StartInTown = true,
	RespawnDelayS = 8,
	StudsPerMetre = 3.5,
	LootRange = 10, -- studs; server rejects loot requests from further away
	Layer = 1,
	-- Raid map (Core/Layout): 0 = a new seed every server; set a number to replay one map.
	LayoutSeed = 0,
	LayoutSize = 4, -- cells per side (4 to 6)
	-- Enemies the layout may place, while their brains and models are being wired in.
	LayoutEnemies = table.freeze(
		{ en_hollowed = true, en_lampwraith = true, en_bonewright = true } :: { [string]: boolean }
	),
})
