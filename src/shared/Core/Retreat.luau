--!strict
-- Backing away from someone, shared by elite brains (K-11): run straight back, notice a wall or corner,
-- stand and fight for a while, then try sideways. Same idea as the Bonewright's own retreat.
local Hollowed = require("./Hollowed")

local Retreat = {}

type Vec = Hollowed.Vec

export type Retreat = {
	markPos: Vec?, -- where and when progress was last checked
	markAt: number,
	turn: number, -- radians away from "straight back"
	corneredUntil: number,
}

local STUCK_M = 0.5 -- less than this between checks counts as not moving
local STEP_M = 5 -- how far ahead to aim
local FORGET_S = 2 -- without retreating for this long, the next one starts fresh

function Retreat.new(): Retreat
	return { markPos = nil, markAt = -math.huge, turn = 0, corneredUntil = -math.huge }
end

-- Where to run, or nil while cornered: then it should stand and fight.
function Retreat.step(b: Retreat, r: { [string]: number }, now: number, pos: Vec, from: Vec): Vec?
	if now < b.corneredUntil then
		return nil
	end
	local mark = b.markPos
	if mark == nil or now - b.markAt > r.elite_stuck_s + FORGET_S then
		if mark == nil and now - b.corneredUntil > FORGET_S then
			b.turn = 0
		end
		b.markPos, b.markAt = pos, now
	elseif now - b.markAt >= r.elite_stuck_s then
		if Hollowed.dist(pos, mark) < STUCK_M then
			b.corneredUntil = now + r.elite_cornered_s
			b.turn = if b.turn > 0 then -math.pi / 2 else math.pi / 2
			b.markPos = nil
			return nil
		end
		b.markPos, b.markAt = pos, now
	end
	local dx, dz = pos.x - from.x, pos.z - from.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		dx, dz, d = 1, 0, 1 -- on top of each other: any direction will do
	end
	local c, s = math.cos(b.turn), math.sin(b.turn)
	local ux, uz = dx / d, dz / d
	return { x = pos.x + (ux * c - uz * s) * STEP_M, y = pos.y, z = pos.z + (ux * s + uz * c) * STEP_M }
end

return Retreat
