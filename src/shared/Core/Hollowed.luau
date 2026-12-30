--!strict
-- Hollowed behaviour (SPEC_ENEMIES_ABBEY): hearing-driven, slow, dangerous in groups and the dark.
-- Pure decision logic: the server passes positions (metres, {x, y, z} tables), the noises in the world
-- and players nearby; this returns what the monster wants to do. Moving and swinging are done by the
-- server with Humanoid:MoveTo and the shared Combat rules.
--
--   wander --hears noise--> investigate --finds player--> chase --in range--> attack
--      ^                        |                            |
--      +------- gives up -------+---------- gives up --------+

local Hollowed = {}

export type Vec = { x: number, y: number, z: number }
export type Noise = { pos: Vec, radius: number, at: number, source: any? }
export type Target = { id: any, pos: Vec }

export type Brain = {
	state: "wander" | "investigate" | "chase",
	home: Vec,
	goal: Vec?,
	target: any?,
	lastSense: number, -- seconds, last time the goal/target was heard or seen
	nextWander: number,
	seed: number,
	deafTo: number?, -- noises up to then belong to a fight that is over
	watching: boolean?, -- keeps its eyes on the target until it gets there; the server ends it at a wall
}

export type Intent = { moveTo: Vec?, attack: any?, stop: boolean?, state: string }

local function dist(a: Vec, b: Vec): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end
Hollowed.dist = dist

function Hollowed.rules(rows: { any }): { [string]: number }
	local r = {}
	for _, row in rows do
		r[row.param] = row.value
	end
	return r
end

function Hollowed.new(home: Vec, seed: number?): Brain
	return {
		state = "wander",
		home = home,
		goal = nil,
		target = nil,
		lastSense = -math.huge,
		nextWander = 0,
		seed = seed or 1,
	}
end

-- Small deterministic generator so tests are repeatable.
local function rand(b: Brain): number
	b.seed = (b.seed * 1103515245 + 12345) % 2147483648
	return b.seed / 2147483648
end

-- Can this monster hear the noise from where it stands?
function Hollowed.hears(r: { [string]: number }, at: Vec, n: Noise, now: number): boolean
	if now - n.at > r.noise_memory_s then
		return false
	end
	return dist(at, n.pos) <= math.min(n.radius, r.hearing_range_m)
end

-- How far a moving player can be heard (metres).
function Hollowed.footstepRadius(r: { [string]: number }, armorNoise: number, sprinting: boolean): number
	local radius = r.walk_noise_m + armorNoise * r.walk_noise_per_armor_m
	return if sprinting then radius * r.sprint_noise_mult else radius
end

-- The nearest of those it can see, no further off than it could hear them.
function Hollowed.nearest(r: { [string]: number }, pos: Vec, seen: { Target }): Target?
	local best: Target? = nil
	local bestD = r.hearing_range_m
	for _, t in seen do
		local d = dist(pos, t.pos)
		if d <= bestD then
			best, bestD = t, d
		end
	end
	return best
end

-- Whoever it was after is dead: it goes for the nearest one in plain sight instead of striking at the empty spot.
-- With nobody in sight it is done with that fight and listens again.
function Hollowed.lost(b: Brain, r: { [string]: number }, now: number, pos: Vec, seen: { Target })
	local next_ = Hollowed.nearest(r, pos, seen)
	b.deafTo = now
	b.lastSense = now
	if next_ then
		b.state, b.target, b.goal, b.watching = "chase", next_.id, next_.pos, true
	else
		b.state, b.target, b.goal, b.watching = "wander", nil, nil, nil
		b.nextWander = now
	end
end

function Hollowed.step(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	noises: { Noise },
	players: { Target }
): Intent
	-- 1. Senses: anyone very close is noticed even in silence; otherwise the loudest noise heard.
	local closest: Target? = nil
	for _, p in players do
		if
			dist(pos, p.pos) <= r.sight_close_m
			and (closest == nil or dist(pos, p.pos) < dist(pos, closest.pos))
		then
			closest = p
		end
	end
	local heard: Noise? = nil
	for _, n in noises do
		if
			n.at > (b.deafTo or -math.huge)
			and Hollowed.hears(r, pos, n, now)
			and (heard == nil or n.radius > heard.radius)
		then
			heard = n
		end
	end

	if closest then
		b.state, b.target, b.goal, b.lastSense = "chase", closest.id, closest.pos, now
		b.watching = nil
	elseif heard then
		local src = heard.source
		if src ~= nil and b.state == "chase" and src == b.target then
			b.goal, b.lastSense = heard.pos, now -- still hear the one we're chasing
		elseif b.state ~= "chase" then
			b.state, b.goal, b.lastSense = "investigate", heard.pos, now
			b.target = src
		end
	end

	if b.watching then
		for _, p in players do
			if p.id == b.target and dist(pos, p.pos) <= r.hearing_range_m then
				b.lastSense = now
			end
		end
	end

	-- 2. Track the chased player's real position while we keep sensing them.
	if b.state == "chase" then
		for _, p in players do
			if p.id == b.target and now - b.lastSense <= 0.01 then
				b.goal = p.pos
			end
		end
	end

	-- 3. Give up.
	if b.state ~= "wander" and now - b.lastSense > r.give_up_s then
		b.state, b.goal, b.target = "wander", nil, nil
		b.nextWander = now
	end

	-- 4. Act.
	if b.state == "chase" then
		local goal = b.goal :: Vec
		local d = dist(pos, goal)
		-- walk to a point keep_distance_m short of the target, so the 5 Hz think doesn't overshoot
		local keep = r.keep_distance_m or 0
		local stop = d <= keep
		local short = goal
		if not stop and keep > 0 and d > 1e-6 then
			local k = (d - keep) / d
			short = { x = pos.x + (goal.x - pos.x) * k, y = goal.y, z = pos.z + (goal.z - pos.z) * k }
		end
		local moveTo = if stop then nil else short
		if d <= r.lunge_range_m then
			return { attack = b.target, moveTo = moveTo, stop = stop, state = b.state }
		end
		return { moveTo = moveTo, stop = stop, state = b.state }
	elseif b.state == "investigate" then
		local goal = b.goal :: Vec
		if dist(pos, goal) < 1 then
			-- arrived and found nothing: look around, then give up via timer
			return { moveTo = nil, state = b.state }
		end
		return { moveTo = goal, state = b.state }
	end
	if now >= b.nextWander then
		local a = rand(b) * math.pi * 2
		local d = rand(b) * r.wander_radius_m
		b.goal = { x = b.home.x + math.cos(a) * d, y = b.home.y, z = b.home.z + math.sin(a) * d }
		b.nextWander = now + r.wander_pause_s + rand(b) * r.wander_pause_s
	end
	return { moveTo = b.goal, state = b.state }
end

return Hollowed
