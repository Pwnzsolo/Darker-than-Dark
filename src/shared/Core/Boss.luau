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
-- and since D-070 the ones that make each fight its own:
--   rush    dives or charges along a lane to the wall, once or several times; one that hits nobody can daze it
--   wave    a ring that runs out over the floor   beam    a beam that sweeps round (BossHazard has both shapes)
--   mirror  it hides among copies of itself       toss    throws monsters at people
--   shell   crystals shield it until they are broken
-- While it is dazed or its shell is broken it is exposed: it does nothing and takes more damage.
local BossHazard = require("./BossHazard")
local Hollowed = require("./Hollowed")
local Rng = require("./Rng")

local Boss = {}

type Vec = Hollowed.Vec

export type Arena = { centre: Vec, half: Vec } -- the floor of its hall
export type Target = { id: any, pos: Vec }
export type Blast = { -- hits whoever is in it at `at`
	pos: Vec,
	radius: number,
	damage: number,
	at: number,
	knock: number, -- seconds it fells people for
	linger: number, -- seconds a burning pool stays
	drop: string?, -- the monster that lands here
}
export type Lane = { from: Vec, to: Vec, radius: number, at: number }

export type Senses = {
	health: number, -- share left, 0 to 1
	players: { Target },
	minions: number, -- how many of the monsters it called are alive
	busy: boolean, -- in the middle of a blow, or reeling
	struck: boolean?, -- its last rush hit somebody
	copies: number?, -- false ones of it still standing
	hearts: number?, -- crystals that feed its shell still standing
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
	cast: { move: any, ends: number, spot: Vec?, from: number, to: number }?,
	waves: { move: any, left: number, at: number }?, -- a rain that is still falling
	blasts: { Blast }, -- shown, but not gone off yet
	rush: { move: any, left: number, ends: number }?, -- on its way down a lane
	mirror: { move: any, ends: number, since: number, health: number }?,
	shell: { move: any, ends: number, since: number }?,
	beam: { ends: number }?,
	exposedUntil: number,
}

export type Intent = {
	state: string, -- "asleep" | "fight" | "cast" | "return" | "rush" | "mirror" | "beam" | "exposed"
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
	lane: Lane?, -- show this lane
	rush: { move: any, from: Vec, to: Vec }?, -- it sets off now
	wave: any?, -- its ring starts now: the move
	aim: { move: any, from: number, to: number }?, -- a beam is coming: its first and last angle
	beam: { move: any, from: number, to: number }?, -- and now it is there
	mirror: { move: any, at: { Vec } }?, -- its copies appear here
	unmask: string?, -- the masquerade is over: "found" | "missed"
	shell: { move: any, at: { Vec } }?, -- its crystals grow here
	shellEnds: string?, -- "broken" | "faded"
	exposed: number?, -- it is helpless for this many seconds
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
		rush = nil,
		mirror = nil,
		shell = nil,
		beam = nil,
		exposedUntil = 0,
	}
end

local dist = Hollowed.dist

function Boss.inside(arena: Arena, p: Vec): boolean
	return math.abs(p.x - arena.centre.x) <= arena.half.x and math.abs(p.z - arena.centre.z) <= arena.half.z
end

local WALL_M = 1 -- it is big: its middle keeps this far from the walls
local SETTLE_S = 1 -- its crystals and copies need a moment to appear before it can miss them
local NEXT_LANE = 0.85 -- the later lanes of a rush warn for this share of the first
local function clamp(arena: Arena, p: Vec): Vec
	local c, x, z = arena.centre, arena.half.x - WALL_M, arena.half.z - WALL_M
	return { x = math.clamp(p.x, c.x - x, c.x + x), y = p.y, z = math.clamp(p.z, c.z - z, c.z + z) }
end

local function circle(b: Brain, move: any, pos: Vec, at: number): Blast
	local blast: Blast = {
		pos = pos,
		radius = move.radius_m,
		damage = move.damage,
		at = at,
		knock = move.knock_s,
		linger = if move.kind == "rain" then move.time_s else 0,
		drop = if move.kind == "toss" then move.ref else nil,
	}
	table.insert(b.blasts, blast)
	return blast
end

local function mark(b: Brain, intent: Intent, move: any, pos: Vec, at: number)
	table.insert(intent.marks, circle(b, move, pos, at))
end

-- A false one was broken, or nobody found the real one in time: where it stood goes off a moment later. Returns the circle to show.
function Boss.copyBroken(b: Brain, pos: Vec, now: number): Blast?
	for _, move in b.moves do
		if move.kind == "mirror" then
			return circle(b, move, pos, now + move.cast_s)
		end
	end
	return nil
end

-- How much of a blow it takes: `players` have been in this fight lately.
function Boss.takenMult(b: Brain, r: { [string]: number }, now: number, players: number): number
	return BossHazard.partyMult(players, r.boss_party_health)
		* (if now < b.exposedUntil then r.boss_exposed_mult elseif b.shell then r.boss_shell_mult else 1)
end

-- How many crystals: one more than there are players, so nobody has to do it all and nobody stands idle.
function Boss.hearts(move: any, players: number): number
	return math.clamp(players + 1, 2, move.count)
end

-- Evenly round the middle of its hall, starting anywhere.
local function spots(b: Brain, r: { [string]: number }, n: number): { Vec }
	local out, start = {}, b.rng:next() * math.pi * 2
	local c = b.arena.centre
	local d = math.min(r.boss_heart_apart_m, b.arena.half.x * 0.7, b.arena.half.z * 0.7)
	for i = 1, n do
		local a = start + i / n * math.pi * 2
		table.insert(out, clamp(b.arena, { x = c.x + math.cos(a) * d, y = c.y, z = c.z + math.sin(a) * d }))
	end
	return out
end

local function expose(b: Brain, now: number, seconds: number, intent: Intent)
	if seconds > 0 then
		b.exposedUntil = now + seconds
		b.nextMove = math.max(b.nextMove, b.exposedUntil + 0.8)
		intent.exposed = seconds
	end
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
		elseif fits and (m.kind == "wave" or m.kind == "beam") then
			fits = false
			for _, p in players do
				fits = fits or dist(pos, p.pos) <= (if m.kind == "wave" then m.radius_m else r.boss_beam_m)
			end
		elseif fits and (m.kind == "mirror" or m.kind == "shell") then
			fits = b.shell == nil
		elseif fits and (m.kind == "summon" or m.kind == "toss") then
			fits = senses.minions + m.count <= r.boss_minions_max
		end
		if fits and at < bestAt then
			best, bestAt = m, at
		end
	end
	return best
end

-- The next lane of a rush: at whoever is furthest first, then at whoever is nearest to where it ended up.
local function aimLane(
	b: Brain,
	pos: Vec,
	players: { Target },
	move: any,
	at: number,
	first: boolean,
	intent: Intent
)
	local target = furthest(pos, players)
	if not first then
		for _, p in players do
			if target == nil or dist(pos, p.pos) < dist(pos, target.pos) then
				target = p
			end
		end
	end
	local a = b.arena
	local to = BossHazard.lane(
		pos,
		if target then target.pos else a.centre,
		a.centre,
		a.half.x - WALL_M,
		a.half.z - WALL_M
	)
	intent.lane = { from = pos, to = to, radius = move.radius_m, at = at }
	return to
end

local function begin(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	players: { Target },
	move: any,
	intent: Intent
)
	local ends = now + move.cast_s
	local spot: Vec? = nil
	local from, to = 0, 0
	if move.kind == "rush" then
		spot = aimLane(b, pos, players, move, ends, true, intent)
	elseif move.kind == "beam" then
		local target = pickTarget(b, r, now, pos, players)
		local at = if target then target.pos else b.arena.centre
		local side = if b.rng:next() < 0.5 then 1 else -1
		from = math.atan2(at.z - pos.z, at.x - pos.x) - side * math.rad(r.boss_beam_lead_deg)
		to = from + side * math.rad(r.boss_beam_sweep_deg)
		intent.aim = { move = move, from = from, to = to }
	elseif move.kind == "toss" then
		for i = 1, math.min(move.count, #players) do
			mark(b, intent, move, clamp(b.arena, players[i].pos), ends)
		end
		if #players < move.count then -- the rest land beside them
			for i = #players + 1, move.count do
				local a = b.rng:next() * math.pi * 2
				local p = players[1].pos
				mark(
					b,
					intent,
					move,
					clamp(b.arena, { x = p.x + math.cos(a) * 5, y = p.y, z = p.z + math.sin(a) * 5 }),
					ends + 0.3 * i
				)
			end
		end
	elseif move.kind == "slam" then
		mark(b, intent, move, pos, ends)
	elseif move.kind == "blink" then
		local far = furthest(pos, players)
		spot = if far then clamp(b.arena, far.pos) else pos
		mark(b, intent, move, spot :: Vec, ends)
	elseif move.kind == "rain" then
		b.waves = { move = move, left = move.count, at = now }
	end
	b.cast = { move = move, ends = ends, spot = spot, from = from, to = to }
	intent.casting = move
end

local function finish(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	players: number,
	health: number,
	intent: Intent
)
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
	elseif move.kind == "rush" then
		local going = b.rush
		b.rush = {
			move = move,
			left = (if going then going.left else move.count) - 1,
			ends = now + move.time_s,
		}
		b.nextMove += move.time_s
		intent.rush = { move = move, from = pos, to = cast.spot :: Vec }
	elseif move.kind == "wave" then
		intent.wave = move
	elseif move.kind == "beam" then
		b.beam = { ends = now + move.time_s }
		b.nextMove += move.time_s
		intent.beam = { move = move, from = cast.from, to = cast.to }
	elseif move.kind == "mirror" then
		local at = spots(b, r, move.count + 1)
		intent.blinkTo = table.remove(at, b.rng:int(1, #at))
		intent.mirror = { move = move, at = at }
		b.mirror = { move = move, ends = now + move.time_s, since = now, health = health }
	elseif move.kind == "shell" then
		intent.shell = { move = move, at = spots(b, r, Boss.hearts(move, players)) }
		b.shell = { move = move, ends = now + move.time_s, since = now }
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
		lane = nil,
		rush = nil,
		wave = nil,
		aim = nil,
		beam = nil,
		mirror = nil,
		unmask = nil,
		shell = nil,
		shellEnds = nil,
		exposed = nil,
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
		b.rush, b.mirror, b.shell, b.beam, b.exposedUntil = nil, nil, nil, nil, 0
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

	-- the shell stands on its own: it goes on fighting behind it
	local shell = b.shell
	if shell then
		local broken = now - shell.since > SETTLE_S and (senses.hearts or 0) == 0
		if broken or now >= shell.ends then
			b.shell = nil
			intent.shellEnds = if broken then "broken" else "faded"
			b.ready[shell.move.move] = now + shell.move.every_s
			if broken then
				b.cast, b.waves, b.rush, b.beam = nil, nil, nil, nil -- it breaks off whatever it was doing
				expose(b, now, shell.move.expose_s, intent)
			end
		end
	end

	-- hidden among its copies: it waits to be found
	local mirror = b.mirror
	if mirror then
		local found = senses.health < mirror.health - 1e-6
			or (now - mirror.since > SETTLE_S and (senses.copies or 0) == 0)
		if found or now >= mirror.ends then
			b.mirror = nil
			b.ready[mirror.move.move] = now + mirror.move.every_s
			b.nextMove = math.max(b.nextMove, now + 1)
			intent.unmask = if found then "found" else "missed"
			if found then
				expose(b, now, mirror.move.expose_s, intent)
			end
		else
			mirror.health = math.max(mirror.health, senses.health)
			intent.state, intent.stop = "mirror", true
			return intent
		end
	end

	if now < b.exposedUntil then
		intent.state, intent.stop = "exposed", true
		return intent
	end

	if b.beam then
		if now < b.beam.ends then
			intent.state, intent.stop = "beam", true
			return intent
		end
		b.beam = nil
	end

	local rush = b.rush
	if rush and b.cast == nil then
		if now < rush.ends then
			intent.state, intent.stop = "rush", true
			return intent
		elseif rush.left > 0 and #inside > 0 then
			-- a shorter warning than the first, but still enough to step out of the lane
			local ends = now + rush.move.cast_s * NEXT_LANE
			local to = aimLane(b, pos, inside, rush.move, ends, false, intent)
			b.cast = { move = rush.move, ends = ends, spot = to, from = 0, to = 0 }
			intent.state, intent.stop = "cast", true
			return intent
		end
		b.rush = nil
		if not senses.struck and rush.move.expose_s > 0 then
			expose(b, now, rush.move.expose_s, intent)
			intent.state, intent.stop = "exposed", true
			return intent
		end
	end

	local cast = b.cast
	if cast then
		if now >= cast.ends then
			finish(b, r, now, pos, #inside, senses.health, intent)
		else
			intent.state, intent.stop = "cast", true
			return intent
		end
	elseif not senses.busy and now >= b.nextMove and #inside > 0 then
		local move = choose(b, r, now, pos, senses, inside)
		if move then
			begin(b, r, now, pos, inside, move, intent)
			intent.state, intent.stop = "cast", true
			return intent
		end
	end

	intent.state = "fight"
	local target = pickTarget(b, r, now, pos, inside)
	b.target = if target then target.id else nil
	if target == nil or intent.blinkTo or b.rush or b.beam or b.mirror then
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
