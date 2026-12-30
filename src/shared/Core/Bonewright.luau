--!strict
-- Bonewright Archer behaviour (SPEC_ENEMIES_ABBEY): holds 10-20 m from its target and shoots on an
-- interval, backs off when someone closes in, and needs line of sight.
-- Pure decision logic in the same shape as Core/Hollowed. Positions are metres, times are seconds.
--
--   wander --hears noise--> investigate --sees player--> shoot <--room again / --too close--> retreat
--      ^                        |                          |                                     |
--      +------- gives up -------+------ gives up ------ search <------- loses sight -------------+
local Hollowed = require("./Hollowed")
local Wander = require("./Wander")

local Bonewright = {}

type Vec = Hollowed.Vec
type Noise = Hollowed.Noise

-- `visible`: the server's sight check for this archer. It covers walls and darkness.
export type Target = { id: any, pos: Vec, visible: boolean }

export type State = "wander" | "investigate" | "shoot" | "retreat" | "search"

export type Brain = {
	state: State,
	wander: Wander.Wander,
	interval: number, -- seconds between shots
	goal: Vec?, -- where the target or noise was last sensed
	target: any?,
	lastSense: number,
	nextShot: number,
	shots: number,
	-- running away: where and when progress was last checked, and which way to try
	markPos: Vec?,
	markAt: number,
	turn: number, -- radians away from "straight back"
	corneredUntil: number,
	deafTo: number?, -- noises up to then belong to a fight that is over
}

export type Intent = {
	moveTo: Vec?,
	stop: boolean, -- stand still: cancel the last move
	attack: any?, -- target id
	attackId: string?, -- attacks.csv id, set with `attack`
	rattle: boolean, -- just spotted a player: make a noise of bonewright_rattle_m that calls Hollowed
	state: string,
}

local STUCK_M = 0.5 -- less than this between checks counts as not moving
local STEP_M = 5 -- how far ahead to aim when backing off

-- `row` is the enemies.csv row.
function Bonewright.new(home: Vec, seed: number?, row: { attack_interval_s: number }): Brain
	return {
		state = "wander",
		wander = Wander.new(home, seed),
		interval = row.attack_interval_s,
		goal = nil,
		target = nil,
		lastSense = -math.huge,
		nextShot = 0,
		shots = 0,
		markPos = nil,
		markAt = 0,
		turn = 0,
		corneredUntil = -math.huge,
	}
end

-- The current target while it can be seen, unless someone else has come too close; otherwise the
-- nearest player in sight.
local function pickTarget(b: Brain, r: { [string]: number }, pos: Vec, players: { Target }): Target?
	local nearest: Target? = nil
	local current: Target? = nil
	for _, p in players do
		local d = Hollowed.dist(pos, p.pos)
		if p.visible and d <= r.bonewright_sight_m then
			if nearest == nil or d < Hollowed.dist(pos, nearest.pos) then
				nearest = p
			end
			if p.id == b.target then
				current = p
			end
		end
	end
	if current and nearest and Hollowed.dist(pos, nearest.pos) >= r.bonewright_min_range_m then
		return current
	end
	return nearest
end

-- A point behind the archer, seen from the target, turned by b.turn.
local function awayFrom(b: Brain, pos: Vec, from: Vec): Vec
	local dx, dz = pos.x - from.x, pos.z - from.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		dx, dz, d = 1, 0, 1 -- standing on top of each other: any direction will do
	end
	local c, s = math.cos(b.turn), math.sin(b.turn)
	local ux, uz = dx / d, dz / d
	return { x = pos.x + (ux * c - uz * s) * STEP_M, y = pos.y, z = pos.z + (ux * s + uz * c) * STEP_M }
end

-- Notice when running gets nowhere (a wall or a corner), then stand and fight for a while and try
-- running sideways next.
local function checkCornered(b: Brain, r: { [string]: number }, now: number, pos: Vec)
	if b.markPos == nil then
		b.markPos, b.markAt = pos, now
	elseif now - b.markAt >= r.bonewright_stuck_s then
		if Hollowed.dist(pos, b.markPos) < STUCK_M then
			b.corneredUntil = now + r.bonewright_cornered_s
			b.turn = if b.turn > 0 then -math.pi / 2 else math.pi / 2
			b.markPos = nil
		else
			b.markPos, b.markAt = pos, now
		end
	end
end

-- Whoever it was after is dead: it comes looking for the nearest one in plain sight, or is done with that fight.
function Bonewright.lost(b: Brain, r: { [string]: number }, now: number, pos: Vec, seen: { Hollowed.Target })
	local next_ = Hollowed.nearest(r, pos, seen)
	b.deafTo = now
	b.target, b.lastSense = nil, now
	if next_ then
		b.state, b.goal = "investigate", next_.pos
	else
		b.state, b.goal = "wander", nil
		b.wander.nextMove = now
	end
end

function Bonewright.step(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	noises: { Noise },
	players: { Target }
): Intent
	local intent: Intent =
		{ moveTo = nil, stop = false, attack = nil, attackId = nil, rattle = false, state = "wander" }

	-- 1. Senses. Sight beats sound; noises only matter while it isn't fighting.
	local target = pickTarget(b, r, pos, players)
	if target then
		intent.rattle = b.state == "wander" or b.state == "investigate"
		if b.state ~= "retreat" then
			b.state = "shoot"
		end
		b.target, b.goal, b.lastSense = target.id, target.pos, now
	else
		if b.state == "shoot" or b.state == "retreat" then
			b.state = "search"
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
		if heard then
			if b.state == "wander" then
				b.state = "investigate"
			end
			if b.state == "investigate" or heard.source == b.target then
				b.goal, b.lastSense = heard.pos, now
			end
		end
		if b.state ~= "wander" and now - b.lastSense > r.give_up_s then
			b.state, b.goal, b.target = "wander", nil, nil
			b.wander.nextMove = now
		end
	end

	-- 2. Act.
	if target then
		local d = Hollowed.dist(pos, target.pos)
		if d < r.bonewright_retreat_m then
			b.state = "retreat"
		elseif d >= r.bonewright_min_range_m then
			b.state = "shoot"
		end
		if b.state == "shoot" then
			b.markPos, b.turn, b.corneredUntil = nil, 0, -math.huge
		end

		local cornered = now < b.corneredUntil
		if b.state == "retreat" and not cornered then
			checkCornered(b, r, now, pos)
			cornered = now < b.corneredUntil
		end
		if not cornered and d < r.bonewright_min_range_m then
			intent.moveTo = awayFrom(b, pos, target.pos)
		elseif d > r.bonewright_max_range_m then
			intent.moveTo = target.pos
		end
		if (b.state == "shoot" or cornered) and d <= r.bonewright_max_range_m and now >= b.nextShot then
			b.nextShot = now + b.interval
			b.shots += 1
			intent.attack = target.id
			intent.attackId = if b.shots % r.bonewright_volley_every == 0
				then "bonewright_volley"
				else "bonewright_shot"
		end
	elseif b.state == "wander" then
		intent.moveTo = Wander.step(b.wander, r, now)
	elseif b.goal and Hollowed.dist(pos, b.goal) > r.bonewright_min_range_m then
		intent.moveTo = b.goal -- walk until it could see them, but no closer than it likes to fight
	end
	intent.stop = intent.moveTo == nil
	intent.state = b.state
	return intent
end

return Bonewright
