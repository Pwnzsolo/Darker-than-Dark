--!strict
-- Projectile rules (K-5): flight and hits for arrows and bolts. Pure: no Roblox services.
-- Each step the server raycasts the segment returned by Projectile.step, and on contact calls
-- Projectile.resolveHit. Distances are metres, flight times are seconds; `now` is milliseconds on the
-- server clock, as in Core/Combat. y is up. Numbers come from Data/Combat/projectiles.csv.
local Combat = require("./Combat")
local LagComp = require("./LagComp")

local Projectile = {}

export type Vec = { x: number, y: number, z: number }

export type Projectile = {
	row: any,
	pos: Vec,
	vel: Vec,
	left: number, -- metres it may still fly
	done: boolean,
}

export type Segment = { from: Vec, to: Vec }

function Projectile.rows(rows: { any }): { [string]: any }
	local byId = {}
	for _, row in rows do
		byId[row.id] = row
	end
	return byId
end

local function length(v: Vec): number
	return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
end

function Projectile.lerp(a: Vec, b: Vec, t: number): Vec
	return { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t }
end

-- Flight -----------------------------------------------------------------------------------------

-- `dir` needs no particular length. `rangeM` is the weapon's reach; the shorter of the two ranges counts.
function Projectile.launch(row: any, from: Vec, dir: Vec, rangeM: number?): Projectile
	local len = length(dir)
	assert(len > 0, "a projectile needs a direction")
	local k = row.speed_mps / len
	return {
		row = row,
		pos = from,
		vel = { x = dir.x * k, y = dir.y * k, z = dir.z * k },
		left = math.min(row.max_range_m, rangeM or math.huge),
		done = false,
	}
end

-- Fly for `dt` seconds. Returns the segment flown, or nil once the projectile is spent. The last segment
-- is cut off at the maximum range.
function Projectile.step(p: Projectile, dt: number): Segment?
	if p.done or dt <= 0 then
		return nil
	end
	local from, v, g = p.pos, p.vel, p.row.gravity_mps2
	-- exact for constant gravity, so the path is the same at any step rate
	local to = { x = from.x + v.x * dt, y = from.y + v.y * dt - g * dt * dt / 2, z = from.z + v.z * dt }
	local flown = length({ x = to.x - from.x, y = to.y - from.y, z = to.z - from.z })
	if flown >= p.left then
		to = Projectile.lerp(from, to, p.left / flown)
		p.done = true
	end
	p.left = math.max(0, p.left - flown)
	p.pos = to
	p.vel = { x = v.x, y = v.y - g * dt, z = v.z }
	return { from = from, to = to }
end

-- It hit something: it flies no further.
function Projectile.stop(p: Projectile)
	p.done = true
end

-- Direction to launch in so that gravity brings the projectile onto `to` (the flatter of the two arcs).
-- nil when it is out of reach. Monsters use this; players aim for themselves.
function Projectile.aim(row: any, from: Vec, to: Vec): Vec?
	local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
	local flat = math.sqrt(dx * dx + dz * dz)
	local g, v2 = row.gravity_mps2, row.speed_mps * row.speed_mps
	if flat < 1e-6 or g == 0 then
		return if flat < 1e-6 and dy == 0 then nil else { x = dx, y = dy, z = dz }
	end
	local root = v2 * v2 - g * (g * flat * flat + 2 * dy * v2)
	if root < 0 then
		return nil
	end
	local slope = (v2 - math.sqrt(root)) / (g * flat)
	return { x = dx / flat, y = slope, z = dz / flat }
end

-- Lag compensation -------------------------------------------------------------------------------

-- Where a player's projectile starts: where the shooter stood `rewindMs` ago, when they let go. Uses the
-- history the server already records for melee; rewindMs is LagComp.rewindMs, so it is capped.
-- The projectile is not moved ahead to make up for the delay, so targets get its whole flight to react.
function Projectile.launchPoint<T>(
	history: LagComp.History<T>,
	now: number,
	rewindMs: number,
	lerp: (T, T, number) -> T
): T?
	return LagComp.sample(history, now - rewindMs, lerp)
end

-- Hits -------------------------------------------------------------------------------------------

-- Is the projectile flying into the defender's guard? Judged by its flight, not by where the shooter has
-- gone since. `look` is the way the defender faces.
function Projectile.inFront(rules: Combat.Rules, p: Projectile, look: Vec): boolean
	local vx, vz = -p.vel.x, -p.vel.z
	local len = math.sqrt(vx * vx + vz * vz) * math.sqrt(look.x * look.x + look.z * look.z)
	if len < 1e-6 then
		return false -- straight down
	end
	return (vx * look.x + vz * look.z) / len >= math.cos(math.rad(rules.p.block_cone_deg / 2))
end

-- Resolve contact. Same rules as a melee hit (zones, armour, friendly fire), except that a guard always
-- blocks and never parries, and the shooter may be doing anything by now, or be dead.
-- weaponDamage is the shooter's weapon or monster damage; the projectile row scales it.
function Projectile.resolveHit(
	rules: Combat.Rules,
	p: Projectile,
	shooter: Combat.Fighter,
	target: Combat.Fighter,
	hit: { weaponDamage: number, zone: string, inFront: boolean, now: number }
): Combat.HitResult
	if shooter == target then
		return { kind = "ignored", damage = 0 }
	end
	Projectile.stop(p)
	return Combat.resolveHit(rules, shooter, target, {
		weaponDamage = hit.weaponDamage,
		zone = hit.zone,
		direction = "thrust", -- a straight point, so head hits count
		inFront = hit.inFront,
		now = hit.now,
		held = p.row,
		projectile = true,
	})
end

return Projectile
