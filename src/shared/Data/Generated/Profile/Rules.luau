--!strict
-- GENERATED from Data/Profile/rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "stash_w", value = 10, unit = "cells", notes = "Stash grid width" }),
	table.freeze({ param = "stash_h", value = 16, unit = "cells", notes = "Stash grid height" }),
	table.freeze({ param = "max_level", value = 15, unit = "level", notes = "Class level cap (SPEC_CLASSES section 6)" }),
	table.freeze({ param = "max_gold", value = 1000000000, unit = "gold", notes = "Sanity limit; more than this means a bug or an exploit" }),
	table.freeze({ param = "max_settings", value = 64, unit = "entries", notes = "Most saved settings" }),
})
