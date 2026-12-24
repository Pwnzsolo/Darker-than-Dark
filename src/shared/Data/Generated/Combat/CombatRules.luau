--!strict
-- GENERATED from Data/Combat/combat_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "armor_k", value = 100, unit = "armor", notes = "Physical reduction = armor / (armor + armor_k); full plate (83) ~45%" }),
	table.freeze({ param = "armor_cap", value = 0.75, unit = "mult", notes = "Maximum reduction from armour" }),
	table.freeze({ param = "zone_head", value = 1.5, unit = "mult", notes = "Head hits (overhead and thrust only)" }),
	table.freeze({ param = "zone_torso", value = 1.0, unit = "mult", notes = "Torso hits" }),
	table.freeze({ param = "zone_limb", value = 0.7, unit = "mult", notes = "Arm and leg hits" }),
	table.freeze({ param = "friendly_fire", value = 0.5, unit = "mult", notes = "Damage multiplier against teammates" }),
	table.freeze({ param = "block_cone_deg", value = 120, unit = "deg", notes = "Frontal arc a block covers" }),
	table.freeze({ param = "block_stamina_per_damage", value = 1.0, unit = "stamina", notes = "Stamina drained per point of damage absorbed by a block" }),
	table.freeze({ param = "block_chip", value = 0.0, unit = "mult", notes = "Fraction of damage that gets through a block" }),
	table.freeze({ param = "parry_window_ms", value = 150, unit = "ms", notes = "Block pressed this soon before impact counts as a parry" }),
	table.freeze({ param = "feint_stamina", value = 15, unit = "stamina", notes = "Cancel a wind-up into block" }),
	table.freeze({ param = "stamina_regen_delay_ms", value = 800, unit = "ms", notes = "No regen until this long after the last spend" }),
	table.freeze({ param = "heavy_hold_ms", value = 250, unit = "ms", notes = "Hold attack this long for a heavy" }),
	table.freeze({ param = "plate_stamina_mult", value = 1.2, unit = "mult", notes = "Stamina cost multiplier when wearing plate chest armour" }),
	table.freeze({ param = "wall_bounce_recovery_ms", value = 300, unit = "ms", notes = "Extra recovery when a swing hits world geometry" }),
	table.freeze({ param = "rewind_cap_ms", value = 200, unit = "ms", notes = "Maximum lag-compensation rewind" }),
	table.freeze({ param = "interp_delay_ms", value = 50, unit = "ms", notes = "Assumed client interpolation delay added to the rewind" }),
	table.freeze({ param = "parry_latency_credit_ms", value = 100, unit = "ms", notes = "Most a block press is credited earlier for the parry window (one-way latency)" }),
	table.freeze({ param = "sprint_speed_mult", value = 1.5, unit = "mult", notes = "Sprint speed relative to walk" }),
	table.freeze({ param = "sprint_stamina_per_s", value = 10, unit = "stamina", notes = "Stamina drained per second of sprinting" }),
})
