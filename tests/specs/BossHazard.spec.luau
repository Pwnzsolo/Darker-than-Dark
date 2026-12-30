local H = require("../../src/shared/Core/BossHazard")
local G = "../../src/shared/Data/Generated/"
local r = require("../../src/shared/Core/Hollowed").rules(require(G .. "Enemies/AiRules"))
local rows: any = require(G .. "Enemies/BossMoves")

local WALK = 4 -- metres a second, a little under a player's run
local STEP = 1 / 60

local function v(x: number, z: number): any
	return { x = x, y = 0, z = z }
end

local function moves(kind: string): { any }
	local out = {}
	for _, m in rows do
		if m.kind == kind then
			table.insert(out, m)
		end
	end
	return out
end

return function(T)
	local function near(got: number, want: number, slack: number)
		T.ok(math.abs(got - want) <= slack, `expected {want}, got {got}`)
	end
	T.test("boss hazard: a lane runs through its target to the wall", function()
		local to = H.lane(v(-5, 0), v(0, 0), v(0, 0), 10, 10)
		near(to.x, 10, 1e-6)
		near(to.z, 0, 1e-6)
		to = H.lane(v(0, 0), v(1, 3), v(0, 0), 10, 10)
		near(to.z, 10, 1e-6)
		near(to.x, 10 / 3, 1e-6)
		local still = H.lane(v(2, 2), v(2, 2), v(0, 0), 10, 10)
		T.ok(still.x == still.x and math.abs(still.x) <= 10, "a target in the same spot is fine")
	end)

	T.test("boss hazard: whoever steps sideways when the lane shows is out of it in time", function()
		for _, m in moves("rush") do
			-- the later lanes warn a little shorter (Core/Boss NEXT_LANE); half a second to notice
			T.ok((m.cast_s * 0.85 - 0.4) * WALK > m.radius_m, m.move)
		end
	end)

	T.test("boss hazard: a ring passes everyone once, and a jump clears it", function()
		for _, m in moves("wave") do
			local width = r.boss_wave_width_m
			for d = 1, m.radius_m - 1 do
				local under, last = 0, 0
				for t = STEP, m.time_s, STEP do
					local now = t / m.time_s * m.radius_m
					under += if H.swept(d, last, now, width) then STEP else 0
					last = now
				end
				T.ok(under > 0, "the ring misses nobody")
				T.ok(under < 0.3, `{d} m: {under} s is longer than a jump stays up`)
			end
			T.ok(not H.swept(m.radius_m + 1, 0, m.radius_m, width))
		end
	end)

	T.test("boss hazard: the beam never jumps, and can be outrun near the boss", function()
		for _, m in moves("beam") do
			local from, to = 0, math.rad(r.boss_beam_sweep_deg)
			local last, fastest = from, 0
			for t = STEP, m.time_s, STEP do
				local a = H.beamAngle(from, to, t / m.time_s)
				fastest = math.max(fastest, (a - last) / STEP)
				T.ok(a >= last)
				last = a
			end
			near(H.beamAngle(from, to, 1), to, 1e-9)
			T.ok(fastest * 3 < WALK * 1.4, `{fastest * 3} m/s at three metres`)
			T.ok(m.damage / r.boss_beam_every_s < 40, "touching it hurts, standing in it kills")
		end
	end)

	T.test("boss hazard: a crystal between the boss and somebody hides them", function()
		T.ok(H.covered(v(0, 0), v(10, 0), { v(5, 0.5) }, 1.2))
		T.ok(not H.covered(v(0, 0), v(10, 0), { v(5, 2) }, 1.2))
		T.ok(not H.covered(v(0, 0), v(4, 0), { v(9, 0) }, 1.2), "one behind them is no help")
	end)
end
