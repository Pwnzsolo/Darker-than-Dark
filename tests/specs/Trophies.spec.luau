local Season = require("../../src/shared/Core/Season")
local Trophies = require("../../src/shared/Core/Trophies")
local rows: any = require("../../src/shared/Data/Generated/Town/Trophies")
local seasons: any = require("../../src/shared/Data/Generated/World/Seasons")

local function raid(change: { [string]: any }): any
	local out =
		{ dungeon = "mansion", floor = 1, kills = {}, value = 0, healthPct = 100, season = nil :: string? }
	for k, v in change do
		(out :: any)[k] = v
	end
	return out
end

local function ids(list: { any }): string
	local out = {}
	for _, r in list do
		table.insert(out, (string.gsub(r.id, "cos_trophy_", "")))
	end
	return table.concat(out, " ")
end

return function(T)
	T.test("trophies: each deed earns its own, once", function()
		local owned = { cos_trophy_mansion = true }
		local function earns(change: any): string
			return ids(Trophies.earned(rows, owned, raid(change)))
		end
		T.eq(ids(Trophies.earned(rows, {}, raid({}))), "mansion")
		T.eq(earns({}), "", "not twice")
		T.eq(earns({ dungeon = "cellar", floor = 4 }), "cellar")
		T.eq(earns({ floor = 2, kills = { en_troll = 1, en_goblin = 9 } }), "goblins troll")
		T.eq(earns({ value = 499 }), "")
		T.eq(earns({ value = 500 }), "rich")
		T.eq(earns({ healthPct = 10 }), "narrow")
		T.eq(earns({ season = "halloween" }), "halloween")
	end)

	T.test("trophies: one number tells who has what", function()
		for i, row in rows do
			local mask = Trophies.mask(rows, { [row.id] = true, cos_hat = true })
			for j in rows do
				T.eq(Trophies.has(mask, j), i == j)
			end
		end
		T.eq(Trophies.mask(rows, {}), 0)
	end)

	T.test("season: by the calendar, both ends included, or as told", function()
		T.eq(Season.on(seasons, 10, 14), nil)
		T.eq(Season.on(seasons, 10, 15), "halloween")
		T.eq(Season.on(seasons, 10, 31), "halloween")
		T.eq(Season.on(seasons, 11, 3), "halloween")
		T.eq(Season.on(seasons, 11, 4), nil)
		local winter = { { id = "winter", from_month = 12, from_day = 20, to_month = 1, to_day = 5 } }
		T.eq(Season.on(winter, 12, 31), "winter")
		T.eq(Season.on(winter, 1, 5), "winter")
		T.eq(Season.on(winter, 6, 1), nil)
		T.eq(Season.pick(seasons, "", 10, 31), "halloween")
		T.eq(Season.pick(seasons, "none", 10, 31), nil)
		T.eq(Season.pick(seasons, "halloween", 6, 1), "halloween")
	end)
end
