--!strict
-- GENERATED from Data/Raid/shrines.csv by tools/datacheck. Do not edit by hand.

return table.freeze({
	table.freeze({ id = "sh_mending", name = "Shrine of Mending", kind = "heal", per_floor = 2, channel_s = 1.5, uses = 4, value = 60, seconds = 6, burn_s = 0, noise_m = 0, color_hex = "6EE6A0", action = "Drink", notes = "Heals 60% of full health over 6 s and ends burning and poison" }),
	table.freeze({ id = "sh_swift", name = "Shrine of the Wind", kind = "swift", per_floor = 1, channel_s = 1.5, uses = 4, value = 15, seconds = 90, burn_s = 0, noise_m = 0, color_hex = "8CDCFF", action = "Pray", notes = "15% faster for 90 s" }),
	table.freeze({ id = "sh_ward", name = "Shrine of the Ward", kind = "ward", per_floor = 1, channel_s = 1.5, uses = 4, value = 35, seconds = 120, burn_s = 0, noise_m = 0, color_hex = "FFD66E", action = "Pray", notes = "A shield that soaks the next 35 damage; gone after 120 s" }),
	table.freeze({ id = "sh_embers", name = "Shrine of Embers", kind = "embers", per_floor = 1, channel_s = 1.5, uses = 4, value = 5, seconds = 60, burn_s = 3, noise_m = 0, color_hex = "FF8C46", action = "Pray", notes = "For 60 s every hit you land sets enemies alight: 5 damage a second for 3 s" }),
	table.freeze({ id = "sh_return", name = "Shrine of Return", kind = "return", per_floor = 2, channel_s = 8, uses = 1, value = 50, seconds = 0, burn_s = 0, noise_m = 30, color_hex = "C8A0FF", action = "Bring back a teammate", notes = "Brings a fallen teammate back with 50% health; loud" }),
})
