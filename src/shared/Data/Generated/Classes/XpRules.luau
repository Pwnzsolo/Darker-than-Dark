--!strict
-- GENERATED from Data/Classes/xp_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "extraction_xp", value = 100, unit = "xp", notes = "For extracting; about half of what a typical successful raid gives" }),
	table.freeze({ param = "long_raid_death_xp", value = 40, unit = "xp", notes = "For dying after a long raid so that losing still progresses; about a fifth of a successful raid" }),
	table.freeze({ param = "long_raid_min_s", value = 900, unit = "s", notes = "How long a player must survive for long_raid_death_xp; just over half of the 28-minute raid" }),
	table.freeze({ param = "share_range_m", value = 40, unit = "m", notes = "Teammates this near share the XP of a kill in full" }),
})
