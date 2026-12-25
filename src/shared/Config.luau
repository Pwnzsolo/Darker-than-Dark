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
		{ bag = true, template = "use_bandage", quantity = 3 },
	}),
	-- Respawn with a fresh kit after death or extraction (playtest only; the real raid has no respawns).
	RespawnForTesting = true,
	-- New players start in the Town Square and enter the dungeon through the raid gate.
	StartInTown = true,
	RespawnDelayS = 8,
	StudsPerMetre = 3.5,
	LootRange = 10, -- studs; server rejects loot requests from further away
	Layer = 1, -- which floor the raid map is (shared/Floors)
	-- Raid map (Core/Layout): 0 = a new seed every server; set a number to replay one map.
	LayoutSeed = 0,
	LayoutSize = 8, -- cells per side; a cell is 40 studs, so 8 is 320 by 320 studs (minimum 4)
	DoorLockS = 3, -- seconds to lock or unlock a door
	DoorReach = 10, -- studs from a doorway to use its door
	LightReach = 18, -- studs to a lamp or fire that a player can put out or light
	LightRelightS = 1, -- lighting one takes this long; putting it out is quick
})
