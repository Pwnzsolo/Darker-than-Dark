--!strict
-- GENERATED from Data/Raid/raid_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "damage_start", value = 5, unit = "hp_per_s", notes = "Damage per second on entering the Murk" }),
	table.freeze({ param = "damage_ramp", value = 1, unit = "hp_per_s_per_10s", notes = "Damage increases every 10 s spent inside" }),
	table.freeze({ param = "light_radius_mult", value = 0.5, unit = "mult", notes = "All light sources shrink inside the Murk" }),
	table.freeze({ param = "monster_damage_mult", value = 1.3, unit = "mult", notes = "Monsters inside or touched by the Murk deal more damage" }),
	table.freeze({ param = "warning_lead_s", value = 240, unit = "s", notes = "Time between warning and swallow" }),
	table.freeze({ param = "downed_duration_s", value = 60, unit = "s", notes = "Duos and trios only (D-020)" }),
	table.freeze({ param = "revive_channel_s", value = 8, unit = "s", notes = "Teammate revive time" }),
})
