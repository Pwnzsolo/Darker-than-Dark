--!strict
-- The brain of a floor boss (D-049). Pure: no Roblox services. Positions are metres, times are seconds. What each boss
-- can do is in Data/Enemies/boss_moves.csv, and the numbers they share are the boss_ rows of ai_rules.csv.
--
--   asleep --a player in its hall--> fight --below boss_rage_health--> raging
--      ^                               |
--      +--- hall empty for a while ----+   (full health, the monsters it called are gone)
--
-- It never leaves its hall. Between ordinary blows it uses its moves, always with a warning first:
--   slam    a circle round itself                 rain    circles under everyone, in waves
--   blink   it appears where the furthest player stood, with a blow
--   ring    a ring of shards                      summon  calls monsters
local Hollowed = require("./Hollowed")
local Rng = require("./Rng")

local Boss = {}

type Vec = Hollowed.Vec

export type Arena = { centre: Vec, half: Vec } -- the floor of its hall
export type Target = { id: any, pos: Vec }
export type Blast = { pos: Vec, radius: number, damage: number, at: number } -- hits whoever is in it at `at`

export type Senses = {
	health: number, -- share left, 0 to 1
	players: { Target },
	minions: number, -- how many of the monsters it called are alive
	busy: boolean, -- in the middle of a blow, or reeling
}

export type Brain = {
	arena: Arena,
	moves: { any },
	rng: Rng.Rng,
	awake: boolean,
	raging: boolean,
	target: any?,
	retargetAt: number,
	lastPlayer: number,
	ready: { [string]: number }, -- when each move may be used again
	firstBlow: number, -- it roars before it strikes
	nextMove: number,
	cast: { move: any, ends: number, spot: Vec? }?,
	waves: { move: any, left: number, at: number }?, -- a rain that is still falling
	blasts: { Blast }, -- shown, but not gone off yet
}

export type Intent = {
	state: string, -- "asleep" | "fight" | "cast" | "return"
	moveTo: Vec?,
	stop: boolean,
	attack: any?, -- target id: an ordinary blow
	speedMult: number,
	-- the rest is set for one step only, when it happens
	woke: boolean,
	raged: boolean,
	casting: any?, -- a move begins: its row
	marks: { Blast }, -- show these circles until they go off
	blasts: { Blast }, -- these go off now
	blinkTo: Vec?,
	ring: any?, -- throw this move's shards
	summon: { enemy: string, at: { Vec } }?,
	reset: boolean,
}

function Boss.moves(rows: { any }, boss: string): { any }
	local out = {}
	for _, r in rows do
		if r.boss == boss then
			table.insert(out, r)
		end
	end
	return out
end

function Boss.new(arena: Arena, moves: { any }, seed: number): Brain
	return {
		arena = arena,
		moves = moves,
		rng = Rng.new(seed),
		awake = false,
		raging = false,
		target = nil,
		retargetAt = 0,
		lastPlayer = 0,
		ready = {},
		firstBlow = 0,
		nextMove = 0,
		cast = nil,
		waves = nil,
		blasts = {},
	}
end

local dist = Hollowed.dist

function Boss.inside(arena: Arena, p: Vec): boolean
	return math.abs(p.x - arena.centre.x) <= arena.half.x and math.abs(p.z - arena.centre.z) <= arena.half.z
end

local WALL_M = 1 -- it is big: its middle keeps this far from the walls
local function clamp(arena: Arena, p: Vec): Vec
	local c, x, z = arena.centre, arena.half.x - WALL_M, arena.half.z - WALL_M
	return { x = math.clamp(p.x, c.x - x, c.x + x), y = p.y, z = math.clamp(p.z, c.z - z, c.z + z) }
end

local function mark(b: Brain, intent: Intent, move: any, pos: Vec, at: number)
	local blast: Blast = { pos = pos, radius = move.radius_m, damage = move.damage, at = at }
	table.insert(b.blasts, blast)
	table.insert(intent.marks, blast)
end

local function furthest(pos: Vec, players: { Target }): Target?
	local best: Target? = nil
	for _, p in players do
		if best == nil or dist(pos, p.pos) > dist(pos, best.pos) then
			best = p
		end
	end
	return best
end

local function pickTarget(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	players: { Target }
): Target?
	local nearest: Target?, current: Target? = nil, nil
	for _, p in players do
		if nearest == nil or dist(pos, p.pos) < dist(pos, nearest.pos) then
			nearest = p
		end
		if p.id == b.target then
			current = p
		end
	end
	if current and now < b.retargetAt then
		return current
	end
	b.retargetAt = now + r.boss_retarget_s
	return nearest
end

-- A move that makes sense now. The one that has waited longest goes first.
local function choose(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	senses: Senses,
	players: { Target }
): any?
	local best: any, bestAt = nil, math.huge
	for _, m in b.moves do
		local at = b.ready[m.move] or 0
		local fits = now >= at and senses.health <= m.health_share
		if fits and m.kind == "slam" then
			fits = false
			for _, p in players do
				fits = fits or dist(pos, p.pos) <= m.radius_m
			end
		elseif fits and m.kind == "blink" then
			local far = furthest(pos, players)
			fits = far ~= nil and dist(pos, far.pos) > r.boss_reach_m * 1.5
		elseif fits and m.kind == "summon" then
			fits = senses.minions + m.count <= r.boss_minions_max
		end
		if fits and at < bestAt then
			best, bestAt = m, at
		end
	end
	return best
end

local function begin(b: Brain, now: number, pos: Vec, players: { Target }, move: any, intent: Intent)
	local ends = now + move.cast_s
	local spot: Vec? = nil
	if move.kind == "slam" then
		mark(b, intent, move, pos, ends)
	elseif move.kind == "blink" then
		local far = furthest(pos, players)
		spot = if far then clamp(b.arena, far.pos) else pos
		mark(b, intent, move, spot :: Vec, ends)
	elseif move.kind == "rain" then
		b.waves = { move = move, left = move.count, at = now }
	end
	b.cast = { move = move, ends = ends, spot = spot }
	intent.casting = move
end

local function finish(b: Brain, r: { [string]: number }, now: number, pos: Vec, intent: Intent)
	local cast = b.cast
	if cast == nil then
		return
	end
	local move = cast.move
	local pace = if b.raging then r.boss_rage_every else 1
	b.cast = nil
	b.ready[move.move] = now + move.every_s * pace
	b.nextMove = now + r.boss_move_gap_s * pace
	if move.kind == "blink" then
		intent.blinkTo = cast.spot
	elseif move.kind == "ring" then
		intent.ring = move
	elseif move.kind == "summon" then
		local at, start = {}, b.rng:next() * math.pi * 2
		for i = 1, move.count do
			local a = start + i / move.count * math.pi * 2
			table.insert(
				at,
				clamp(b.arena, { x = pos.x + math.cos(a) * 4, y = pos.y, z = pos.z + math.sin(a) * 4 })
			)
		end
		intent.summon = { enemy = move.ref, at = at }
	end
end

function Boss.step(b: Brain, r: { [string]: number }, now: number, pos: Vec, senses: Senses): Intent
	local intent: Intent = {
		state = "asleep",
		moveTo = nil,
		stop = false,
		attack = nil,
		speedMult = 1,
		woke = false,
		raged = false,
		casting = nil,
		marks = {},
		blasts = {},
		blinkTo = nil,
		ring = nil,
		summon = nil,
		reset = false,
	}
	local inside: { Target } = {}
	for _, p in senses.players do
		if Boss.inside(b.arena, p.pos) then
			table.insert(inside, p)
		end
	end
	if #inside > 0 then
		b.lastPlayer = now
	end

	if not b.awake then
		intent.stop = true
		if #inside == 0 then
			return intent
		end
		b.awake = true
		b.firstBlow = now + r.boss_first_blow_s
		b.nextMove = b.firstBlow
		for _, m in b.moves do
			b.ready[m.move] = now + m.first_s
		end
		intent.woke = true
	elseif now - b.lastPlayer >= r.boss_reset_s then
		b.cast, b.waves, b.blasts, b.target = nil, nil, {}, nil
		if dist(pos, b.arena.centre) > 1.5 then
			intent.state, intent.moveTo = "return", b.arena.centre
			return intent
		end
		b.awake, b.raging = false, false
		intent.reset, intent.stop = true, true
		return intent
	end

	-- What was announced goes off, whatever it is doing by now.
	for i = #b.blasts, 1, -1 do
		if now >= b.blasts[i].at then
			table.insert(intent.blasts, table.remove(b.blasts, i) :: Blast)
		end
	end
	local waves = b.waves
	if waves and now >= waves.at then
		for _, p in inside do
			mark(b, intent, waves.move, p.pos, now + waves.move.cast_s)
		end
		waves.left -= 1
		waves.at = now + r.boss_wave_s
		if waves.left <= 0 then
			b.waves = nil
		end
	end

	if not b.raging and senses.health <= r.boss_rage_health then
		b.raging = true
		intent.raged = true
	end
	intent.speedMult = if b.raging then r.boss_rage_speed else 1

	local cast = b.cast
	if cast then
		if now >= cast.ends then
			finish(b, r, now, pos, intent)
		else
			intent.state, intent.stop = "cast", true
			return intent
		end
	elseif not senses.busy and now >= b.nextMove and #inside > 0 then
		local move = choose(b, r, now, pos, senses, inside)
		if move then
			begin(b, now, pos, inside, move, intent)
			intent.state, intent.stop = "cast", true
			return intent
		end
	end

	intent.state = "fight"
	local target = pickTarget(b, r, now, pos, inside)
	b.target = if target then target.id else nil
	if target == nil or intent.blinkTo then
		intent.stop = true
	elseif dist(pos, target.pos) <= r.boss_reach_m then
		intent.stop = true
		if not senses.busy and now >= b.firstBlow then
			intent.attack = target.id
		end
	else
		intent.moveTo = clamp(b.arena, target.pos)
	end
	return intent
end

return Boss
