--!strict
-- GENERATED from Data/Combat/attacks.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ id = "sword_light", family = "sword", kind = "light", windup_ms = 280, active_ms = 150, recovery_ms = 300, chain_window_ms = 120, stamina = 10, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "sword_heavy", family = "sword", kind = "heavy", windup_ms = 600, active_ms = 200, recovery_ms = 500, chain_window_ms = 0, stamina = 25, damage_mult = 2.20, stagger_ms = 400 }),
	table.freeze({ id = "sword_2h_light", family = "sword_2h", kind = "light", windup_ms = 360, active_ms = 170, recovery_ms = 380, chain_window_ms = 120, stamina = 14, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "sword_2h_heavy", family = "sword_2h", kind = "heavy", windup_ms = 760, active_ms = 220, recovery_ms = 620, chain_window_ms = 0, stamina = 32, damage_mult = 1.70, stagger_ms = 450 }),
	table.freeze({ id = "axe_light", family = "axe", kind = "light", windup_ms = 300, active_ms = 150, recovery_ms = 320, chain_window_ms = 120, stamina = 11, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "axe_heavy", family = "axe", kind = "heavy", windup_ms = 640, active_ms = 200, recovery_ms = 520, chain_window_ms = 0, stamina = 26, damage_mult = 1.70, stagger_ms = 400 }),
	table.freeze({ id = "mace_light", family = "mace", kind = "light", windup_ms = 320, active_ms = 150, recovery_ms = 330, chain_window_ms = 120, stamina = 11, damage_mult = 1.00, stagger_ms = 100 }),
	table.freeze({ id = "mace_heavy", family = "mace", kind = "heavy", windup_ms = 660, active_ms = 200, recovery_ms = 540, chain_window_ms = 0, stamina = 27, damage_mult = 1.60, stagger_ms = 500 }),
	table.freeze({ id = "mace_2h_light", family = "mace_2h", kind = "light", windup_ms = 480, active_ms = 200, recovery_ms = 480, chain_window_ms = 100, stamina = 18, damage_mult = 1.00, stagger_ms = 200 }),
	table.freeze({ id = "mace_2h_heavy", family = "mace_2h", kind = "heavy", windup_ms = 950, active_ms = 250, recovery_ms = 750, chain_window_ms = 0, stamina = 38, damage_mult = 1.60, stagger_ms = 650 }),
	table.freeze({ id = "dagger_light", family = "dagger", kind = "light", windup_ms = 180, active_ms = 110, recovery_ms = 220, chain_window_ms = 140, stamina = 6, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "dagger_heavy", family = "dagger", kind = "heavy", windup_ms = 420, active_ms = 150, recovery_ms = 380, chain_window_ms = 0, stamina = 16, damage_mult = 1.80, stagger_ms = 250 }),
	table.freeze({ id = "shield_bash", family = "shield", kind = "special", windup_ms = 200, active_ms = 120, recovery_ms = 400, chain_window_ms = 0, stamina = 15, damage_mult = 0.40, stagger_ms = 350 }),
	table.freeze({ id = "parry", family = "any", kind = "defense", windup_ms = 0, active_ms = 150, recovery_ms = 0, chain_window_ms = 0, stamina = 0, damage_mult = 0.00, stagger_ms = 900 }),
	table.freeze({ id = "hollowed_swipe", family = "hollowed", kind = "heavy", windup_ms = 500, active_ms = 200, recovery_ms = 700, chain_window_ms = 0, stamina = 0, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "bonewright_shot", family = "bonewright", kind = "heavy", windup_ms = 900, active_ms = 100, recovery_ms = 500, chain_window_ms = 0, stamina = 0, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "bonewright_volley", family = "bonewright", kind = "heavy", windup_ms = 1100, active_ms = 300, recovery_ms = 600, chain_window_ms = 0, stamina = 0, damage_mult = 0.50, stagger_ms = 0 }),
	table.freeze({ id = "lampwraith_touch", family = "lampwraith", kind = "heavy", windup_ms = 450, active_ms = 150, recovery_ms = 600, chain_window_ms = 0, stamina = 0, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "abbess_sweep", family = "abbess", kind = "heavy", windup_ms = 700, active_ms = 250, recovery_ms = 900, chain_window_ms = 0, stamina = 0, damage_mult = 1.00, stagger_ms = 0 }),
	table.freeze({ id = "abbess_slam", family = "abbess", kind = "heavy", windup_ms = 1200, active_ms = 200, recovery_ms = 1300, chain_window_ms = 0, stamina = 0, damage_mult = 1.60, stagger_ms = 400 }),
})
