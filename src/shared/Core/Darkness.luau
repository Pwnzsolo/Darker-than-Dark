--!strict
-- The closing darkness (D-049): on every floor a circle of light that shrinks in stages until nothing is left. Floors
-- go one after another from the top, because the stairs only lead down. Pure: no Roblox services. Positions are in
-- whatever unit the caller uses; `clock` is seconds since the raid began. Numbers are in Data/Raid/darkness.csv.
--
-- The last of the light is always at a way out: the stairs where there are some, a rope on the last floor. The
-- circles before it lean towards the nearest rope, so there is a choice of exits for a while.
local Rng = require("./Rng")

local Darkness = {}

export type Exit = { kind: string, x: number, z: number } -- "stairs" | "rope_climb"
export type Floor = {
	x: number, -- its middle
	z: number,
	half: number, -- from the middle to an outside wall
	cell: number, -- side of one grid cell: radii in the data are in cells
	exits: { Exit },
}
export type Circle = { x: number, z: number, r: number }
export type Step = { from: number, to: number, start: Circle, stop: Circle }
export type Plan = { Step }

export type Now = {
	circle: Circle?, -- where there is still light; nil before the first warning: everywhere
	state: "calm" | "waiting" | "closing" | "gone",
	left: number, -- seconds until it moves again (calm, waiting) or stops (closing); 0 when all is gone
	stage: number, -- the one under way, or the last one that ended
}

local LEAN = 0.6 -- how much of the room to move a circle uses, so the way out is never at its very edge

local function towards(from: Circle, x: number, z: number, most: number): (number, number)
	local dx, dz = x - from.x, z - from.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-6 then
		return from.x, from.z
	end
	local k = math.min(most, d) / d
	return from.x + dx * k, from.z + dz * k
end

-- When and where one floor closes. `rows` are the generated Raid/Darkness rows.
function Darkness.plan(rows: { any }, layer: number, floor: Floor, seed: number): Plan
	local mine: { { from_s: number, to_s: number, radius_cells: number } } = {}
	for _, r in rows do
		if r.layer == layer then
			table.insert(mine, r)
		end
	end
	if #mine == 0 then
		return {}
	end
	local stairs, ropes = nil :: Exit?, {} :: { Exit }
	for _, e in floor.exits do
		if e.kind == "stairs" then
			stairs = e
		else
			table.insert(ropes, e)
		end
	end
	local last: Exit = stairs
		or (
			if #ropes > 0
				then ropes[Rng.new(seed):int(1, #ropes)]
				else { kind = "", x = floor.x, z = floor.z }
		)
	-- the point between the last way out and the nearest other one: a circle there holds both, if it can
	local mx, mz, near = last.x, last.z, math.huge
	for _, e in ropes do
		local d = math.sqrt((e.x - last.x) ^ 2 + (e.z - last.z) ^ 2)
		if e ~= last and d < near then
			near = d
			mx, mz = (e.x + last.x) / 2, (e.z + last.z) / 2
		end
	end

	-- from the end backwards: every circle lies inside the one before it, so lit ground never goes dark and back
	local circles: { Circle } = {}
	circles[#mine] = { x = last.x, z = last.z, r = mine[#mine].radius_cells * floor.cell }
	for i = #mine - 1, 1, -1 do
		local inner = circles[i + 1]
		local r = mine[i].radius_cells * floor.cell
		local room = r - inner.r
		local x, z = towards(inner, mx, mz, if i == #mine - 1 then room * LEAN else room)
		circles[i] = { x = x, z = z, r = r }
	end
	local first = circles[1]
	local reach = 0 -- to the furthest corner: the first circle starts round the whole floor
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local dx, dz = floor.x + sx * floor.half - first.x, floor.z + sz * floor.half - first.z
			reach = math.max(reach, math.sqrt(dx * dx + dz * dz))
		end
	end
	local plan: Plan = {}
	local before: Circle = { x = first.x, z = first.z, r = math.max(reach, first.r) }
	for i, row in mine do
		table.insert(plan, { from = row.from_s, to = row.to_s, start = before, stop = circles[i] })
		before = circles[i]
	end
	return plan
end

function Darkness.at(plan: Plan, clock: number): Now
	local before: Circle? = nil
	for i, s in plan do
		if clock < s.from then
			return {
				circle = before,
				state = if i == 1 then "calm" else "waiting",
				left = s.from - clock,
				stage = i - 1,
			}
		elseif clock < s.to then
			local t = (clock - s.from) / (s.to - s.from)
			local a, b = s.start, s.stop
			return {
				circle = { x = a.x + (b.x - a.x) * t, z = a.z + (b.z - a.z) * t, r = a.r + (b.r - a.r) * t },
				state = "closing",
				left = s.to - clock,
				stage = i,
			}
		end
		before = s.stop
	end
	if #plan == 0 then
		return { circle = nil, state = "calm", left = math.huge, stage = 0 }
	end
	return { circle = before, state = "gone", left = 0, stage = #plan }
end

-- Is (x, z) in the dark?
function Darkness.covers(circle: Circle?, x: number, z: number): boolean
	if circle == nil then
		return false
	end
	local dx, dz = x - circle.x, z - circle.z
	return circle.r <= 0 or dx * dx + dz * dz > circle.r * circle.r
end

-- How far (x, z) is from the light, and the way there (length 1); 0 in the light.
function Darkness.back(circle: Circle, x: number, z: number): (number, number, number)
	local dx, dz = circle.x - x, circle.z - z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-6 then
		return 0, 0, 0
	end
	return math.max(0, d - circle.r), dx / d, dz / d
end

return Darkness
