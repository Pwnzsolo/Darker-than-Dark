--!strict
-- GENERATED from Data/Classes/class_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "hit_interrupt_cast_ms", value = 500, unit = "ms", notes = "Casts at least this long are interrupted by any damaging hit; shorter ones only by a stagger" }),
	table.freeze({ param = "unlit_focus_per_s", value = 5, unit = "focus", notes = "Focus gained per second while hidden by Unlit" }),
	table.freeze({ param = "armed_shot_s", value = 10, unit = "s", notes = "How long a prepared arrow (Pinning Shot) waits for the next shot" }),
	table.freeze({ param = "max_traps", value = 1, unit = "traps", notes = "Traps one player can have placed at a time (Trap Expert adds one)" }),
	table.freeze({ param = "max_paths", value = 2, unit = "paths", notes = "Most paths one loadout may mix (Mage: pick 2 of 3 per raid). Path 'any' doesn't count" }),
	table.freeze({ param = "ult_charge_per_s", value = 0.15, unit = "pct", notes = "Ultimate charge gained each second alive; time alone fills it in about 11 minutes" }),
	table.freeze({ param = "ult_charge_per_damage_dealt", value = 0.15, unit = "pct", notes = "Ultimate charge per point of damage dealt to an enemy; a Hollowed gives about 9%" }),
	table.freeze({ param = "ult_charge_per_damage_taken", value = 0.2, unit = "pct", notes = "Ultimate charge per point of health lost to an enemy" }),
})
