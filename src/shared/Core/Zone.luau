--!strict
-- Places an ability leaves behind: a circle of smoke, frost or holy ground, or a wall of fire. Pure: no Roblox
-- services. Seen from above, in metres; the caller checks the height. AbilityService applies what happens in one.
local Zone = {}

export type Zone = {
	x: number,
	z: number,
	radius: number, -- of a circle, or half the width of a wall
	wall: { x: number, z: number }?, -- a wall: the direction it runs in, of length 1
}

Zone.WALL_HALF_M = 0.8 -- how near its middle a wall of fire burns
Zone.ARMS_LENGTH_M = 1.5 -- even in smoke you see someone this near

function Zone.circle(x: number, z: number, radius: number): Zone
	return { x = x, z = z, radius = radius, wall = nil }
end

-- A wall across the way someone looks (fx, fz).
function Zone.across(x: number, z: number, fx: number, fz: number, half: number): Zone
	local len = math.sqrt(fx * fx + fz * fz)
	local along = if len > 1e-6 then { x = -fz / len, z = fx / len } else { x = 1, z = 0 }
	return { x = x, z = z, radius = half, wall = along }
end

function Zone.contains(zone: Zone, x: number, z: number): boolean
	local dx, dz = x - zone.x, z - zone.z
	local w = zone.wall
	if w then
		return math.abs(dx * w.x + dz * w.z) <= zone.radius
			and math.abs(dx * w.z - dz * w.x) <= Zone.WALL_HALF_M
	end
	return dx * dx + dz * dz <= zone.radius * zone.radius
end

-- Does the straight line from a to b pass through it?
local function crosses(zone: Zone, ax: number, az: number, bx: number, bz: number): boolean
	local dx, dz = bx - ax, bz - az
	local w = zone.wall
	if w then
		-- which side of the wall each end is on, and where the line meets it
		local a = (ax - zone.x) * w.z - (az - zone.z) * w.x
		local b = (bx - zone.x) * w.z - (bz - zone.z) * w.x
		if a * b > 0 or a == b then
			return false
		end
		local t = a / (a - b)
		local along = (ax + dx * t - zone.x) * w.x + (az + dz * t - zone.z) * w.z
		return math.abs(along) <= zone.radius
	end
	local len2 = dx * dx + dz * dz
	local t = if len2 > 0 then ((zone.x - ax) * dx + (zone.z - az) * dz) / len2 else 0
	t = math.clamp(t, 0, 1)
	return Zone.contains(zone, ax + dx * t, az + dz * t)
end

-- Does a dome or a wall of light stop something flying from a to b? A dome lets out what is loosed inside it.
function Zone.stops(zone: Zone, ax: number, az: number, bx: number, bz: number): boolean
	return (zone.wall ~= nil or not Zone.contains(zone, ax, az)) and crosses(zone, ax, az, bx, bz)
end

-- The way out of it from (x, z), of length 1: from the middle of a circle, or straight off a wall.
function Zone.outward(zone: Zone, x: number, z: number): (number, number)
	local dx, dz = x - zone.x, z - zone.z
	local w = zone.wall
	if w then
		local side = if dx * w.z - dz * w.x >= 0 then 1 else -1
		return w.z * side, -w.x * side
	end
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		return 1, 0
	end
	return dx / len, dz / len
end

-- Does it hide someone at b from eyes at a?
function Zone.hides(zone: Zone, ax: number, az: number, bx: number, bz: number): boolean
	local dx, dz = bx - ax, bz - az
	if dx * dx + dz * dz <= Zone.ARMS_LENGTH_M * Zone.ARMS_LENGTH_M then
		return false
	end
	return crosses(zone, ax, az, bx, bz)
end

return Zone
