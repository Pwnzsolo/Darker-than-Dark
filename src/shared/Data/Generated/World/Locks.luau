--!strict
-- GENERATED from Data/World/locks.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ id = "lock_chest", name = "Locked chest", applies_to = "chest", key = "use_chest_key", single_use = 1, notes = "The key breaks in the lock" }),
	table.freeze({ id = "lock_door", name = "Locked door", applies_to = "door", key = "use_door_key", single_use = 0, notes = "One key opens every such door in the raid" }),
	table.freeze({ id = "lock_descent", name = "Way to a lower level", applies_to = "descent", key = "use_descent_key", single_use = 1, notes = "" }),
	table.freeze({ id = "lock_sealed_gate", name = "Sealed Gate", applies_to = "gate", key = "use_gate_key", single_use = 1, notes = "Personal extraction (extractions.csv)" }),
})
