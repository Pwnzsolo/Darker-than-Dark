local Servant = require("../../src/shared/Core/Servant")
local G = "../../src/shared/Data/Generated/"
local p: { [string]: number } = {}
for _, row in require(G .. "Classes/ClassRules") do
	p[row.param] = row.value
end
local REACH = 2

local function v(x: number, z: number, y: number?)
	return { x = x, y = y or 0, z = z }
end

-- Let it walk for some seconds towards whatever it wants, as the server would.
local function run(b: any, at: any, master: any, foes: { any }, seconds: number, walls: boolean?): (any, any)
	local last: any = nil
	for i = 1, math.floor(seconds * 5) do
		last = Servant.step(b, p, i / 5, at, master, foes, REACH, false)
		local to = last.moveTo
		if to and not walls then
			local dx, dz = to.x - at.x, to.z - at.z
			local d = math.sqrt(dx * dx + dz * dz)
			local step = math.min(d, p.servant_speed_m / 5)
			if d > 1e-6 then
				at = v(at.x + dx / d * step, at.z + dz / d * step)
			end
		elseif last.recall then
			return last, at
		end
	end
	return last, at
end

local function gap(a: any, b: any): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

return function(T)
	T.test("servant: stays by its master, each on a spot of its own", function()
		local a, atA = run(Servant.new(1, 0), v(9, 0), v(0, 0), {}, 6)
		local _, atB = run(Servant.new(2, 0), v(9, 0), v(0, 0), {}, 6)
		T.eq(a.stop, true)
		T.ok(gap(atA, v(0, 0)) < Servant.FOLLOW_M + Servant.SLACK_M + 0.01)
		T.ok(gap(atA, atB) > 1, "not on top of each other")
	end)

	T.test("servant: goes for the nearest enemy it sees and strikes with a rest in between", function()
		local b = Servant.new(1, 0)
		local foes = { { id = "far", pos = v(9, 0) }, { id = "near", pos = v(4, 0) } }
		local first = Servant.step(b, p, 0, v(0, 0), v(0, 0), foes, REACH, false)
		T.eq(b.target, "near")
		T.eq(first.moveTo, foes[2].pos)
		local blows = 0
		for i = 0, 50 do
			local intent = Servant.step(b, p, 1 + i / 10, v(3, 0), v(0, 0), foes, REACH, false)
			T.eq(intent.moveTo, nil)
			blows += if intent.attack == "near" then 1 else 0
		end
		T.ok(blows >= 5 and blows <= math.ceil(5 / p.servant_rest_s) + 1, blows .. " blows in 5 s")
		T.eq(Servant.step(b, p, 20, v(3, 0), v(0, 0), foes, REACH, true).attack, nil, "busy with a blow")
	end)

	T.test("servant: keeps its target while it can, and lets it go beyond the leash", function()
		local b = Servant.new(1, 0)
		Servant.step(b, p, 0, v(0, 0), v(0, 0), { { id = "a", pos = v(4, 0) } }, REACH, false)
		local both = { { id = "a", pos = v(6, 0) }, { id = "b", pos = v(3, 0) } }
		Servant.step(b, p, 0.2, v(2, 0), v(0, 0), both, REACH, false)
		T.eq(b.target, "a")
		local gone = { { id = "a", pos = v(p.servant_leash_m + 1, 0) } }
		local intent = Servant.step(b, p, 0.4, v(12, 0), v(0, 0), gone, REACH, false)
		T.eq(b.target, nil)
		T.ok(intent.moveTo and gap(intent.moveTo, v(0, 0)) < 3, "back to its master")
	end)

	T.test("servant: comes out of the floor when lost, on another floor or stuck behind a wall", function()
		local b = Servant.new(1, 0)
		T.eq(Servant.step(b, p, 0, v(p.servant_lost_m + 1, 0), v(0, 0), {}, REACH, false).recall, true)
		T.eq(Servant.step(b, p, 0, v(0, 0, 9), v(0, 0), {}, REACH, false).recall, true)
		T.eq((run(Servant.new(1, 0), v(9, 0), v(0, 0), {}, 6, true)).recall, true)
		-- but not when only its own spot beside its master is inside a wall
		T.eq((run(Servant.new(1, 0), v(1.5, -1), v(0, 0), {}, 6, true)).recall, nil)
	end)

	T.test(
		"servant: follows its master's footsteps round a corner instead of walking into the wall",
		function()
			local b = Servant.new(1, 0)
			Servant.step(b, p, 0, v(0, 0), v(2, 0), {}, REACH, false, true)
			-- the master goes on along x, then turns into a side passage and is out of sight
			local at, t = v(0, 0), 0
			local turned = false
			for _, m in { v(4, 0), v(6, 0), v(6, 2), v(6, 4), v(6, 6), v(6, 8), v(6, 8), v(6, 8), v(6, 8) } do
				for _ = 1, 3 do
					t += 0.2
					local i = Servant.step(b, p, t, at, m, {}, REACH, false, m.z == 0 or at.x > 5.2)
					T.eq(i.recall, nil)
					local to = i.moveTo
					if to then
						local d = gap(to, at)
						local s = math.min(d, p.servant_speed_m / 5)
						if d > 1e-6 then
							at = v(at.x + (to.x - at.x) / d * s, at.z + (to.z - at.z) / d * s)
						end
					end
					if at.x < 5 then
						T.ok(math.abs(at.z) < 1.8, "cut the corner at " .. at.x .. ", " .. at.z)
					else
						turned = true
					end
				end
			end
			T.ok(turned and gap(at, v(6, 8)) < 4.5, `caught up: {at.x}, {at.z}`)
		end
	)

	T.test("servant: goes on to where its target was last seen, then gives up", function()
		local b = Servant.new(1, 0)
		Servant.step(b, p, 0, v(0, 0), v(0, 0), { { id = "a", pos = v(6, 0) } }, REACH, false)
		local i = Servant.step(b, p, 0.4, v(1, 0), v(0, 0), {}, REACH, false)
		T.eq((i.moveTo :: any).x, 6)
		Servant.step(b, p, Servant.MEMORY_S + 0.5, v(3, 0), v(0, 0), {}, REACH, false)
		T.eq(b.target, nil)
	end)

	T.test("servant: leaves an enemy it can't get to alone for a while, unless they come to it", function()
		local b = Servant.new(1, 0)
		local foes = { { id = "a", pos = v(6, 0) } }
		local i: any
		local t = 0
		repeat
			t += 0.2
			i = Servant.step(b, p, t, v(0, 0), v(0, 1), foes, REACH, false)
		until i.recall or t > 5
		T.eq(i.recall, true)
		i = Servant.step(b, p, t + 0.2, v(0, 0), v(0, 1), foes, REACH, false)
		T.eq(b.target, nil, "not at it again at once")
		i = Servant.step(b, p, t + 0.4, v(0, 0), v(0, 1), { { id = "a", pos = v(1, 0) } }, REACH, false)
		T.eq(i.attack, "a", "but it defends itself")
		Servant.step(b, p, t + Servant.SHUN_S + 1, v(0, 0), v(0, 1), foes, REACH, false)
		T.eq(b.target, "a")
	end)

	T.test(
		"servant: stands behind a master who walks, never in their line of aim, and then stays put",
		function()
			for place = 1, 12 do
				local b = Servant.new(place, 0)
				local at = v(-3, 0)
				for i = 1, 40 do
					local master = v(math.min(i, 20) * 0.5, 0)
					local step = Servant.step(b, p, i / 5, at, master, {}, REACH, false)
					if step.moveTo then
						local d = gap(step.moveTo, at)
						local s = math.min(d, p.servant_speed_m / 5)
						if d > 1e-6 then
							at = v(
								at.x + (step.moveTo.x - at.x) / d * s,
								at.z + (step.moveTo.z - at.z) / d * s
							)
						end
					end
				end
				T.ok(at.x < 10 + Servant.FOLLOW_M * 0.4 + Servant.SLACK_M, "in front: " .. at.x - 10)
				T.eq(b.settled, true)
				T.eq(
					Servant.step(b, p, 9, at, v(10, 0.5), {}, REACH, false).stop,
					true,
					"a small step moves nobody"
				)
			end
		end
	)

	T.test("servant: the one with the least left in it makes room, not a better one", function()
		T.eq(Servant.weakest({}), nil)
		T.eq(Servant.weakest({ { strength = 1, left = 20 }, { strength = 0.6, left = 25 } }), 2)
		T.eq(Servant.weakest({ { strength = 1, left = 5 }, { strength = 0.6, left = 25 } }), 1)
	end)

	T.test("servant: the numbers fit each other", function()
		T.ok(p.servant_sight_m < p.servant_leash_m and p.servant_leash_m < p.servant_lost_m)
		T.ok(p.max_servants >= 1 and p.servant_charge_mult < 1)
	end)
end
