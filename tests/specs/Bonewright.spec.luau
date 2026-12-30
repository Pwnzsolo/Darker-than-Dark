local Hollowed = require("../../src/shared/Core/Hollowed")
local Bonewright = require("../../src/shared/Core/Bonewright")
local G = "../../src/shared/Data/Generated/"
local r = Hollowed.rules(require(G .. "Enemies/AiRules"))
local attacks = require(G .. "Combat/Attacks")

local row: any
for _, e in require(G .. "Enemies/Enemies") do
	if e.id == "en_bonewright" then
		row = e
	end
end

local function v(x: number, z: number)
	return { x = x, y = 0, z = z }
end

local function player(x: number, z: number, visible: boolean?, id: string?)
	return { id = id or "p1", pos = v(x, z), visible = visible ~= false }
end

local function new()
	return Bonewright.new(v(0, 0), 7, row)
end

return function(T)
	T.test("archer: wanders near home with nobody around", function()
		local b = new()
		for t = 0, 60 do
			local i = Bonewright.step(b, r, t, v(0, 0), {}, {})
			T.eq(i.state, "wander")
			T.eq(i.attack, nil)
			T.ok(i.moveTo and Hollowed.dist(i.moveTo, v(0, 0)) <= r.wander_radius_m + 1e-9)
		end
	end)

	T.test("archer: stands and shoots on its interval between 10 and 20 m", function()
		local b = new()
		local shots = {}
		for step = 0, 100 do
			local t = step / 10
			local i = Bonewright.step(b, r, t, v(0, 0), {}, { player(15, 0) })
			T.eq(i.moveTo, nil, "holds its ground")
			T.eq(i.stop, true)
			if i.attack then
				T.eq(i.attack, "p1")
				table.insert(shots, t)
			end
		end
		T.eq(#shots, 5, "shots in 10 s")
		for i = 2, #shots do
			T.ok(shots[i] - shots[i - 1] >= row.attack_interval_s - 1e-6)
		end
	end)

	T.test("archer: every third shot is a volley, and every attack exists and fits the interval", function()
		local b = new()
		local ids = {}
		for t = 0, 30, 3 do
			table.insert(ids, Bonewright.step(b, r, t, v(0, 0), {}, { player(15, 0) }).attackId)
		end
		T.eq(ids[1], "bonewright_shot")
		T.eq(ids[2], "bonewright_shot")
		T.eq(ids[3], "bonewright_volley")
		T.eq(ids[6], "bonewright_volley")
		local found = 0
		for _, a in attacks do
			if a.id == "bonewright_shot" or a.id == "bonewright_volley" then
				found += 1
				T.ok(a.windup_ms + a.active_ms + a.recovery_ms <= row.attack_interval_s * 1000, a.id)
			end
		end
		T.eq(found, 2)
	end)

	T.test("archer: never shoots without line of sight or out of range, and closes in", function()
		local b = new()
		for t = 0, 20 do
			T.eq(Bonewright.step(b, r, t, v(0, 0), {}, { player(12, 0, false) }).attack, nil)
		end
		T.eq(b.state, "wander", "a hidden player is not noticed")
		local i = Bonewright.step(b, r, 21, v(0, 0), {}, { player(23, 0) })
		T.eq(i.attack, nil)
		T.eq((i.moveTo :: any).x, 23, "walks closer")
		i = Bonewright.step(b, r, 22, v(0, 0), {}, { player(30, 0) })
		T.eq(b.state, "search", "beyond its sight range")
	end)

	T.test("archer: gives ground inside 10 m while shooting, runs without shooting inside 6 m", function()
		local b = new()
		local i = Bonewright.step(b, r, 0, v(0, 0), {}, { player(8, 0) })
		T.eq(i.attack, "p1")
		T.ok((i.moveTo :: any).x < 0, "backs away from the player")
		i = Bonewright.step(b, r, 10, v(0, 0), {}, { player(5, 0) })
		T.eq(i.state, "retreat")
		T.eq(i.attack, nil)
		T.ok((i.moveTo :: any).x < 0)
		-- keeps running until it has its range back
		i = Bonewright.step(b, r, 10.5, v(-3, 0), {}, { player(5, 0) })
		T.eq(i.state, "retreat")
		i = Bonewright.step(b, r, 11, v(-6, 0), {}, { player(5, 0) })
		T.eq(i.state, "shoot")
		T.eq(i.attack, "p1")
	end)

	T.test("archer: cornered, it stands and shoots, then tries another way out", function()
		local b = new()
		local shot, first, sideways = false, nil, false
		for step = 0, 60 do
			-- it never gets anywhere: its back is to a wall
			local i = Bonewright.step(b, r, step / 10, v(0, 0), {}, { player(3, 0) })
			if step == 0 then
				first = i.moveTo
				T.eq(i.attack, nil)
			end
			if i.attack then
				shot = true
				T.eq(i.moveTo, nil, "stands to shoot")
				T.ok(step / 10 >= r.bonewright_stuck_s)
			elseif shot and i.moveTo then
				sideways = sideways or math.abs(i.moveTo.z) > 1
			end
		end
		T.ok((first :: any).x < 0)
		T.ok(shot, "fights back")
		T.ok(sideways, "tries to slip past")
	end)

	T.test("archer: a player on the same spot does not break it", function()
		local i = Bonewright.step(new(), r, 0, v(2, 2), {}, { player(2, 2) })
		local m = i.moveTo :: any
		T.ok(m.x == m.x and m.z == m.z, "no NaN")
		T.ok(Hollowed.dist(m, v(2, 2)) > 1)
	end)

	T.test("archer: searches where it lost the target, then gives up", function()
		local b = new()
		Bonewright.step(b, r, 0, v(0, 0), {}, { player(18, 0) })
		local i = Bonewright.step(b, r, 1, v(0, 0), {}, { player(18, 9, false) })
		T.eq(i.state, "search")
		T.eq(i.attack, nil)
		T.eq((i.moveTo :: any).x, 18)
		T.eq((i.moveTo :: any).z, 0, "goes to where it last saw them, not where they are")
		i = Bonewright.step(b, r, 2, v(9, 0), {}, {})
		T.eq(i.moveTo, nil, "does not walk right up to the spot")
		i = Bonewright.step(b, r, r.give_up_s + 0.1, v(9, 0), {}, {})
		T.eq(i.state, "wander")
		T.eq(b.target, nil)
	end)

	T.test("archer: keeps its target, but turns on anyone who gets close", function()
		local b = new()
		Bonewright.step(b, r, 0, v(0, 0), {}, { player(16, 0) })
		Bonewright.step(b, r, 1, v(0, 0), {}, { player(16, 0), player(0, 12, true, "p2") })
		T.eq(b.target, "p1")
		Bonewright.step(b, r, 2, v(0, 0), {}, { player(16, 0), player(0, 5, true, "p2") })
		T.eq(b.target, "p2")
	end)

	T.test("archer: investigates noise, and rattles once when it spots someone", function()
		local b = new()
		local i = Bonewright.step(b, r, 0, v(0, 0), { { pos = v(15, 0), radius = 18, at = 0 } }, {})
		T.eq(i.state, "investigate")
		T.eq((i.moveTo :: any).x, 15)
		T.eq(i.rattle, false)
		T.eq(Bonewright.step(b, r, 1, v(0, 0), {}, { player(15, 0) }).rattle, true)
		T.eq(Bonewright.step(b, r, 2, v(0, 0), {}, { player(15, 0) }).rattle, false)
		Bonewright.step(b, r, 3, v(0, 0), {}, {})
		T.eq(Bonewright.step(b, r, 4, v(0, 0), {}, { player(15, 0) }).rattle, false, "same fight")
	end)

	T.test("archer: when its target dies it comes for the next one, not the empty spot", function()
		local b = new()
		Bonewright.step(b, r, 0, v(0, 0), {}, { player(5, 0, true, "servant") })
		Bonewright.lost(b, r, 1, v(0, 0), { { id = "p1", pos = v(0, 16) } })
		local i = Bonewright.step(b, r, 1, v(0, 0), {}, {})
		T.eq((i.moveTo :: any).z, 16)
		Bonewright.step(b, r, 2, v(0, 0), { { pos = v(0, -12), radius = 15, at = 2, source = "p1" } }, {})
		T.eq((b.goal :: any).z, -12, "and it listens")
		Bonewright.lost(b, r, 3, v(0, 0), {})
		T.eq(Bonewright.step(b, r, 3, v(0, 0), {}, {}).state, "wander")
	end)
end
