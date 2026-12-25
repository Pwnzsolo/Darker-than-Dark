--!strict
-- The creatures of the Goblin Dungeon and the Crystal Depths (K-30, D-037). They all wander, listen and chase
-- like the Hollowed; each adds one habit of its own:
--   goblin  runs away once when badly hurt
--   gnoll   hunts in pairs: one comes from the front, the other circles behind
--   troll   heals when nobody has hurt it for a while
--   demon   charges in a straight line; a wall stuns it (the server checks the wall)
--   golem   stone front: weak from the sides and back
--   geode   a hard hit makes it burst into a ring of shards
-- Pure decision logic. Metres and seconds; directions are on the floor (y = 0).
local Hollowed = require("./Hollowed")

local Creature = {}

type Vec = Hollowed.Vec
type Noise = Hollowed.Noise
type Rules = { [string]: number }

-- `facing`: which way they look, any length, if known.
export type Target = { id: any, pos: Vec, facing: Vec? }

export type Kind = "plain" | "goblin" | "gnoll" | "troll" | "demon" | "golem" | "geode"

export type Brain = {
	kind: Kind,
	walker: Hollowed.Brain,
	circles: boolean, -- gnoll: the one that goes behind
	circleSince: number?,
	health: number?, -- share of full health at the last step
	lastHurt: number,
	fleeUntil: number?, -- goblin: set once
	nextSpecial: number,
	bursting: boolean, -- geode: a burst is due
}

export type Intent = {
	moveTo: Vec?,
	stop: boolean?,
	attack: any?,
	attackId: string?, -- only for special attacks: "demon_charge", "geode_burst"
	chargeTo: Vec?, -- with demon_charge: run here in its active time
	heal: number, -- health per second it regains now
	state: string,
}

-- `second`: every other gnoll of a pack circles.
function Creature.new(kind: Kind, home: Vec, seed: number?, second: boolean?): Brain
	return {
		kind = kind,
		walker = Hollowed.new(home, seed),
		circles = kind == "gnoll" and second == true,
		circleSince = nil,
		health = nil,
		lastHurt = -math.huge,
		fleeUntil = nil,
		nextSpecial = 0,
		bursting = false,
	}
end

local function unit(x: number, z: number): (number, number)
	local d = math.sqrt(x * x + z * z)
	if d < 1e-6 then
		return 1, 0
	end
	return x / d, z / d
end

-- What a golem's stone does to a hit from `from`: less damage from the front, more from elsewhere.
function Creature.stoneMult(r: Rules, facing: Vec, pos: Vec, from: Vec): number
	local fx, fz = unit(facing.x, facing.z)
	local tx, tz = unit(from.x - pos.x, from.z - pos.z)
	local front = fx * tx + fz * tz >= math.cos(math.rad(r.golem_front_deg / 2))
	return if front then r.golem_front_mult else r.golem_back_mult
end

-- The way a circling gnoll goes: past the target's side, then in from behind.
local function circle(r: Rules, pos: Vec, t: Target): Vec?
	local facing = t.facing
	if not facing then
		return nil
	end
	local fx, fz = unit(facing.x, facing.z)
	local dx, dz = pos.x - t.pos.x, pos.z - t.pos.z
	local ux, uz = unit(dx, dz)
	local ahead = ux * fx + uz * fz
	if ahead < -0.5 then
		return nil -- behind already: go in
	end
	-- the side it is on
	local side = if dx * -fz + dz * fx >= 0 then 1 else -1
	local back = if ahead < 0.3 then r.gnoll_side_m else 0 -- beside the target: now go round the back
	local out = if back > 0 then r.gnoll_side_m * 0.4 else r.gnoll_side_m
	return {
		x = t.pos.x + -fz * side * out - fx * back,
		y = t.pos.y,
		z = t.pos.z + fx * side * out - fz * back,
	}
end

-- `health`: share of full health now. `busy`: in the middle of an attack.
function Creature.step(
	b: Brain,
	r: Rules,
	now: number,
	pos: Vec,
	noises: { Noise },
	players: { Target },
	health: number,
	busy: boolean
): Intent
	local lost = math.max(0, (b.health or health) - health)
	b.health = health
	if lost > 0 then
		b.lastHurt = now
	end

	local plain = Hollowed.step(b.walker, r, now, pos, noises, players :: any)
	local intent: Intent = {
		moveTo = plain.moveTo,
		stop = plain.stop,
		attack = plain.attack,
		attackId = nil,
		chargeTo = nil,
		heal = 0,
		state = plain.state,
	}

	local target: Target? = nil
	if b.walker.state == "chase" then
		for _, p in players do
			if p.id == b.walker.target then
				target = p
			end
		end
	end

	if b.kind == "goblin" then
		if b.fleeUntil == nil and target and health < r.goblin_flee_health then
			b.fleeUntil = now + r.goblin_flee_s
		end
		if b.fleeUntil and now < b.fleeUntil then
			local from = if target then target.pos else b.walker.goal
			if from then
				local x, z = unit(pos.x - from.x, pos.z - from.z)
				intent.moveTo = { x = pos.x + x * 6, y = pos.y, z = pos.z + z * 6 }
			end
			intent.attack, intent.stop, intent.state = nil, false, "flee"
		end
	elseif b.kind == "gnoll" and b.circles then
		if target then
			b.circleSince = b.circleSince or now
			local way = circle(r, pos, target)
			if way and now - (b.circleSince :: number) < r.gnoll_flank_s then
				intent.moveTo, intent.attack, intent.stop, intent.state = way, nil, false, "circle"
			end
		else
			b.circleSince = nil
		end
	elseif b.kind == "troll" then
		if health > 0 and health < 1 and now - b.lastHurt >= r.troll_heal_after_s then
			intent.heal = r.troll_heal_per_s
		end
	elseif b.kind == "demon" then
		if target and not busy and now >= b.nextSpecial then
			local d = Hollowed.dist(pos, target.pos)
			if d >= r.demon_charge_min_m and d <= r.demon_charge_max_m then
				-- a little past where they stand now: stepping aside is the answer
				local x, z = unit(target.pos.x - pos.x, target.pos.z - pos.z)
				local run = d + 2
				intent.attack, intent.attackId = target.id, "demon_charge"
				intent.chargeTo = { x = pos.x + x * run, y = pos.y, z = pos.z + z * run }
				intent.moveTo, intent.stop = nil, true
				b.nextSpecial = now + r.demon_charge_every_s
			end
		end
	elseif b.kind == "geode" then
		if lost >= r.geode_hard_hit and now >= b.nextSpecial then
			b.bursting = true
		end
		if b.bursting and not busy and health > 0 then
			b.bursting = false
			b.nextSpecial = now + r.geode_burst_every_s
			intent.attack = b.walker.target or (players[1] and players[1].id)
			intent.attackId = if intent.attack then "geode_burst" else nil
			intent.moveTo, intent.stop = nil, true
		end
	end
	return intent
end

return Creature
