--!strict
-- GENERATED from Data/Enemies/boss_moves.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ boss = "en_countess", move = "mist", name = "Mist Step", kind = "blink", cast_s = 1.0, every_s = 13, first_s = 9, health_share = 1, radius_m = 3.5, damage = 26, count = 0, ref = "", notes = "Appears where the furthest player stood" }),
	table.freeze({ boss = "en_countess", move = "blood_rain", name = "Blood Rain", kind = "rain", cast_s = 1.5, every_s = 10, first_s = 5, health_share = 1, radius_m = 2.8, damage = 24, count = 2, ref = "", notes = "Two waves of circles under everyone" }),
	table.freeze({ boss = "en_countess", move = "thralls", name = "Rise and Serve", kind = "summon", cast_s = 1.5, every_s = 30, first_s = 12, health_share = 0.75, radius_m = 0, damage = 0, count = 3, ref = "en_thrall", notes = "" }),
	table.freeze({ boss = "en_troll_king", move = "stomp", name = "Ground Stomp", kind = "slam", cast_s = 1.5, every_s = 8, first_s = 4, health_share = 1, radius_m = 4.2, damage = 34, count = 0, ref = "", notes = "All round him; step back or roll through" }),
	table.freeze({ boss = "en_troll_king", move = "boulders", name = "Falling Rocks", kind = "rain", cast_s = 1.6, every_s = 12, first_s = 7, health_share = 1, radius_m = 2.6, damage = 28, count = 2, ref = "", notes = "" }),
	table.freeze({ boss = "en_troll_king", move = "warband", name = "Call the Warband", kind = "summon", cast_s = 1.5, every_s = 30, first_s = 14, health_share = 0.75, radius_m = 0, damage = 0, count = 3, ref = "en_goblin", notes = "" }),
	table.freeze({ boss = "en_archfiend", move = "cataclysm", name = "Cataclysm", kind = "slam", cast_s = 2.4, every_s = 18, first_s = 14, health_share = 0.5, radius_m = 7, damage = 52, count = 0, ref = "", notes = "Run" }),
	table.freeze({ boss = "en_archfiend", move = "eruption", name = "Eruption", kind = "rain", cast_s = 1.4, every_s = 10, first_s = 5, health_share = 1, radius_m = 3, damage = 32, count = 3, ref = "", notes = "Three waves" }),
	table.freeze({ boss = "en_archfiend", move = "shards", name = "Crystal Burst", kind = "ring", cast_s = 1.2, every_s = 12, first_s = 9, health_share = 1, radius_m = 0, damage = 34, count = 14, ref = "crystal_shard", notes = "A ring of shards; stand between two of them" }),
	table.freeze({ boss = "en_archfiend", move = "imps", name = "Open the Rift", kind = "summon", cast_s = 1.5, every_s = 32, first_s = 18, health_share = 0.7, radius_m = 0, damage = 0, count = 2, ref = "en_imp", notes = "" }),
})
