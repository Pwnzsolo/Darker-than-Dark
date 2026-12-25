--!strict
-- GENERATED from Data/Raid/extractions.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ type = "lift", channel_s = 10, arrival_s = 30, capacity = 4, max_carry_kg = 0, uses = 0, cooldown_s = 180, noise_radius_m = 80, interruptible = 0, requires = "", leads_to = { "surface" }, notes = "Call takes 30 s to arrive (loud on every layer above); 10 s to board; whole team and full packs" }),
	table.freeze({ type = "rope_climb", channel_s = 12, arrival_s = 0, capacity = 1, max_carry_kg = 30, uses = 0, cooldown_s = 5, noise_radius_m = 10, interruptible = 1, requires = "", leads_to = { "surface" }, notes = "On every floor and leads straight out; quiet; one climber at a time; damage interrupts; over 30 kg carried cannot climb" }),
	table.freeze({ type = "sealed_gate", channel_s = 5, arrival_s = 0, capacity = 4, max_carry_kg = 0, uses = 1, cooldown_s = 0, noise_radius_m = 0, interruptible = 0, requires = "use_gate_key", leads_to = { "surface" }, notes = "Key is consumed; gate stays open 10 s for the team; silent" }),
	table.freeze({ type = "last_light", channel_s = 20, arrival_s = 0, capacity = 0, max_carry_kg = 0, uses = 1, cooldown_s = 0, noise_radius_m = 200, interruptible = 0, requires = "", leads_to = { "surface" }, notes = "Everyone inside the 8 m radius when the 20 s channel completes extracts; channel pauses while no player is inside" }),
})
