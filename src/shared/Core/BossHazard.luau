--!strict
-- The shapes a floor boss's blows sweep over the floor (D-070): lanes, rings that run outwards, a beam that turns, and
-- pools that stay. Pure: no Roblox services. Metres and seconds; angles are radians from +x towards +z.
-- Core/Boss decides when they come, Services/BossService asks here who is touched, client/BossUi draws the same shapes.
local BossHazard = {}

type Vec = { x: number, y: number, z: number }

-- Distance over the floor from p to the line between a and b.
function BossHazard.fromLine(p: Vec, a: Vec, b: Vec): number
	local dx, dz = b.x - a.x, b.z - a.z
	local len2 = dx * dx + dz * dz
	local t = if len2 > 1e-9 then math.clamp(((p.x - a.x) * dx + (p.z - a.z) * dz) / len2, 0, 1) else 0
	local ex, ez = p.x - (a.x + dx * t), p.z - (a.z + dz * t)
	return math.sqrt(ex * ex + ez * ez)
end

function BossHazard.along(a: Vec, b: Vec, t: number): Vec
	return { x = a.x + (b.x - a.x) * t, y = a.y, z = a.z + (b.z - a.z) * t }
end

-- From `pos` through `target` and on until the walls of the hall. A rush always goes the whole way.
function BossHazard.lane(pos: Vec, target: Vec, centre: Vec, halfX: number, halfZ: number): Vec
	local dx, dz = target.x - pos.x, target.z - pos.z
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-3 then
		dx, dz, len = 1, 0, 1
	end
	dx, dz = dx / len, dz / len
	local far = math.huge
	if math.abs(dx) > 1e-6 then
		far = math.min(far, ((if dx > 0 then centre.x + halfX else centre.x - halfX) - pos.x) / dx)
	end
	if math.abs(dz) > 1e-6 then
		far = math.min(far, ((if dz > 0 then centre.z + halfZ else centre.z - halfZ) - pos.z) / dz)
	end
	far = math.max(far, 0)
	return { x = pos.x + dx * far, y = pos.y, z = pos.z + dz * far }
end

-- Did the ring, running out from r0 to r1 in this moment, pass over somebody at this distance?
function BossHazard.swept(distance: number, r0: number, r1: number, width: number): boolean
	return distance >= r0 - width / 2 and distance <= r1 + width / 2
end

-- The beam's angle at `t` (0 to 1) of its sweep: slow to start, so its direction is clear before it is fast.
function BossHazard.beamAngle(from: number, to: number, t: number): number
	t = math.clamp(t, 0, 1)
	return from + (to - from) * (0.35 * t * t + 0.65 * t)
end

function BossHazard.beamEnd(pos: Vec, angle: number, length: number): Vec
	return { x = pos.x + math.cos(angle) * length, y = pos.y, z = pos.z + math.sin(angle) * length }
end

-- Is there something round (a crystal) between the two?
function BossHazard.covered(from: Vec, to: Vec, things: { Vec }, radius: number): boolean
	for _, t in things do
		if BossHazard.fromLine(t, from, to) <= radius then
			return true
		end
	end
	return false
end

-- Damage multiplier for `players` in the fight, so that a party of four isn't four times as fast as one alone.
function BossHazard.partyMult(players: number, extra: number): number
	return 1 / (1 + extra * math.max(0, players - 1))
end

return BossHazard
