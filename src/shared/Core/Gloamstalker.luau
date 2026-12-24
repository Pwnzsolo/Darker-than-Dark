--!strict
-- Gloamstalker behaviour (SPEC_ENEMIES_ABBEY, K-11): can't be seen in darkness, follows players and strikes
-- the one who is alone, from behind, then slips away. Light shows it and slows it. Pure decision logic in
-- the same shape as the other brains. Metres and seconds.
--
--   wander --senses a player--> stalk --alone, or patience runs out--> strike --done or failed--> retreat
--      ^                          ^                                                                |
--      +------- gives up ---------+----------------------------------------------------------------+
local Hollowed = require("./Hollowed")
local Retreat = require("./Retreat")
local Wander = require("./Wander")

local Gloamstalker = {}

type Vec = Hollowed.Vec
type Noise = Hollowed.Noise

-- `visible`: the server's sight check for it (walls only: it sees in the dark). `light`: brightness of
-- what they carry. `facing`: which way they look, any length, if known.
export type Target = { id: any, pos: Vec, visible: boolean, light: number?, facing: Vec? }

export type State = "wander" | "stalk" | "strike" | "retreat"

export type Brain = {
	state: State,
	wander: Wander.Wander,
	retreat: Retreat.Retreat,
	interval: number,
	goal: Vec?,
	target: any?,
	lastSense: number,
	since: number, -- when the state began
	nextAttack: number,
	hits: number, -- attacks in this strike
	revealedUntil: number,
}

export type Intent = {
	moveTo: Vec?,
	stop: boolean,
	attack: any?,
	attackId: string?, -- "gloam_pounce" or "gloam_rake"
	hidden: boolean, -- can't be seen; a faint shimmer within 3 m
	speedMult: number,
	state: string,
}

function Gloamstalker.new(home: Vec, seed: number?, row: { attack_interval_s: number }): Brain
	return {
		state = "wander",
		wander = Wander.new(home, seed),
		retreat = Retreat.new(),
		interval = row.attack_interval_s,
		goal = nil,
		target = nil,
		lastSense = -math.huge,
		since = 0,
		nextAttack = 0,
		hits = 0,
		revealedUntil = -math.huge,
	}
end

local function enter(b: Brain, state: State, now: number)
	b.state, b.since = state, now
end

-- Metres to the nearest other player: how alone someone is.
local function alone(p: Target, players: { Target }): number
	local best = math.huge
	for _, q in players do
		if q.id ~= p.id then
			best = math.min(best, Hollowed.dist(p.pos, q.pos))
		end
	end
	return best
end

local function isLit(p: Target): boolean
	return (p.light or 0) > 0
end

-- The best prey in sight: dark before lit, then the most alone, then the nearest.
local function pickPrey(r: { [string]: number }, pos: Vec, players: { Target }): Target?
	local best: Target? = nil
	for _, p in players do
		if p.visible and Hollowed.dist(pos, p.pos) <= r.gloam_sight_m then
			if best == nil then
				best = p
			elseif isLit(p) ~= isLit(best) then
				best = if isLit(p) then best else p
			else
				local a, c = alone(p, players), alone(best, players)
				if a > c or (a == c and Hollowed.dist(pos, p.pos) < Hollowed.dist(pos, best.pos)) then
					best = p
				end
			end
		end
	end
	return best
end

-- Where to wait: behind the prey's back, or on the line between them if the server doesn't know
-- where they look.
local function stalkSpot(r: { [string]: number }, pos: Vec, prey: Target): Vec
	local fx, fz = prey.pos.x - pos.x, prey.pos.z - pos.z
	local facing = prey.facing
	if facing and (facing.x ~= 0 or facing.z ~= 0) then
		fx, fz = facing.x, facing.z
	end
	local d = math.sqrt(fx * fx + fz * fz)
	if d < 1e-3 then
		fx, fz, d = 1, 0, 1
	end
	return {
		x = prey.pos.x - fx / d * r.gloam_stalk_m,
		y = prey.pos.y,
		z = prey.pos.z - fz / d * r.gloam_stalk_m,
	}
end

-- `lit`: is the spot it stands on lit (a fixture or someone's torch)?
function Gloamstalker.step(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	noises: { Noise },
	players: { Target },
	lit: boolean
): Intent
	local intent: Intent = {
		moveTo = nil,
		stop = false,
		attack = nil,
		attackId = nil,
		hidden = false,
		speedMult = if lit then r.gloam_lit_speed else 1,
		state = "wander",
	}

	-- 1. Senses. It keeps its prey during a strike, and may change its mind while stalking.
	local prey: Target? = nil
	if b.state == "strike" then
		for _, p in players do
			if p.id == b.target and p.visible then
				prey = p
			end
		end
	else
		prey = pickPrey(r, pos, players)
	end
	if prey then
		b.target, b.goal, b.lastSense = prey.id, prey.pos, now
		if b.state == "wander" then
			enter(b, "stalk", now)
		end
	else
		for _, n in noises do
			if Hollowed.hears(r, pos, n, now) then
				b.goal, b.lastSense = n.pos, now
				if b.state == "wander" then
					enter(b, "stalk", now)
				end
			end
		end
		if b.state ~= "wander" and now - b.lastSense > r.give_up_s then
			enter(b, "wander", now)
			b.goal, b.target = nil, nil
			b.wander.nextMove = now
		end
	end

	-- 2. Changes of state.
	if b.state == "stalk" and prey then
		local ready = not isLit(prey) and not lit and alone(prey, players) >= r.gloam_alone_m
		if ready or now - b.since >= r.gloam_patience_s then
			enter(b, "strike", now)
			b.hits = 0
		end
	elseif b.state == "strike" then
		local over = b.hits > r.gloam_rakes or now - b.since > r.gloam_strike_s
		if (over and now >= b.nextAttack) or prey == nil then
			enter(b, "retreat", now)
		end
	elseif b.state == "retreat" and now - b.since >= r.gloam_retreat_s then
		enter(b, "stalk", now)
	end

	-- 3. Act.
	if b.state == "wander" then
		intent.moveTo = Wander.step(b.wander, r, now)
	elseif b.state == "strike" and prey then
		local d = Hollowed.dist(pos, prey.pos)
		local reach = if b.hits == 0 then r.gloam_pounce_m else r.lunge_range_m
		if d <= reach and now >= b.nextAttack and b.hits <= r.gloam_rakes then
			intent.attack, intent.attackId = prey.id, if b.hits == 0 then "gloam_pounce" else "gloam_rake"
			b.hits += 1
			b.nextAttack = now + b.interval
			b.revealedUntil = now + r.gloam_reveal_s
		elseif d > r.keep_distance_m then
			local k = (d - r.keep_distance_m) / d
			intent.moveTo = {
				x = pos.x + (prey.pos.x - pos.x) * k,
				y = prey.pos.y,
				z = pos.z + (prey.pos.z - pos.z) * k,
			}
		end
	elseif b.state == "retreat" then
		if b.goal then
			intent.moveTo = Retreat.step(b.retreat, r, now, pos, b.goal)
		end
		-- cornered: claw at whoever is right there
		if intent.moveTo == nil and prey and now >= b.nextAttack then
			if Hollowed.dist(pos, prey.pos) <= r.lunge_range_m then
				intent.attack, intent.attackId = prey.id, "gloam_rake"
				b.nextAttack = now + b.interval
				b.revealedUntil = now + r.gloam_reveal_s
			end
		end
	elseif prey then
		local spot = stalkSpot(r, pos, prey)
		if Hollowed.dist(pos, spot) > 1.5 then
			intent.moveTo = spot
		end
	else
		intent.moveTo = b.goal -- only heard something: go and look
	end
	intent.stop = intent.moveTo == nil
	intent.hidden = not lit and now >= b.revealedUntil
	intent.state = b.state
	return intent
end

return Gloamstalker
