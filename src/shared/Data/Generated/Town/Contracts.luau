--!strict
-- GENERATED from Data/Town/contracts.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ id = "wick_oil", guild = "wickwardens", name = "A Little Oil", description = "Bring back 3 flasks of lamp oil found below.", kind = "bring", target = "use_lamp_oil", count = 3, needs_layer = 1, min_rank = 0, weight = 30, gold = 70, rep = 12 }),
	table.freeze({ id = "wick_torches", guild = "wickwardens", name = "Spare Torches", description = "Bring back 4 torches found below.", kind = "bring", target = "use_torch", count = 4, needs_layer = 1, min_rank = 0, weight = 20, gold = 60, rep = 10 }),
	table.freeze({ id = "wick_lampwraith", guild = "wickwardens", name = "Snuff the Snuffer", description = "Kill a Lampwraith and get out.", kind = "kill", target = "en_lampwraith", count = 1, needs_layer = 1, min_rank = 0, weight = 30, gold = 90, rep = 14 }),
	table.freeze({ id = "wick_lampwraiths", guild = "wickwardens", name = "Moth Hunt", description = "Kill 3 Lampwraiths in one raid.", kind = "kill", target = "en_lampwraith", count = 3, needs_layer = 1, min_rank = 1, weight = 20, gold = 180, rep = 24 }),
	table.freeze({ id = "wick_gloam", guild = "wickwardens", name = "What Hides from Light", description = "Kill a Gloamstalker.", kind = "kill", target = "en_gloamstalker", count = 1, needs_layer = 2, min_rank = 1, weight = 20, gold = 220, rep = 30 }),
	table.freeze({ id = "wick_last_light", guild = "wickwardens", name = "Wait for the Beacon", description = "Leave by the Last Light.", kind = "extract", target = "last_light", count = 1, needs_layer = 1, min_rank = 2, weight = 10, gold = 250, rep = 35 }),
	table.freeze({ id = "sext_hollowed", guild = "sextons", name = "Lie Down", description = "Kill 5 Hollowed in one raid.", kind = "kill", target = "en_hollowed", count = 5, needs_layer = 1, min_rank = 0, weight = 30, gold = 80, rep = 12 }),
	table.freeze({ id = "sext_many", guild = "sextons", name = "Potter's Field", description = "Kill 10 Hollowed in one raid.", kind = "kill", target = "en_hollowed", count = 10, needs_layer = 1, min_rank = 1, weight = 20, gold = 170, rep = 22 }),
	table.freeze({ id = "sext_archer", guild = "sextons", name = "Break the Bow", description = "Kill 2 Bonewright Archers.", kind = "kill", target = "en_bonewright", count = 2, needs_layer = 1, min_rank = 0, weight = 25, gold = 100, rep = 14 }),
	table.freeze({ id = "sext_bone", guild = "sextons", name = "A Saint's Due", description = "Bring back a Saint's Finger Bone.", kind = "bring", target = "val_saints_bone", count = 1, needs_layer = 1, min_rank = 0, weight = 20, gold = 110, rep = 14 }),
	table.freeze({ id = "sext_choir", guild = "sextons", name = "Silence the Choir", description = "Kill a Choir Sister.", kind = "kill", target = "en_choir_sister", count = 1, needs_layer = 2, min_rank = 1, weight = 20, gold = 200, rep = 28 }),
	table.freeze({ id = "sext_abbess", guild = "sextons", name = "The Last Confession", description = "Kill the Abbess Below.", kind = "kill", target = "en_abbess", count = 1, needs_layer = 3, min_rank = 2, weight = 10, gold = 400, rep = 60 }),
	table.freeze({ id = "rope_chests", guild = "ropewrights", name = "Lids and Hinges", description = "Open 4 chests in one raid.", kind = "open", target = "chest", count = 4, needs_layer = 1, min_rank = 0, weight = 30, gold = 70, rep = 12 }),
	table.freeze({ id = "rope_large", guild = "ropewrights", name = "The Heavy Ones", description = "Open 2 large chests in one raid.", kind = "open", target = "chest_large", count = 2, needs_layer = 1, min_rank = 0, weight = 25, gold = 110, rep = 15 }),
	table.freeze({ id = "rope_climb", guild = "ropewrights", name = "Trust the Rope", description = "Leave by a Rope Climb.", kind = "extract", target = "rope_climb", count = 1, needs_layer = 1, min_rank = 0, weight = 25, gold = 80, rep = 12 }),
	table.freeze({ id = "rope_valuables", guild = "ropewrights", name = "Worth the Haul", description = "Bring back 3 valuables.", kind = "bring", target = "valuable", count = 3, needs_layer = 1, min_rank = 1, weight = 20, gold = 180, rep = 24 }),
	table.freeze({ id = "rope_gate", guild = "ropewrights", name = "Sealed for a Reason", description = "Open a Sealed Gate.", kind = "open", target = "sealed_gate", count = 1, needs_layer = 2, min_rank = 1, weight = 20, gold = 250, rep = 32 }),
	table.freeze({ id = "rope_crystal", guild = "ropewrights", name = "Cold Light", description = "Bring back a Murk Crystal.", kind = "bring", target = "val_murk_crystal", count = 1, needs_layer = 1, min_rank = 2, weight = 10, gold = 260, rep = 35 }),
})
