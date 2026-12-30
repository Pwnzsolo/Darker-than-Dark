local Slumber = require("../../src/shared/Core/Slumber")

local R = { still_near_m = 14, still_seen_m = 40, still_after_s = 1.5 }

local function senses(calm: boolean, nearest: number, seen: boolean)
	return { calm = calm, nearest = nearest, seen = seen }
end

return function(T)
	T.test("slumber: a calm monster nobody can see sleeps after a while, not at once", function()
		local b = Slumber.new()
		T.eq(Slumber.step(b, R, 0, senses(true, 30, false), true), false)
		T.eq(Slumber.step(b, R, 1.4, senses(true, 30, false), true), false)
		T.eq(Slumber.step(b, R, 1.6, senses(true, 30, false), true), true)
	end)

	T.test("slumber: it stays awake near a player, in sight of one, and while it is busy", function()
		for _, s in { senses(true, 13, false), senses(true, 39, true), senses(false, 200, false) } do
			local b = Slumber.new()
			for now = 0, 10 do
				T.eq(Slumber.step(b, R, now, s, true), false)
			end
		end
	end)

	T.test("slumber: far away it sleeps even in plain sight", function()
		local b = Slumber.new()
		Slumber.step(b, R, 0, senses(true, 41, true), true)
		T.eq(Slumber.step(b, R, 2, senses(true, 41, true), true), true)
	end)

	T.test("slumber: it wakes at once, and has to be left alone again before it sleeps", function()
		local b = Slumber.new()
		Slumber.step(b, R, 0, senses(true, 30, false), true)
		T.eq(Slumber.step(b, R, 2, senses(true, 30, false), true), true)
		T.eq(Slumber.step(b, R, 2.2, senses(false, 30, false), true), false)
		T.eq(Slumber.step(b, R, 2.4, senses(true, 30, false), true), false)
		T.eq(Slumber.step(b, R, 4, senses(true, 30, false), true), true)
	end)

	T.test("slumber: one that is still falling is not stopped in the air", function()
		local b = Slumber.new()
		Slumber.step(b, R, 0, senses(true, 30, false), false)
		T.eq(Slumber.step(b, R, 5, senses(true, 30, false), false), false)
		T.eq(Slumber.step(b, R, 5.2, senses(true, 30, false), true), true)
	end)
end
