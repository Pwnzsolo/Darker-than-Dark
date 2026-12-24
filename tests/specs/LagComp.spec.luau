local LagComp = require("../../src/shared/Core/LagComp")

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

return function(T)
	T.test("lag comp: samples interpolate and clamp to the history", function()
		local h = LagComp.new(500)
		LagComp.record(h, 0, 0)
		LagComp.record(h, 100, 10)
		LagComp.record(h, 200, 30)
		T.eq(LagComp.sample(h, 50, lerp), 5)
		T.eq(LagComp.sample(h, 150, lerp), 20)
		T.eq(LagComp.sample(h, 999, lerp), 30, "future clamps to newest")
		T.eq(LagComp.sample(h, -50, lerp), 0, "past clamps to oldest")
	end)

	T.test("lag comp: old samples are dropped, same-time samples overwrite", function()
		local h = LagComp.new(100)
		for t = 0, 1000, 10 do
			LagComp.record(h, t, t)
		end
		T.ok(#h.times <= 12, "history stays short: " .. #h.times)
		T.eq(LagComp.sample(h, 900, lerp), 900)
		LagComp.record(h, 1000, 5)
		T.eq(LagComp.sample(h, 1000, lerp), 5)
	end)

	T.test("lag comp: rewind is the interp delay, plus the round trip once swings are predicted", function()
		T.eq(LagComp.rewindMs(0.15, 50, 200, false), 50)
		T.eq(LagComp.rewindMs(0.1, 50, 200, true), 150)
		T.eq(LagComp.rewindMs(0.3, 50, 200, true), 200, "capped")
		T.eq(LagComp.rewindMs(-1, 50, 200, true), 50, "bad ping reads as zero")
		T.eq(LagComp.holdMs(0.15, 50, 250), 200)
		T.eq(LagComp.holdMs(0.5, 50, 250), 250, "capped")
	end)
end
