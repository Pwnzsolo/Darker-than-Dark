--!strict
-- GENERATED from Data/Raid/raid_timeline.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ time_s = 0, event = "raid_start", layer = 0, notes = "Teams enter at layer 1 spawn points; descents open" }),
	table.freeze({ time_s = 360, event = "rope_climbs_open", layer = 0, notes = "Rope Climb anchors drop their ropes on all layers" }),
	table.freeze({ time_s = 600, event = "murk_warning", layer = 3, notes = "Bells toll; fog creeps from the Wellspring; descents into layer 3 seal" }),
	table.freeze({ time_s = 840, event = "murk_swallow", layer = 3, notes = "Layer 3 is swallowed by the Murk" }),
	table.freeze({ time_s = 1080, event = "murk_warning", layer = 2, notes = "Descents into layer 2 seal" }),
	table.freeze({ time_s = 1320, event = "murk_swallow", layer = 2, notes = "Layer 2 is swallowed by the Murk" }),
	table.freeze({ time_s = 1440, event = "last_light_warning", layer = 1, notes = "Players told the beacon will light in 2 minutes" }),
	table.freeze({ time_s = 1560, event = "last_light", layer = 1, notes = "One beacon lights at a random Last Light site on layer 1" }),
	table.freeze({ time_s = 1680, event = "raid_end", layer = 0, notes = "Anyone still inside is lost to the Murk" }),
})
