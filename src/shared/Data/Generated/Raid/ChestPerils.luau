--!strict
-- GENERATED from Data/Raid/chest_perils.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ id = "none", weight_small = 72, weight_large = 52, fuse_s = 0, damage = 0, over_time = 0, over_time_s = 0, reach_m = 0, layer_bonus = 0, notes = "An ordinary chest" }),
	table.freeze({ id = "darts", weight_small = 7, weight_large = 10, fuse_s = 0.6, damage = 12, over_time = 3, over_time_s = 5, reach_m = 5, layer_bonus = 1, notes = "Poison darts out of the front; damage at once and poison a second" }),
	table.freeze({ id = "fire", weight_small = 7, weight_large = 12, fuse_s = 0.7, damage = 14, over_time = 4, over_time_s = 3, reach_m = 2.8, layer_bonus = 1, notes = "A burst of flame all round; damage at once and burning a second" }),
	table.freeze({ id = "alarm", weight_small = 7, weight_large = 8, fuse_s = 0, damage = 0, over_time = 0, over_time_s = 0, reach_m = 45, layer_bonus = 1, notes = "A bell that every monster within reach_m hears" }),
	table.freeze({ id = "mimic", weight_small = 7, weight_large = 18, fuse_s = 0, damage = 0, over_time = 0, over_time_s = 0, reach_m = 0, layer_bonus = 0, notes = "It was never a chest: en_mimic bites whoever opens it (mimic_bite in attacks.csv) and drops the loot when beaten" }),
})
