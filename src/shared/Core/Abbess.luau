--!strict
-- The Abbess Below, boss of layer 3 (SPEC_ENEMIES_ABBEY, K-19): a fight about light.
-- Pure decision logic in the same shape as the other monster brains. Positions are metres, times are
-- seconds. Numbers are the abbess_ rows of ai_rules.csv.
--
--   asleep --player in the arena--> phase 1 --60%--> phase 2 --25%--> phase 3
--      ^                                                                 |
--      +------------------ arena empty for a while: reset ---------------+
--
--   Phase 1: sweeps and slams, and calls Hollowed.
--   Phase 2: puts the braziers out, can't be seen in the dark, and hunts the brightest light. Relighting a
--            brazier stuns her and breaks whatever she was casting.
--   Phase 3: the Murk floods the arena and she gets faster. No more hiding, no more Hollowed.
--
-- Phases go one at a time, each with its warning, however fast she loses health.
local Hollowed = require("./Hollowed")
local Rng = require("./Rng")

local Abbess = {}

type Vec = Hollowed.Vec

-- Living players in or near the arena. `light`: brightness of what they carry, 0 or nil when dark.
export type Target = { id: any, pos: Vec, light: number? }
export type Brazier = { id: any, pos: Vec, lit: boolean }

export type Senses = {
	health: number, -- share left, 0 to 1
	players: { Target },
	braziers: { Brazier },
	minions: number, -- how many of the Hollowed she called are alive
}

export type Cast = { kind: string, ends: number } -- "summon" | "extinguish" | "surge"

export type Brain = {
	home: Vec,
	interval: number, -- seconds between attacks
	rng: Rng.Rng,
	awake: boolean,
	phase: number, -- 1 to 3
	cast: Cast?,
	target: any?,
	retargetAt: number,
	lastPlayer: number, -- when someone was last in the arena
	nextAttack: number,
	attacks: number,
	nextSummon: number,
	nextExtinguish: number,
	dark: { [any]: boolean }, -- braziers last seen unlit
	stunnedUntil: number,
	revealedUntil: number,
}

export type Intent = {
	state: string, -- "asleep" | "fight" | "cast" | "stunned" | "return"
	moveTo: Vec?,
	stop: boolean, -- stand still: cancel the last move
	attack: any?, -- target id
	attackId: string?, -- attacks.csv id, set with `attack`
	speedMult: number,
	hidden: boolean, -- nobody can see her now
	murk: boolean, -- the arena is flooded: abbess_murk_per_s to everyone in it
	-- the rest is set for one step only, when it happens
	woke: boolean,
	phase: number?, -- a new phase begins
	bell: boolean, -- make a noise of abbess_bell_m
	casting: Cast?, -- a warning starts: show it until `ends`
	broken: boolean, -- she was stunned: stop her animation, attack and warning
	snuff: { any }?, -- braziers that go out now
	summon: { Vec }?, -- a Hollowed rises at each point
	reset: boolean, -- the fight starts over: full health, braziers lit, her Hollowed gone
}

-- `row` is the enemies.csv row. `home` is the middle of the arena.
function Abbess.new(home: Vec, seed: number?, row: { attack_interval_s: number }): Brain
	return {
		home = home,
		interval = row.attack_interval_s,
		rng = Rng.new(seed or 1),
		awake = false,
		phase = 1,
		cast = nil,
		target = nil,
		retargetAt = 0,
		lastPlayer = 0,
		nextAttack = 0,
		attacks = 0,
		nextSummon = 0,
		nextExtinguish = 0,
		dark = {},
		stunnedUntil = -math.huge,
		revealedUntil = -math.huge,
	}
end

local dist = Hollowed.dist

-- Who to go for: in phase 2 the brightest light, otherwise whoever she is on, changing to the nearest
-- now and then. In phase 2 with no lights at all she finds the nearest by sound.
local function pickTarget(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	players: { Target }
): Target?
	local nearest: Target?, brightest: Target?, current: Target? = nil, nil, nil
	for _, p in players do
		local d, light = dist(pos, p.pos), p.light or 0
		if nearest == nil or d < dist(pos, nearest.pos) then
			nearest = p
		end
		if light > 0 then
			local best = if brightest then brightest.light or 0 else 0
			if light > best or (brightest and light == best and d < dist(pos, brightest.pos)) then
				brightest = p
			end
		end
		if p.id == b.target then
			current = p
		end
	end
	if b.phase == 2 and brightest then
		b.retargetAt = now -- when the light goes out she looks around at once
		return brightest
	end
	if current and now < b.retargetAt then
		return current
	end
	b.retargetAt = now + r.abbess_retarget_s
	return nearest
end

-- Is she standing in light?
local function lit(r: { [string]: number }, pos: Vec, players: { Target }, braziers: { Brazier }): boolean
	for _, z in braziers do
		if z.lit and dist(pos, z.pos) <= r.abbess_brazier_light_m then
			return true
		end
	end
	for _, p in players do
		if (p.light or 0) > 0 and dist(pos, p.pos) <= r.abbess_torch_light_m then
			return true
		end
	end
	return false
end

-- Walk towards a point, stopping `keep` short of it and never leaving the arena.
local function approach(b: Brain, r: { [string]: number }, pos: Vec, goal: Vec, keep: number): Vec?
	local d = dist(pos, goal)
	if d <= keep then
		return nil
	end
	local k = (d - keep) / d
	local x, z = pos.x + (goal.x - pos.x) * k, pos.z + (goal.z - pos.z) * k
	local dx, dz = x - b.home.x, z - b.home.z
	local out = math.sqrt(dx * dx + dz * dz) / r.abbess_arena_m
	if out > 1 then
		x, z = b.home.x + dx / out, b.home.z + dz / out
	end
	return { x = x, y = goal.y, z = z }
end

local function startCast(b: Brain, r: { [string]: number }, now: number, intent: Intent, kind: string)
	local cast = { kind = kind, ends = now + r["abbess_" .. kind .. "_cast_s"] }
	b.cast = cast
	intent.casting = cast
	intent.bell = true
end

-- Points spread evenly on a circle around the altar, turned a random way each time.
local function risePoints(b: Brain, r: { [string]: number }, count: number): { Vec }
	local out = {}
	local start = b.rng:next() * math.pi * 2
	for i = 1, count do
		local a = start + i / count * math.pi * 2
		local d = r.abbess_arena_m * 0.7
		table.insert(out, { x = b.home.x + math.cos(a) * d, y = b.home.y, z = b.home.z + math.sin(a) * d })
	end
	return out
end

local function finishCast(b: Brain, r: { [string]: number }, now: number, senses: Senses, intent: Intent)
	local kind = (b.cast :: Cast).kind
	b.cast = nil
	if kind == "summon" then
		local count = math.min(r.abbess_summon_count, r.abbess_summon_max - senses.minions)
		if count > 0 then
			intent.summon = risePoints(b, r, count)
		end
		b.nextSummon = now + r.abbess_summon_s
	elseif kind == "extinguish" then
		local out = {}
		for _, z in senses.braziers do
			if z.lit then
				table.insert(out, z.id)
			end
		end
		intent.snuff = out
		b.nextExtinguish = now + r.abbess_extinguish_s
		if b.phase == 1 then
			b.phase = 2
			intent.phase = 2
		end
	else
		b.phase = 3
		intent.phase = 3
	end
end

-- What to cast now, if anything. A new phase goes before everything else.
local function chooseCast(b: Brain, r: { [string]: number }, now: number, senses: Senses): string?
	if b.phase == 1 and senses.health <= r.abbess_phase2_health then
		return "extinguish"
	elseif b.phase == 2 and senses.health <= r.abbess_phase3_health then
		return "surge"
	elseif b.phase == 1 and now >= b.nextSummon and senses.minions < r.abbess_summon_max then
		return "summon"
	elseif b.phase == 2 and now >= b.nextExtinguish then
		local burning = 0
		for _, z in senses.braziers do
			burning += if z.lit then 1 else 0
		end
		return if burning >= r.abbess_extinguish_lit then "extinguish" else nil
	end
	return nil
end

function Abbess.step(b: Brain, r: { [string]: number }, now: number, pos: Vec, senses: Senses): Intent
	local intent: Intent = {
		state = "asleep",
		moveTo = nil,
		stop = false,
		attack = nil,
		attackId = nil,
		speedMult = 1,
		hidden = false,
		murk = false,
		woke = false,
		phase = nil,
		bell = false,
		casting = nil,
		broken = false,
		snuff = nil,
		summon = nil,
		reset = false,
	}

	-- 1. Who is in the arena? Players outside don't exist for her, so shooting from the door only gets
	-- the fight reset.
	local inside: { Target } = {}
	for _, p in senses.players do
		if dist(b.home, p.pos) <= r.abbess_arena_m then
			table.insert(inside, p)
		end
	end
	if #inside > 0 then
		b.lastPlayer = now
	end

	if not b.awake then
		if #inside == 0 then
			intent.stop = true
			return intent
		end
		b.awake = true
		b.nextSummon = now + r.abbess_summon_first_s
		b.nextAttack = now + b.interval
		intent.woke, intent.bell, intent.phase = true, true, 1
	elseif now - b.lastPlayer >= r.abbess_reset_s then
		b.cast = nil
		if dist(pos, b.home) > 1 then
			intent.state, intent.moveTo = "return", b.home
			return intent
		end
		local fresh = Abbess.new(b.home, nil, { attack_interval_s = b.interval })
		fresh.rng = b.rng
		for k, v in fresh :: any do
			(b :: any)[k] = v
		end
		b.target = nil -- nil fields aren't in `fresh`
		intent.reset, intent.stop = true, true
		return intent
	end

	-- 2. Light hurts: in phase 2, a dark brazier that burns again stuns her.
	for _, z in senses.braziers do
		if not z.lit then
			b.dark[z.id] = true
		elseif b.dark[z.id] then
			b.dark[z.id] = nil
			if b.phase == 2 then
				b.stunnedUntil = now + r.abbess_stun_s
				intent.broken = true
			end
		end
	end
	if intent.broken and b.cast then
		if (b.cast :: Cast).kind == "extinguish" then
			b.nextExtinguish = now + r.abbess_extinguish_s / 2
		end
		b.cast = nil -- a broken surge starts again right after the stun
	end
	if now < b.stunnedUntil then
		intent.state, intent.stop = "stunned", true
		return intent
	end

	-- 3. Casting: stand still until the warning is over.
	local cast = b.cast
	if cast and now >= cast.ends then
		finishCast(b, r, now, senses, intent)
	elseif cast == nil then
		local kind = chooseCast(b, r, now, senses)
		if kind then
			startCast(b, r, now, intent, kind)
		end
	end
	intent.murk = b.phase == 3
	intent.speedMult = if b.phase == 3 then r.abbess_surge_speed else 1
	if b.cast then
		intent.state, intent.stop = "cast", true
		return intent
	end

	-- 4. Fight.
	intent.state = "fight"
	local target = pickTarget(b, r, now, pos, inside)
	if target == nil then
		intent.stop = true
		b.target = nil
	else
		b.target = target.id
		local d = dist(pos, target.pos)
		if now >= b.nextAttack then
			local slam = (b.attacks + 1) % r.abbess_slam_every == 0
			if d <= (if slam then r.abbess_slam_range_m else r.abbess_sweep_range_m) then
				b.attacks += 1
				b.nextAttack = now + b.interval
				b.revealedUntil = now + r.abbess_reveal_s
				intent.attack, intent.attackId = target.id, if slam then "abbess_slam" else "abbess_sweep"
			end
		end
		if intent.attack then
			intent.stop = true
		else
			intent.moveTo = approach(b, r, pos, target.pos, r.keep_distance_m)
			intent.stop = intent.moveTo == nil
		end
	end
	intent.hidden = b.phase == 2 and now >= b.revealedUntil and not lit(r, pos, inside, senses.braziers)
	return intent
end

return Abbess
