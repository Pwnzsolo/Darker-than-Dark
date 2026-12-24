--!strict
-- Idle wandering shared by monster brains: shuffle around a home point, pausing between moves.
local Hollowed = require("./Hollowed")
local Rng = require("./Rng")

local Wander = {}

type Vec = Hollowed.Vec

export type Wander = { home: Vec, goal: Vec, nextMove: number, rng: Rng.Rng }

function Wander.new(home: Vec, seed: number?): Wander
	return { home = home, goal = home, nextMove = 0, rng = Rng.new(seed or 1) }
end

-- Where to walk now (metres).
function Wander.step(w: Wander, r: { [string]: number }, now: number): Vec
	if now >= w.nextMove then
		local angle = w.rng:next() * math.pi * 2
		local d = w.rng:next() * r.wander_radius_m
		w.goal = { x = w.home.x + math.cos(angle) * d, y = w.home.y, z = w.home.z + math.sin(angle) * d }
		w.nextMove = now + r.wander_pause_s * (1 + w.rng:next())
	end
	return w.goal
end

return Wander
