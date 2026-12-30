local Hollowed = require("../../src/shared/Core/Hollowed")
local r = Hollowed.rules(require("../../src/shared/Data/Generated/Enemies/AiRules"))

local function v(x: number, z: number)
	return { x = x, y = 0, z = z }
end

return function(T)
	T.test("wanders near home when nothing is heard", function()
		local b = Hollowed.new(v(0, 0), 7)
		for t = 0, 60 do
			local i = Hollowed.step(b, r, t, v(0, 0), {}, {})
			T.eq(i.state, "wander")
			T.ok(i.moveTo and Hollowed.dist(i.moveTo, v(0, 0)) <= r.wander_radius_m + 1e-9)
		end
	end)

	T.test("investigates a noise within hearing range, ignores one out of range", function()
		local b = Hollowed.new(v(0, 0))
		Hollowed.step(b, r, 0, v(0, 0), { { pos = v(25, 0), radius = 30, at = 0 } }, {})
		T.eq(b.state, "wander", "25 m is beyond hearing range")
		local i = Hollowed.step(b, r, 1, v(0, 0), { { pos = v(15, 0), radius = 18, at = 1 } }, {})
		T.eq(b.state, "investigate")
		T.eq((i.moveTo :: any).x, 15)
		Hollowed.step(b, r, 2, v(0, 0), { { pos = v(10, 0), radius = 4, at = 2 } }, {})
		T.eq((b.goal :: any).x, 15, "a quiet step 10 m away is not heard")
	end)

	T.test("sneaking past: walking in cloth is quiet, sprinting in plate is loud", function()
		local quiet = Hollowed.footstepRadius(r, 0, false)
		local loud = Hollowed.footstepRadius(r, 9, true)
		T.ok(quiet <= 5, "cloth walk " .. quiet .. " m")
		T.ok(loud >= 20, "plate sprint " .. loud .. " m")
	end)

	T.test("chases and attacks a player who comes close, gives up after losing them", function()
		local b = Hollowed.new(v(0, 0))
		local i = Hollowed.step(b, r, 0, v(0, 0), {}, { { id = "p1", pos = v(3, 0) } })
		T.eq(i.state, "chase")
		T.eq(i.attack, nil)
		i = Hollowed.step(b, r, 1, v(2, 0), {}, { { id = "p1", pos = v(3, 0) } })
		T.eq(i.attack, "p1", "in lunge range")
		-- player slips away silently
		Hollowed.step(b, r, 2, v(2, 0), {}, { { id = "p1", pos = v(30, 0) } })
		T.eq(b.state, "chase")
		Hollowed.step(b, r, 2 + r.give_up_s + 0.1, v(2, 0), {}, {})
		T.eq(b.state, "wander")
	end)

	T.test("keeps chasing while it still hears the target's footsteps", function()
		local b = Hollowed.new(v(0, 0))
		Hollowed.step(b, r, 0, v(0, 0), {}, { { id = "p1", pos = v(3, 0) } })
		for t = 1, 20 do
			Hollowed.step(b, r, t, v(0, 0), { { pos = v(10, 0), radius = 12, at = t, source = "p1" } }, {})
		end
		T.eq(b.state, "chase")
		T.eq(b.target, "p1")
	end)

	T.test("stops short of its target instead of walking into it", function()
		local b = Hollowed.new(v(0, 0))
		Hollowed.step(b, r, 0, v(0, 0), {}, { { id = "p1", pos = v(1.0, 0) } })
		local near = Hollowed.step(b, r, 1, v(0, 0), {}, { { id = "p1", pos = v(1.0, 0) } })
		T.eq(near.attack, "p1")
		T.eq(near.moveTo, nil)
		T.ok(near.stop, "stops when closer than keep_distance_m")
		local b2 = Hollowed.new(v(0, 0))
		Hollowed.step(b2, r, 0, v(0, 0), {}, { { id = "p1", pos = v(0.5, 0) } })
		local close = Hollowed.step(b2, r, 1, v(0, 0), {}, { { id = "p1", pos = v(0.5, 0) } })
		T.ok(close.stop)
		-- further away it walks to a point keep_distance_m short of the target
		local b3 = Hollowed.new(v(0, 0))
		Hollowed.step(b3, r, 0, v(0, 0), {}, { { id = "p1", pos = v(3, 0) } })
		local far = Hollowed.step(b3, r, 1, v(0, 0), {}, { { id = "p1", pos = v(3, 0) } })
		T.ok(math.abs((far.moveTo :: any).x - (3 - r.keep_distance_m)) < 1e-9, "stops short")
	end)

	local function after(target: any)
		local b = Hollowed.new(v(0, 0))
		Hollowed.step(b, r, 0, v(0, 0), {}, { { id = target, pos = v(1, 0) } })
		T.eq(b.target, target)
		return b
	end

	T.test("servant dies: turns on its master in sight at once and follows them", function()
		local b = after("servant")
		Hollowed.lost(b, r, 1, v(0, 0), { { id = "far", pos = v(15, 0) }, { id = "master", pos = v(0, 12) } })
		local i = Hollowed.step(b, r, 1, v(0, 0), {}, { { id = "master", pos = v(0, 12) } })
		T.eq(i.attack, nil, "no blow at the empty spot")
		T.eq(b.target, "master", "the nearer of the two")
		T.ok((i.moveTo :: any).z > 10)
		i = Hollowed.step(b, r, 2, v(0, 3), {}, { { id = "master", pos = v(10, 12) } })
		T.eq((b.goal :: any).x, 10, "sees them step aside without a sound")
		b.watching = nil -- a wall between them
		Hollowed.step(b, r, 3, v(0, 5), {}, { { id = "master", pos = v(14, 12) } })
		T.eq((b.goal :: any).x, 10, "goes to where it last saw them")
	end)

	T.test("servant dies with nobody in sight: done with the spot, and listens again", function()
		local b = after("servant")
		local old = { pos = v(1, 0), radius = 15, at = 0.9, source = "servant" }
		Hollowed.lost(b, r, 1, v(0, 0), { { id = "master", pos = v(r.hearing_range_m + 1, 0) } })
		local i = Hollowed.step(b, r, 1, v(0, 0), { old }, {})
		T.eq(i.state, "wander", "the noise of the old fight doesn't call it back")
		T.eq(i.attack, nil)
		Hollowed.step(
			b,
			r,
			1.4,
			v(0, 0),
			{ old, { pos = v(8, 0), radius = 10, at = 1.2, source = "master" } },
			{}
		)
		T.eq(b.state, "investigate")
		T.eq(b.target, "master")
	end)

	T.test("once it has reached the next one, slipping away works as ever", function()
		local b = after("servant")
		Hollowed.lost(b, r, 1, v(0, 0), { { id = "master", pos = v(6, 0) } })
		Hollowed.step(b, r, 2, v(4, 0), {}, { { id = "master", pos = v(6, 0) } })
		Hollowed.step(b, r, 3, v(4, 0), {}, { { id = "master", pos = v(12, 0) } })
		T.eq((b.goal :: any).x, 6)
		Hollowed.step(b, r, 2 + r.give_up_s + 0.1, v(4, 0), {}, {})
		T.eq(b.state, "wander")
	end)
end
