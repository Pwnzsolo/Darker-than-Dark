--!strict
-- GENERATED from Data/World/layout_kinds.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ kind = "spawn", weight = 0, max_cells = 1, packs_min = 0, packs_max = 0, chests_min = 0, chests_max = 1, large_chest_chance = 0, themes = { "ember" }, notes = "Quiet start on the outer ring" }),
	table.freeze({ kind = "lift", weight = 0, max_cells = 4, packs_min = 1, packs_max = 1, chests_min = 0, chests_max = 1, large_chest_chance = 0.1, themes = { "hearth" }, notes = "Loud exit; one per map" }),
	table.freeze({ kind = "rope", weight = 0, max_cells = 2, packs_min = 0, packs_max = 1, chests_min = 0, chests_max = 1, large_chest_chance = 0, themes = { "ember", "moonlight" }, notes = "Quiet exit under a shaft" }),
	table.freeze({ kind = "stairs", weight = 0, max_cells = 4, packs_min = 0, packs_max = 1, chests_min = 0, chests_max = 1, large_chest_chance = 0.1, themes = { "hearth" }, notes = "Stairwell down to the next floor; floors 1 and 2" }),
	table.freeze({ kind = "combat", weight = 45, max_cells = 4, packs_min = 1, packs_max = 2, chests_min = 1, chests_max = 1, large_chest_chance = 0.15, themes = { "ember", "ember", "ghostfire", "witchlight" }, notes = "Main fights" }),
	table.freeze({ kind = "loot", weight = 30, max_cells = 4, packs_min = 0, packs_max = 1, chests_min = 2, chests_max = 3, large_chest_chance = 0.35, themes = { "ember", "ember", "arcane" }, notes = "Rewards; dead ends favour these" }),
	table.freeze({ kind = "shrine", weight = 10, max_cells = 4, packs_min = 1, packs_max = 1, chests_min = 1, chests_max = 1, large_chest_chance = 1, themes = { "bloodfire" }, notes = "Guarded large chest" }),
	table.freeze({ kind = "corridor", weight = 15, max_cells = 2, packs_min = 0, packs_max = 1, chests_min = 0, chests_max = 0, large_chest_chance = 0, themes = { "ember", "ghostfire" }, notes = "Breathing space between fights; needs two doors" }),
	table.freeze({ kind = "boss", weight = 0, max_cells = 4, packs_min = 0, packs_max = 0, chests_min = 0, chests_max = 0, large_chest_chance = 0, themes = { "bloodfire" }, notes = "The boss's hall; one per floor; Greybox puts the boss and its hoard there" }),
})
