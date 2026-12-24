--!strict
-- GENERATED from Data/Items/consumables.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ item = "use_bandage", when = "belt", kind = "heal", stat = "health", value = 20, duration_s = 0, use_ms = 2500, notes = "Slow and cheap" }),
	table.freeze({ item = "use_healing_draught", when = "belt", kind = "heal", stat = "health", value = 50, duration_s = 0, use_ms = 1200, notes = "" }),
	table.freeze({ item = "use_stamina_draught", when = "belt", kind = "buff", stat = "stamina_regen_pct", value = 50, duration_s = 15, use_ms = 1000, notes = "Does nothing for classes without stamina" }),
	table.freeze({ item = "use_antidote", when = "belt", kind = "cure", stat = "poison_per_s", value = 1, duration_s = 0, use_ms = 1000, notes = "Ends every poison" }),
})
