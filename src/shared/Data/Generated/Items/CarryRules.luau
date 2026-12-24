--!strict
-- GENERATED from Data/Items/carry_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "free_carry_kg", value = 12, unit = "kg", notes = "Carried weight below this has no speed cost" }),
	table.freeze({ param = "speed_loss_per_kg", value = 0.012, unit = "mult_per_kg", notes = "Speed lost per kg above free_carry_kg" }),
	table.freeze({ param = "min_speed_mult", value = 0.55, unit = "mult", notes = "Weight never slows a character below this fraction of base speed" }),
	table.freeze({ param = "pocket_w", value = 4, unit = "cells", notes = "Pocket grid width (no bag equipped)" }),
	table.freeze({ param = "pocket_h", value = 2, unit = "cells", notes = "Pocket grid height" }),
})
