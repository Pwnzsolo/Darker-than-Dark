--!strict
-- GENERATED from Data/Classes/class_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "hit_interrupt_cast_ms", value = 500, unit = "ms", notes = "Casts at least this long are interrupted by any damaging hit; shorter ones only by a stagger. Burning never interrupts" }),
	table.freeze({ param = "unlit_focus_per_s", value = 5, unit = "focus", notes = "Focus gained per second while hidden by Unlit" }),
	table.freeze({ param = "max_traps", value = 1, unit = "traps", notes = "Traps one player can have placed at a time (Trap Expert adds one)" }),
	table.freeze({ param = "max_paths", value = 2, unit = "paths", notes = "Most paths one loadout may mix (Mage: pick 2 of 3 per raid). Path 'any' doesn't count" }),
	table.freeze({ param = "ult_charge_per_s", value = 0.15, unit = "pct", notes = "Ultimate charge gained each second alive; time alone fills it in about 11 minutes" }),
	table.freeze({ param = "ult_charge_per_damage_dealt", value = 0.15, unit = "pct", notes = "Ultimate charge per point of damage dealt to an enemy; a Hollowed gives about 9%" }),
	table.freeze({ param = "ult_charge_per_damage_taken", value = 0.2, unit = "pct", notes = "Ultimate charge per point of health lost to an enemy" }),
	table.freeze({ param = "war_cleave_arc_deg", value = 170, unit = "deg", notes = "How wide Cleave sweeps; abilities without a line like this hit all round" }),
	table.freeze({ param = "war_crush_arc_deg", value = 60, unit = "deg", notes = "How wide Skull Crusher lands" }),
	table.freeze({ param = "strike_recovery_ms", value = 350, unit = "ms", notes = "After an ability that is a blow: no attack or guard for this long, so a miss can be punished" }),
	table.freeze({ param = "throw_guard_mult", value = 0.4, unit = "mult", notes = "How far a guard lets an ability throw its user" }),
	table.freeze({ param = "weight_elite", value = 0.5, unit = "mult", notes = "Elites are thrown this much as far and held this much as long; they stagger instead of falling. Bosses don't budge" }),
	table.freeze({ param = "slam_damage", value = 8, unit = "health", notes = "For being thrown into a wall or a closed door" }),
	table.freeze({ param = "slam_stagger_s", value = 0.8, unit = "s", notes = "Stagger from it" }),
	table.freeze({ param = "bowl_stagger_s", value = 0.5, unit = "s", notes = "Stagger for whoever a thrown enemy is knocked into" }),
	table.freeze({ param = "control_immunity_s", value = 2.5, unit = "s", notes = "After an ability staggers or fells a player none can again for this long (monsters don't get this)" }),
	table.freeze({ param = "contact_every_ms", value = 900, unit = "ms", notes = "Hold the Line shoves the same enemy at most this often" }),
	table.freeze({ param = "rog_ambush_arc_deg", value = 80, unit = "deg", notes = "How wide Ambush reaches" }),
	table.freeze({ param = "rng_break_away_arc_deg", value = 150, unit = "deg", notes = "How wide the kick of Break Away reaches" }),
	table.freeze({ param = "cle_rebuke_arc_deg", value = 90, unit = "deg", notes = "How wide Rebuke sweeps" }),
	table.freeze({ param = "judgement_delay_s", value = 0.8, unit = "s", notes = "From the mark on the floor to the hammer" }),
	table.freeze({ param = "wall_burn_every_s", value = 1, unit = "s", notes = "Flame Wall burns the same enemy at most this often" }),
	table.freeze({ param = "lamp_light_m", value = 5, unit = "m", notes = "A lit lamp or flame within this and in view is too bright to hide in" }),
	table.freeze({ param = "kindle_burst_reach_m", value = 3, unit = "m", notes = "How near Kindle has to be aimed to a light to burst it" }),
})
