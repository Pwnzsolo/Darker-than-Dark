--!strict
-- Choir Sister behaviour (SPEC_ENEMIES_ABBEY, K-11): stands behind other undead and sings, which makes them
-- hit harder and heal. Steps back from light, runs to other undead when alone, and goes silent when
-- staggered. Pure decision logic in the same shape as the other brains. Metres and seconds.
local Hollowed = require("./Hollowed")
local Retreat = require("./Retreat")
local Wander = require("./Wander")

local ChoirSister = {}

type Vec = Hollowed.Vec
type Noise = Hollowed.Noise

-- `visible`: the server's sight check for her. `light`: brightness of what they carry, 0 or nil if dark.
export type Target = { id: any, pos: Vec, visible: boolean, light: number? }
export type Ally = { id: any, pos: Vec } -- living undead near her, not herself

export type State = "wander" | "sing" | "flee" | "search"

export type Brain = {
	state: State,
	wander: Wander.Wander,
	retreat: Retreat.Retreat,
	interval: number,
	goal: Vec?, -- where trouble was last sensed
	lastSense: number,
	silentUntil: number,
	nextAttack: number,
	nextDirge: number,
}

export type Intent = {
	moveTo: Vec?,
	stop: boolean,
	attack: any?, -- target id
	attackId: string?, -- "choir_spear" (a projectile) or "choir_dirge" (everyone within choir_dirge_m)
	sing: { any }?, -- ids of the undead under her song now: give each ChoirSister.songEffects
	state: string,
}

function ChoirSister.new(home: Vec, seed: number?, row: { attack_interval_s: number }): Brain
	return {
		state = "wander",
		wander = Wander.new(home, seed),
		retreat = Retreat.new(),
		interval = row.attack_interval_s,
		goal = nil,
		lastSense = -math.huge,
		silentUntil = -math.huge,
		nextAttack = 0,
		nextDirge = 0,
	}
end

-- What the song does, in the shape of Core/Abilities effects. It is short and given again every think,
-- so it fades when she stops.
function ChoirSister.songEffects(r: { [string]: number }): { any }
	local function effect(stat: string, value: number): any
		return {
			ability = "choir_song",
			when = "cast",
			target = "ally",
			kind = "buff",
			stat = stat,
			value = value,
			duration = r.choir_song_s,
			radius = r.choir_aura_m,
		}
	end
	return {
		effect("damage_dealt_pct", r.choir_song_damage_pct),
		effect("health_per_s", r.choir_song_regen),
	}
end

-- She was staggered, or something interrupted her: the song stops for a while. The server also stops
-- the attack she was winding up.
function ChoirSister.interrupted(b: Brain, r: { [string]: number }, now: number)
	b.silentUntil = now + r.choir_silence_s
end

-- A point on the far side of an ally from the threat.
local function behind(ally: Vec, threat: Vec, distance: number): Vec
	local dx, dz = ally.x - threat.x, ally.z - threat.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		return ally
	end
	return { x = ally.x + dx / d * distance, y = ally.y, z = ally.z + dz / d * distance }
end

function ChoirSister.step(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	noises: { Noise },
	players: { Target },
	allies: { Ally }
): Intent
	local intent: Intent =
		{ moveTo = nil, stop = false, attack = nil, attackId = nil, sing = nil, state = "wander" }

	-- 1. Senses.
	local threat: Target?, torch: Target? = nil, nil
	for _, p in players do
		local d = Hollowed.dist(pos, p.pos)
		if p.visible and d <= r.choir_sight_m then
			if threat == nil or d < Hollowed.dist(pos, threat.pos) then
				threat = p
			end
			if
				(p.light or 0) > 0
				and d <= r.choir_light_m
				and (torch == nil or d < Hollowed.dist(pos, torch.pos))
			then
				torch = p
			end
		end
	end
	if threat then
		b.goal, b.lastSense = threat.pos, now
	else
		for _, n in noises do
			if Hollowed.hears(r, pos, n, now) then
				b.goal, b.lastSense = n.pos, now
			end
		end
	end
	local alert = b.goal ~= nil and now - b.lastSense <= r.give_up_s
	if not alert then
		if b.state ~= "wander" then
			b.wander.nextMove = now
		end
		b.state, b.goal = "wander", nil
		intent.moveTo = Wander.step(b.wander, r, now)
		return intent
	end
	local danger = b.goal :: Vec

	-- 2. Sing for everyone in reach.
	local nearest: Ally? = nil
	local choir = {}
	for _, a in allies do
		local d = Hollowed.dist(pos, a.pos)
		if d <= r.choir_ally_m and (nearest == nil or d < Hollowed.dist(pos, nearest.pos)) then
			nearest = a
		end
		if d <= r.choir_aura_m then
			table.insert(choir, a.id)
		end
	end
	if #choir > 0 and now >= b.silentUntil then
		intent.sing = choir
	end

	-- 3. Where to stand: away from light first, then behind the others.
	local cornered = false
	if torch then
		intent.moveTo = Retreat.step(b.retreat, r, now, pos, torch.pos)
		cornered = intent.moveTo == nil
		b.state = "flee"
	elseif nearest then
		local spot = behind(nearest.pos, danger, r.choir_behind_m)
		if Hollowed.dist(pos, spot) > 1.5 then
			intent.moveTo = spot
		end
		b.state = if #choir > 0 then (if threat then "sing" else "search") else "flee"
	elseif threat then
		intent.moveTo = Retreat.step(b.retreat, r, now, pos, threat.pos)
		cornered = intent.moveTo == nil
		b.state = "flee"
	else
		b.state = "search" -- alone, and only heard something: stay still and listen
	end

	-- 4. Attack from there, but not while she has the chance to run.
	if threat and now >= b.nextAttack and now >= b.silentUntil and (b.state == "sing" or cornered) then
		local d = Hollowed.dist(pos, threat.pos)
		if d <= r.choir_dirge_m and now >= b.nextDirge then
			intent.attack, intent.attackId = threat.id, "choir_dirge"
			b.nextDirge = now + r.choir_dirge_every_s
		elseif d <= r.choir_spear_m then
			intent.attack, intent.attackId = threat.id, "choir_spear"
		end
		if intent.attack then
			b.nextAttack = now + b.interval
			intent.moveTo = nil
		end
	end
	intent.stop = intent.moveTo == nil
	intent.state = b.state
	return intent
end

return ChoirSister
