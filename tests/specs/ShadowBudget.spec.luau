local ShadowBudget = require("../../src/shared/Core/ShadowBudget")

-- Runs whole averaging windows (2 s each) at a steady frame rate.
local function run(s, fps: number, windows: number): number
	for _ = 1, windows do
		repeat
			ShadowBudget.step(s, 1 / fps)
		until s.frames == 0
	end
	return s.level
end

return function(T)
	T.test("shadows: a fast device keeps the richest level", function()
		T.eq(run(ShadowBudget.new(), 60, 60), 1)
	end)

	T.test("shadows: a slow device steps down one level at a time to the last", function()
		local s = ShadowBudget.new()
		T.eq(run(s, 35, 1), 2)
		T.eq(run(s, 35, 1), 3)
		T.eq(run(s, 35, 30), #ShadowBudget.LEVELS)
	end)

	T.test("shadows: a frame rate between the two limits changes nothing", function()
		local s = ShadowBudget.new()
		run(s, 35, 1)
		T.eq(run(s, 53, 60), 2)
	end)

	T.test("shadows: one long hitch is ignored", function()
		local s = ShadowBudget.new()
		run(s, 60, 1)
		ShadowBudget.step(s, 3)
		T.eq(run(s, 60, 2), 1)
	end)

	T.test("shadows: recovers after good frames, and waits longer when that fails", function()
		local s = ShadowBudget.new()
		run(s, 35, 1)
		T.eq(run(s, 60, 6), 1, "recovered")
		T.eq(run(s, 35, 1), 2, "failed again")
		T.eq(run(s, 60, 8), 2, "still waiting")
		T.eq(run(s, 60, 4), 1, "second try")
	end)

	T.test("shadows: no level costs more than the one before", function()
		for i = 2, #ShadowBudget.LEVELS do
			local a, b = ShadowBudget.LEVELS[i - 1], ShadowBudget.LEVELS[i]
			T.ok(b.lights <= a.lights and b.monsters <= a.monsters)
		end
	end)
end
