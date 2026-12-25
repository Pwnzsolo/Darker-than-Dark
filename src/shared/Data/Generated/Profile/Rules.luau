--!strict
-- GENERATED from Data/Profile/rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "stash_w", value = 16, unit = "cells", notes = "Stash grid width" }),
	table.freeze({ param = "stash_h", value = 10, unit = "cells", notes = "Stash grid height" }),
	table.freeze({ param = "max_level", value = 15, unit = "level", notes = "Class level cap (SPEC_CLASSES section 6)" }),
	table.freeze({ param = "max_gold", value = 1000000000, unit = "gold", notes = "Sanity limit; more than this means a bug or an exploit" }),
	table.freeze({ param = "max_settings", value = 64, unit = "entries", notes = "Most saved settings" }),
	table.freeze({ param = "autosave_s", value = 60, unit = "s", notes = "How often each player's progress is saved, and how often a server shows it is still alive" }),
	table.freeze({ param = "lock_stale_s", value = 150, unit = "s", notes = "A save held by a server that has been silent this long may be opened by another one" }),
	table.freeze({ param = "leave_wait_s", value = 5, unit = "s", notes = "After someone leaves mid-raid: how long to wait for news that the whole server is closing" }),
})
