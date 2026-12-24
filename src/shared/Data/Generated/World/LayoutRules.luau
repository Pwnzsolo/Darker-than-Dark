--!strict
-- GENERATED from Data/World/layout_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "cell_studs", value = 40, unit = "studs", notes = "Side of one grid cell (Greybox ROOM)" }),
	table.freeze({ param = "door_width", value = 9, unit = "studs", notes = "Ordinary doorway" }),
	table.freeze({ param = "door_width_narrow", value = 7, unit = "studs", notes = "2 m doorway where horizontal swings hit the frame" }),
	table.freeze({ param = "door_width_wide", value = 13, unit = "studs", notes = "Doorway into a 2x2 hall" }),
	table.freeze({ param = "narrow_door_chance", value = 0.12, unit = "chance", notes = "Chance that a doorway between two ordinary rooms is narrow" }),
	table.freeze({ param = "door_jitter", value = 4, unit = "studs", notes = "Largest shift of a doorway from the middle of its cell edge; keeps clear of wall lights at 10" }),
	table.freeze({ param = "extra_door_chance", value = 0.3, unit = "chance", notes = "Chance to open each wall that is not needed to reach every room; makes loops" }),
	table.freeze({ param = "halls_2x2_per_16_cells", value = 1, unit = "rooms", notes = "Large halls; the 4x4 map gets one" }),
	table.freeze({ param = "halls_2x1_per_16_cells", value = 1, unit = "rooms", notes = "Long halls" }),
	table.freeze({ param = "ropes_per_16_cells", value = 1, unit = "rooms", notes = "Rope Climb rooms; there is always at least one and always one Lift" }),
	table.freeze({ param = "spawn_hops_preferred", value = 3, unit = "rooms", notes = "Try to keep player spawns this many rooms apart" }),
	table.freeze({ param = "spawn_hops_min", value = 2, unit = "rooms", notes = "Never closer than this: spawn rooms never share a wall" }),
	table.freeze({ param = "exit_hops_from_spawn", value = 2, unit = "rooms", notes = "Keep exits this far from every spawn where the map allows it" }),
	table.freeze({ param = "dead_end_loot_mult", value = 3, unit = "mult", notes = "Rooms with one door are this much more likely to hold loot" }),
	table.freeze({ param = "max_monsters", value = 80, unit = "monsters", notes = "Most monsters on one map (SPEC_ENEMIES_ABBEY AI budget)" }),
	table.freeze({ param = "near_spawn_packs", value = 1, unit = "packs", notes = "Most monster packs in a room next to a player spawn" }),
	table.freeze({ param = "packs_per_extra_cell", value = 1, unit = "packs", notes = "Extra monster packs per cell beyond the first in halls that have monsters" }),
	table.freeze({ param = "chests_per_extra_cell", value = 0.5, unit = "chests", notes = "Extra chests per cell beyond the first in halls that have chests" }),
	table.freeze({ param = "wall_inset", value = 4, unit = "studs", notes = "Distance of chests from the walls" }),
	table.freeze({ param = "monster_offset", value = 9, unit = "studs", notes = "Distance of monster packs from the middle of their cell; clears the 14 stud Lift platform" }),
})
