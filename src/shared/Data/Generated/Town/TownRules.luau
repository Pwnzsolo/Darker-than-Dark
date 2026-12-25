--!strict
-- GENERATED from Data/Town/town_rules.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ param = "restock_s", value = 1800, unit = "s", notes = "Merchants change their stock this often" }),
	table.freeze({ param = "repair_share", value = 0.25, unit = "mult", notes = "Repairing a fully worn item costs this share of its value" }),
	table.freeze({ param = "refit_share", value = 1, unit = "mult", notes = "Turning Worn gear into Common costs this share of the difference in value" }),
	table.freeze({ param = "add_affix_share", value = 0.6, unit = "mult", notes = "Adding a missing affix costs this share of the item's value" }),
	table.freeze({ param = "improve_share", value = 0.3, unit = "mult", notes = "One step of improving an affix costs this share of the item's value" }),
	table.freeze({ param = "improve_steps", value = 4, unit = "steps", notes = "Steps from the lowest to the highest roll of an affix" }),
	table.freeze({ param = "party_max", value = 4, unit = "players", notes = "Most players in a party" }),
	table.freeze({ param = "invite_s", value = 60, unit = "s", notes = "A party invite lasts this long" }),
	table.freeze({ param = "ready_check_s", value = 30, unit = "s", notes = "Everyone must answer a ready check within this time" }),
	table.freeze({ param = "raid_parties", value = 4, unit = "parties", notes = "Most parties in one raid: one for each corner of the map" }),
	table.freeze({ param = "queue_wait_s", value = 25, unit = "s", notes = "A raid starts with the parties it has once the first one has waited this long" }),
	table.freeze({ param = "wear_per_hit", value = 1, unit = "points", notes = "Durability a weapon loses with every blow that lands, and armour or a shield with every blow it takes" }),
	table.freeze({ param = "talent_change_gold", value = 3, unit = "gold", notes = "Taking back one talent point costs this much for every level of the class; spending a new point is free" }),
})
