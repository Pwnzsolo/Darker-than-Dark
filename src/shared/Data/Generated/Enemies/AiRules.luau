--!strict
-- GENERATED from Data/Enemies/ai_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "hearing_range_m", value = 20, unit = "m", notes = "Hollowed investigate noises within this range (SPEC_ENEMIES_ABBEY)" }),
	table.freeze({ param = "sight_close_m", value = 4, unit = "m", notes = "Monsters notice a player this close even in silence" }),
	table.freeze({ param = "lunge_range_m", value = 2, unit = "m", notes = "Attack when the target is this close" }),
	table.freeze({ param = "give_up_s", value = 8, unit = "s", notes = "Stop chasing after this long without hearing or seeing the target" }),
	table.freeze({ param = "wander_radius_m", value = 10, unit = "m", notes = "How far a Hollowed shuffles from its home point" }),
	table.freeze({ param = "wander_pause_s", value = 4, unit = "s", notes = "Pause between wander moves" }),
	table.freeze({ param = "walk_noise_m", value = 4, unit = "m", notes = "Noise radius of walking in no armour" }),
	table.freeze({ param = "walk_noise_per_armor_m", value = 1, unit = "m", notes = "Extra walking noise per point of armour noise" }),
	table.freeze({ param = "sprint_noise_mult", value = 2.5, unit = "mult", notes = "Sprinting multiplies walking noise" }),
	table.freeze({ param = "swing_noise_m", value = 10, unit = "m", notes = "Noise radius of a weapon swing" }),
	table.freeze({ param = "hit_noise_m", value = 15, unit = "m", notes = "Noise radius of a weapon hitting flesh or a shield" }),
	table.freeze({ param = "noise_memory_s", value = 1.5, unit = "s", notes = "How long a noise stays audible to monsters" }),
	table.freeze({ param = "player_hearing_mult", value = 2, unit = "mult", notes = "Players hear footsteps this many times further than Hollowed do (client footstep cut-off)" }),
	table.freeze({ param = "keep_distance_m", value = 1.1, unit = "m", notes = "Hollowed stop this close to their target instead of walking into it" }),
})
