--!strict
-- GENERATED from Data/Town/trophies.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ id = "cos_trophy_cellar", name = "First Steps", hint = "Climb out of The Old Cellars", deed = "extract", ref = "cellar", count = 1, look = "prop:d_barrel", finish = "own", notes = "Every deed counts only for those who get out alive" }),
	table.freeze({ id = "cos_trophy_mansion", name = "Out Alive", hint = "Escape The Cursed Mansion", deed = "extract", ref = "mansion", count = 1, look = "prop:t_lamp", finish = "gold", notes = "" }),
	table.freeze({ id = "cos_trophy_goblins", name = "Goblin Colours", hint = "Escape from The Goblin Dungeon", deed = "floor", ref = 2, count = 1, look = "prop:d_banner", finish = "own", notes = "" }),
	table.freeze({ id = "cos_trophy_depths", name = "Heart of the Depths", hint = "Escape from The Crystal Depths", deed = "floor", ref = 3, count = 1, look = "prop:c_blue", finish = "own", notes = "" }),
	table.freeze({ id = "cos_trophy_werewolf", name = "Bad Dog", hint = "Beat a Werewolf and get out", deed = "kill", ref = "en_werewolf", count = 1, look = "bust:en_werewolf", finish = "gold", notes = "" }),
	table.freeze({ id = "cos_trophy_vampire", name = "Past Bedtime", hint = "Beat a Vampire and get out", deed = "kill", ref = "en_vampire", count = 1, look = "bust:en_vampire", finish = "gold", notes = "" }),
	table.freeze({ id = "cos_trophy_troll", name = "Troll Toll", hint = "Beat a Troll and get out", deed = "kill", ref = "en_troll", count = 1, look = "bust:en_troll", finish = "gold", notes = "" }),
	table.freeze({ id = "cos_trophy_golem", name = "Rock Bottom", hint = "Beat a Stone Golem and get out", deed = "kill", ref = "en_stone_golem", count = 1, look = "bust:en_stone_golem", finish = "gold", notes = "" }),
	table.freeze({ id = "cos_trophy_demon", name = "Hot Head", hint = "Beat a Demon Brute and get out", deed = "kill", ref = "en_demon_brute", count = 1, look = "bust:en_demon_brute", finish = "gold", notes = "" }),
	table.freeze({ id = "cos_trophy_rich", name = "Deep Pockets", hint = "Carry out 500 gold worth of things", deed = "loot", ref = "", count = 500, look = "prop:d_crates", finish = "gold", notes = "Lent gear does not count" }),
	table.freeze({ id = "cos_trophy_narrow", name = "By a Whisker", hint = "Get out with a tenth of your health", deed = "narrow", ref = "", count = 10, look = "prop:c_skull", finish = "gold", notes = "count is the most health left in percent" }),
	table.freeze({ id = "cos_trophy_halloween", name = "Trick or Treat", hint = "Escape The Haunted Mansion at Halloween", deed = "season", ref = "halloween", count = 1, look = "prop:h_pumpkin", finish = "own", notes = "" }),
})
