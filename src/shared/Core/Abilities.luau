--!strict
-- Class ability rules (K-3, SPEC_CLASSES). Pure: no Roblox services. The server owns one Caster per
-- player next to their Combat.Fighter, calls Abilities.start from input and Abilities.update every step,
-- and carries out the events that come back (spawn a projectile, light a torch, hurt whoever it hits).
-- What each ability does is data: Data/Classes/effects.csv.
-- Times are in milliseconds on the server clock, as in Core/Combat; CSV durations are in seconds.
--
-- Costs come out of the Fighter's stamina, which holds the class's own resource (a Mage's Resonance, a
-- Rogue's Focus). Ammo stays in the inventory: the caller says how much there is and spends it when the
-- release event arrives. An ultimate costs charge instead, which only this module holds.
local Combat = require("./Combat")

local Abilities = {}

type Fighter = Combat.Fighter

export type Rules = {
	p: { [string]: number },
	combat: Combat.Rules,
	abilities: { [string]: any },
	effects: { [string]: { any } }, -- by ability id, in CSV order
	perks: { [string]: any },
}

-- One thing for the server to apply. `when` says at which moment:
--   cast       now, at the target or point
--   hit        when the projectile, bolt or charge connects
--   zone       to anyone who crosses the area
--   trap       when the trap is sprung
--   next_shot  when the prepared arrow connects
--   active     for as long as the stance is held
export type Effect = {
	ability: string,
	when: string,
	target: string,
	kind: string, -- "damage" | "heal" | "buff" | "debuff" | "control" | "resource" | "world"
	stat: string,
	value: number,
	duration: number, -- seconds
	radius: number, -- metres
}

export type Status = { ability: string, stat: string, value: number, until_: number }

export type Event = {
	kind: "release" | "interrupted" | "stance_start" | "stance_end" | "trap_removed",
	ability: string,
	mode: string?,
	effects: { Effect },
	range: number, -- metres
	noise: number,
	ammo: number, -- arrows to take from the inventory
	trap: number?, -- id of the trap placed or removed
	reason: string?, -- why a cast or stance ended
}

export type Env = { dark: boolean, slow: boolean } -- standing in darkness; moving slowly or not at all

type Cast = { id: string, mode: string?, endsAt: number, paid: number, charge: number, ammo: number }

export type Caster = {
	classId: string,
	resource: string,
	fighter: Fighter,
	equipped: { [string]: boolean },
	ultimate: string?,
	charge: number, -- towards the ultimate, 0 to 100
	perks: { [string]: any }, -- by stat
	readyAt: { [string]: number },
	cast: Cast?,
	stances: { [string]: boolean },
	statuses: { Status },
	armedShot: { effects: { Effect }, until_: number }?,
	traps: { { id: number, ability: string, until_: number } },
	nextTrap: number,
	env: Env,
	lastUpdate: number,
}

-- An attack that has started, kept by the server until it connects (an arrow may be in the air a while).
export type Swing = {
	heavy: boolean,
	shot: boolean,
	fromUnlit: boolean,
	ambushPct: number,
	stancePct: number,
	effects: { Effect }, -- apply to whoever it hits
}

-- What the attack connected with. Everything is optional.
export type Hit = {
	behind: boolean?,
	head: boolean?,
	healthFrac: number?, -- target's health before the hit, 0 to 1
	slowed: boolean?,
	staggered: boolean?,
	killed: boolean?,
}

-- Setup ------------------------------------------------------------------------------------------

-- Build rules from the generated Abilities, Effects, Perks and ClassRules tables.
function Abilities.rules(
	abilityRows: { any },
	effectRows: { any },
	perkRows: { any },
	ruleRows: { any },
	combat: Combat.Rules
): Rules
	local r: Rules = { p = {}, combat = combat, abilities = {}, effects = {}, perks = {} }
	for _, row in abilityRows do
		r.abilities[row.id] = row
		r.effects[row.id] = {}
	end
	for _, row in effectRows do
		table.insert(r.effects[row.ability], row)
	end
	for _, row in perkRows do
		r.perks[row.id] = row
	end
	for _, row in ruleRows do
		r.p[row.param] = row.value
	end
	return r
end

-- Check abilities or perks against the class: right class, no duplicates, no more than the slots allow.
-- Ultimates have a slot of their own: see checkUltimate.
function Abilities.checkLoadout(
	ids: { string },
	rows: { [string]: any },
	class: string,
	slots: number
): string?
	if #ids > slots then
		return "too many"
	end
	local seen = {}
	for _, id in ids do
		if rows[id] == nil then
			return "unknown " .. id
		elseif rows[id].class ~= class then
			return id .. " belongs to another class"
		elseif rows[id].slot == "ultimate" then
			return id .. " is an ultimate"
		elseif seen[id] then
			return "duplicate " .. id
		end
		seen[id] = true
	end
	return nil
end

function Abilities.checkUltimate(id: string?, rules: Rules, class: string): string?
	if id == nil then
		return nil
	end
	local a = rules.abilities[id]
	if a == nil then
		return "unknown " .. id
	elseif a.class ~= class then
		return id .. " belongs to another class"
	elseif a.slot ~= "ultimate" then
		return id .. " is not an ultimate"
	end
	return nil
end

-- Make one per raid: ultimate charge starts empty.
function Abilities.new(
	rules: Rules,
	classRow: any,
	fighter: Fighter,
	abilityIds: { string },
	perkIds: { string },
	ultimateId: string?
): (Caster?, string?)
	local problem = Abilities.checkLoadout(abilityIds, rules.abilities, classRow.id, classRow.ability_slots)
		or Abilities.checkLoadout(perkIds, rules.perks, classRow.id, classRow.perk_slots)
		or Abilities.checkUltimate(ultimateId, rules, classRow.id)
	if problem then
		return nil, problem
	end
	local c: Caster = {
		classId = classRow.id,
		resource = classRow.resource,
		fighter = fighter,
		equipped = {},
		ultimate = ultimateId,
		charge = 0,
		perks = {},
		readyAt = {},
		cast = nil,
		stances = {},
		statuses = {},
		armedShot = nil,
		traps = {},
		nextTrap = 1,
		env = { dark = false, slow = false },
		lastUpdate = fighter.lastUpdate,
	}
	for _, id in abilityIds do
		c.equipped[id] = true
	end
	if ultimateId then
		c.equipped[ultimateId] = true
	end
	for _, id in perkIds do
		local perk = rules.perks[id]
		c.perks[perk.stat] = perk
	end
	local extra = Abilities.perk(c, "max_resonance")
	fighter.maxStamina += extra
	fighter.stamina += extra
	return c, nil
end

-- Value of an equipped perk by its stat (perks.csv), or 0. Perks that don't touch abilities or damage
-- (footstep noise, lockpicking, dark vision...) are read by the server through this.
function Abilities.perk(c: Caster, stat: string): number
	local perk = c.perks[stat]
	return if perk then perk.value else 0
end

-- Statuses ---------------------------------------------------------------------------------------

-- The strongest live effect on a stat, or 0. Effects on the same stat never add up, so two slows are
-- only as bad as the worse one. Monsters can keep a plain list of statuses and use this too.
function Abilities.strongest(statuses: { Status }, stat: string, now: number): number
	local best = 0
	for _, s in statuses do
		if s.stat == stat and now < s.until_ and math.abs(s.value) > math.abs(best) then
			best = s.value
		end
	end
	return best
end

function Abilities.stat(c: Caster, stat: string, now: number): number
	return Abilities.strongest(c.statuses, stat, now)
end

-- Add a buff or debuff, replacing an earlier one from the same ability.
function Abilities.addStatus(statuses: { Status }, e: Effect, now: number)
	for i = #statuses, 1, -1 do
		if (statuses[i].ability == e.ability and statuses[i].stat == e.stat) or now >= statuses[i].until_ then
			table.remove(statuses, i)
		end
	end
	local ends = if e.when == "active" then math.huge else now + e.duration * 1000
	table.insert(statuses, { ability = e.ability, stat = e.stat, value = e.value, until_ = ends })
end

local function dropStatuses(c: Caster, ability: string)
	for i = #c.statuses, 1, -1 do
		if c.statuses[i].ability == ability then
			table.remove(c.statuses, i)
		end
	end
end

-- Almost invisible right now: Unlit is on, in darkness, moving slowly; or Mirrorwalk is running.
function Abilities.hidden(c: Caster): boolean
	for _, s in c.statuses do
		if s.stat == "unseen" and c.lastUpdate < s.until_ then
			return not c.fighter.dead
		end
	end
	return c.stances.rog_unlit == true and c.env.dark and c.env.slow and not c.fighter.dead
end

-- Effects ----------------------------------------------------------------------------------------

-- An ability's effects for one mode, with the caster's perks worked in.
local function effectsOf(c: Caster, rules: Rules, id: string, mode: string?): { Effect }
	local out: { Effect } = {}
	for _, row in rules.effects[id] do
		if row.mode == "" or row.mode == mode then
			local value, duration = row.value, row.duration_s
			if row.stat == "burn_per_s" then
				value *= 1 + Abilities.perk(c, "burn_damage_pct") / 100
			elseif row.stat == "slow_pct" then
				duration *= 1 + Abilities.perk(c, "slow_duration_pct") / 100
			elseif row.stat == "chain_targets" then
				value += Abilities.perk(c, "chain_targets")
			elseif row.stat == "tracks" then
				value += Abilities.perk(c, "track_age_s")
			elseif id == "mag_kindle" then
				duration *= 1 + Abilities.perk(c, "kindle_duration_pct") / 100
			end
			table.insert(out, {
				ability = id,
				when = row.when,
				target = row.target,
				kind = row.kind,
				stat = row.stat,
				value = value,
				duration = duration,
				radius = row.radius_m,
			})
		end
	end
	return out
end

local function newEvent(rules: Rules, kind: any, id: string, reason: string?): Event
	local a = rules.abilities[id]
	return {
		kind = kind,
		ability = id,
		mode = nil,
		effects = {},
		range = a.range_m,
		noise = a.noise,
		ammo = 0,
		trap = nil,
		reason = reason,
	}
end

-- Ultimate charge ---------------------------------------------------------------------------------

local FULL = 100

-- How full the ultimate is, 0 to 1.
function Abilities.charge(c: Caster): number
	return c.charge / FULL
end

-- Add charge for a fight: damage dealt to enemies and health lost to them. Leave out friendly fire and
-- anything a player does to themselves. Time adds its share in Abilities.update.
function Abilities.gainCharge(c: Caster, rules: Rules, dealt: number, taken: number)
	if c.ultimate and not c.fighter.dead then
		local gain = dealt * rules.p.ult_charge_per_damage_dealt + taken * rules.p.ult_charge_per_damage_taken
		c.charge = math.min(FULL, c.charge + gain)
	end
end

local function startCooldown(c: Caster, rules: Rules, id: string, now: number)
	c.readyAt[id] = now + rules.abilities[id].cooldown_s * 1000
end

-- Milliseconds until an ability can be used again.
function Abilities.cooldownLeft(c: Caster, id: string, now: number): number
	return math.max(0, (c.readyAt[id] or 0) - now)
end

local function endStance(c: Caster, rules: Rules, id: string, now: number, reason: string, out: { Event })
	if c.stances[id] then
		c.stances[id] = nil
		dropStatuses(c, id)
		startCooldown(c, rules, id, now)
		table.insert(out, newEvent(rules, "stance_end", id, reason))
	end
end

local function enterStance(c: Caster, rules: Rules, id: string, now: number, out: { Event })
	c.stances[id] = true
	local ev = newEvent(rules, "stance_start", id)
	ev.effects = effectsOf(c, rules, id, nil)
	for _, e in ev.effects do
		if e.target == "self" then
			Abilities.addStatus(c.statuses, e, now)
		end
	end
	table.insert(out, ev)
end

-- Casting ----------------------------------------------------------------------------------------

local function isStance(a: any): boolean
	return a.kind == "stance" or a.kind == "toggle"
end

-- Resource an ability takes up front. Plate makes stamina cost more, as it does for attacks. Stances
-- drain while held instead, and ultimates cost charge.
local function upFront(c: Caster, rules: Rules, a: any): number
	if isStance(a) or a.cost_resource == "ammo" or a.slot == "ultimate" then
		return 0
	end
	return a.cost * (if c.fighter.plate then rules.combat.p.plate_stamina_mult else 1)
end

-- Begin an ability. `mode` picks between the two uses of Kindle ("light", "snuff") and Ward ("ally",
-- "dome"). Pressing a stance that is already up ends it. The effects come out of Abilities.update.
function Abilities.start(
	c: Caster,
	rules: Rules,
	id: string,
	now: number,
	opts: { mode: string?, ammo: number? }?
): (boolean, string?)
	local f = c.fighter
	local a = rules.abilities[id]
	if a == nil or not c.equipped[id] then
		return false, "not equipped"
	end
	Combat.update(f, rules.combat, now)
	if f.dead then
		return false, "dead"
	end
	if c.cast then
		return false, "casting"
	end
	if f.phase ~= "idle" then
		return false, "busy"
	end
	if f.blocking then
		return false, "blocking"
	end
	if now < (c.readyAt[id] or 0) then
		return false, "cooldown"
	end
	local mode = opts and opts.mode
	local modes = false
	local known = false
	for _, row in rules.effects[id] do
		modes = modes or row.mode ~= ""
		known = known or row.mode == mode
	end
	if modes and not known then
		return false, "unknown mode"
	end
	local ammo = 0
	if not c.stances[id] then
		if id == "rog_unlit" and not c.env.dark then
			return false, "in light"
		end
		if a.slot == "ultimate" then
			if c.charge < a.cost then
				return false, "not charged"
			end
		elseif a.cost_resource == "ammo" then
			ammo = a.cost
			if ((opts and opts.ammo) or 0) < ammo then
				return false, "no ammo"
			end
		elseif f.stamina < upFront(c, rules, a) or (isStance(a) and a.cost > 0 and f.stamina <= 0) then
			return false, "no " .. c.resource
		end
	end

	local charge = if a.slot == "ultimate" then a.cost else 0
	c.charge -= charge
	local before = f.stamina
	if upFront(c, rules, a) > 0 then
		Combat.spendStamina(f, rules.combat, a.cost, now)
	end
	c.cast = {
		id = id,
		mode = if modes then mode else nil,
		endsAt = now + (if c.stances[id] then 0 else a.cast_ms),
		paid = before - f.stamina,
		charge = charge,
		ammo = ammo,
	}
	f.casting = true
	return true, nil
end

local function endCast(c: Caster): Cast?
	local cast = c.cast
	c.cast = nil
	c.fighter.casting = false
	return cast
end

local function refund(c: Caster, cast: Cast)
	c.fighter.stamina = math.min(c.fighter.maxStamina, c.fighter.stamina + cast.paid)
	c.charge = math.min(FULL, c.charge + cast.charge)
end

-- The player let go of a cast before it finished: it costs nothing.
function Abilities.cancel(c: Caster): boolean
	local cast = endCast(c)
	if cast then
		refund(c, cast)
	end
	return cast ~= nil
end

-- Something broke the cast. The resource comes back, but the ability goes on cooldown.
function Abilities.interrupt(c: Caster, rules: Rules, now: number, reason: string): { Event }
	local cast = endCast(c)
	if cast == nil then
		return {}
	end
	if not c.fighter.dead then
		refund(c, cast)
	end
	startCooldown(c, rules, cast.id, now)
	return { newEvent(rules, "interrupted", cast.id, reason) }
end

-- The caster was hit: call with Combat.resolveHit's result. Any damage breaks a long cast. A stagger
-- breaks every cast and stance, and is picked up here or in the next update.
function Abilities.tookHit(c: Caster, rules: Rules, result: Combat.HitResult, now: number): { Event }
	local cast = c.cast
	local long = cast ~= nil and rules.abilities[cast.id].cast_ms >= rules.p.hit_interrupt_cast_ms
	if long and result.damage > 0 then
		return Abilities.interrupt(c, rules, now, "hit")
	end
	return {}
end

local function placeTrap(c: Caster, rules: Rules, ev: Event, now: number, out: { Event })
	local limit = rules.p.max_traps + Abilities.perk(c, "max_traps")
	while #c.traps >= limit do
		local old = table.remove(c.traps, 1) :: any
		local gone = newEvent(rules, "trap_removed", old.ability, "replaced")
		gone.trap = old.id
		table.insert(out, gone)
	end
	ev.trap = c.nextTrap
	c.nextTrap += 1
	table.insert(c.traps, {
		id = ev.trap :: number,
		ability = ev.ability,
		until_ = now + rules.abilities[ev.ability].duration_s * 1000,
	})
end

local function grantShield(f: Fighter, e: Effect, now: number)
	f.shield, f.shieldUntil = e.value, now + e.duration * 1000
end

local function release(c: Caster, rules: Rules, cast: Cast, now: number, out: { Event })
	local a = rules.abilities[cast.id]
	if isStance(a) then
		if c.stances[cast.id] then
			endStance(c, rules, cast.id, now, "released", out)
		elseif cast.id == "rog_unlit" and not c.env.dark then
			startCooldown(c, rules, cast.id, now)
			table.insert(out, newEvent(rules, "interrupted", cast.id, "light"))
		else
			enterStance(c, rules, cast.id, now, out)
		end
		return
	end
	startCooldown(c, rules, cast.id, now)
	local ev = newEvent(rules, "release", cast.id)
	ev.mode = cast.mode
	ev.ammo = cast.ammo
	ev.effects = effectsOf(c, rules, cast.id, cast.mode)
	local armed: { Effect } = {}
	for _, e in ev.effects do
		if e.when == "cast" and e.target == "self" and e.kind == "buff" then
			if e.stat == "absorb" then
				grantShield(c.fighter, e, now)
			else
				Abilities.addStatus(c.statuses, e, now)
			end
		elseif e.when == "next_shot" then
			table.insert(armed, e)
		end
	end
	if #armed > 0 then
		c.armedShot = { effects = armed, until_ = now + rules.p.armed_shot_s * 1000 }
	end
	if a.kind == "trap" then
		placeTrap(c, rules, ev, now, out)
	end
	table.insert(out, ev)
end

-- Advance casts, stances and timers. Call every step after Combat.update, with the caster's
-- surroundings. Self buffs in the events are already on the caster; the rest is for the server to apply.
function Abilities.update(c: Caster, rules: Rules, now: number, env: Env?): { Event }
	local f = c.fighter
	local out: { Event } = {}
	c.env = env or c.env
	Combat.update(f, rules.combat, now)

	-- a stagger or death (Combat clears `casting`) breaks everything
	if f.dead or f.phase == "stagger" or (c.cast and not f.casting) then
		local reason = if f.dead then "dead" else "stagger"
		out = Abilities.interrupt(c, rules, now, reason)
		for _, id in Abilities.activeStances(c) do
			endStance(c, rules, id, now, reason, out)
		end
	end

	for _, id in Abilities.activeStances(c) do
		local a = rules.abilities[id]
		if id == "rog_unlit" then
			if not c.env.dark then
				endStance(c, rules, id, now, "light", out)
			elseif Abilities.hidden(c) then
				local gain = rules.p.unlit_focus_per_s * (now - c.lastUpdate) / 1000
				f.stamina = math.min(f.maxStamina, f.stamina + gain)
			end
		elseif a.cost > 0 then
			Combat.spendStamina(f, rules.combat, a.cost * (now - c.lastUpdate) / 1000, now)
			if f.stamina <= 0 then
				endStance(c, rules, id, now, "exhausted", out)
			end
		end
	end
	if f.dead then
		c.charge = 0
	elseif c.ultimate then
		local gain = rules.p.ult_charge_per_s * (now - c.lastUpdate) / 1000
		c.charge = math.min(FULL, c.charge + gain)
	end
	c.lastUpdate = now

	local cast = c.cast
	if cast and now >= cast.endsAt then
		endCast(c)
		release(c, rules, cast, now, out)
	end

	for i = #c.statuses, 1, -1 do
		if now >= c.statuses[i].until_ then
			table.remove(c.statuses, i)
		end
	end
	for i = #c.traps, 1, -1 do
		if now >= c.traps[i].until_ then
			local gone = newEvent(rules, "trap_removed", c.traps[i].ability, "expired")
			gone.trap = c.traps[i].id
			table.insert(out, gone)
			table.remove(c.traps, i)
		end
	end
	return out
end

-- Ids of the stances that are up, in a fixed order.
function Abilities.activeStances(c: Caster): { string }
	local ids: { string } = {}
	for id in c.stances do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- Someone stepped on a trap. Its effects came with the release event. False if it is already gone.
function Abilities.trapSprung(c: Caster, trap: number): boolean
	for i, t in c.traps do
		if t.id == trap then
			table.remove(c.traps, i)
			return true
		end
	end
	return false
end

-- Attacks ----------------------------------------------------------------------------------------

-- An attack started (Combat.startAttack succeeded, or an arrow was loosed with opts.shot). It breaks
-- Unlit and Mirrorwalk and uses up Ambush and a prepared arrow. Keep the Swing until the attack connects.
function Abilities.attackStarted(
	c: Caster,
	rules: Rules,
	now: number,
	opts: { heavy: boolean?, shot: boolean? }?
): (Swing, { Event })
	local out: { Event } = {}
	local shot = (opts and opts.shot) or false
	local swing: Swing = {
		heavy = (opts and opts.heavy) or false,
		shot = shot,
		fromUnlit = Abilities.hidden(c),
		ambushPct = Abilities.stat(c, "ambush_pct", now),
		stancePct = if shot then Abilities.stat(c, "shot_damage_pct", now) else 0,
		effects = {},
	}
	dropStatuses(c, "rog_ambush")
	for i = #c.statuses, 1, -1 do
		if c.statuses[i].stat == "unseen" then
			table.remove(c.statuses, i)
		end
	end
	endStance(c, rules, "rog_unlit", now, "attacked", out)
	local armed = c.armedShot
	if shot and armed then
		if now < armed.until_ then
			swing.effects = armed.effects
		end
		c.armedShot = nil
	end
	return swing, out
end

-- Multiply an attack's weapon damage by this before Combat.resolveHit. Bonuses add up. For spells pass
-- no swing: only the perks about the target count.
function Abilities.damageMult(c: Caster, swing: Swing?, hit: Hit, now: number): number
	local pct = 0
	if (hit.healthFrac or 1) < 0.3 then
		pct += Abilities.perk(c, "damage_vs_low_health_pct")
	end
	if hit.slowed then
		pct += Abilities.perk(c, "damage_vs_slowed_pct")
	end
	if swing then
		if swing.fromUnlit or hit.behind then
			pct += swing.ambushPct
		end
		if hit.behind then
			pct += Abilities.perk(c, "backstab_damage_pct")
		end
		if hit.head then
			pct += Abilities.perk(c, "headshot_damage_pct")
		end
		if swing.heavy then
			pct += Abilities.stat(c, "heavy_damage_pct", now) + Abilities.perk(c, "heavy_attack_damage_pct")
		end
		pct += swing.stancePct
	end
	return 1 + pct / 100
end

-- Multiply damage on its way to this player by this (Hold the Line, Last Stand).
function Abilities.takenMult(c: Caster, now: number): number
	local mult = 1 + Abilities.stat(c, "damage_taken_pct", now) / 100
	if c.fighter.health < c.fighter.maxHealth * 0.25 then
		mult *= 1 - Abilities.perk(c, "low_health_damage_reduction_pct") / 100
	end
	return mult
end

-- This player's attack hurt someone. Handles Bloodrush and Opportunist; returns the
-- heal it gave, already applied. After a kill also call Abilities.killed.
function Abilities.hitLanded(c: Caster, swing: Swing, hit: Hit, now: number): { Effect }
	local f = c.fighter
	local out: { Effect } = {}
	if f.dead then
		return out
	end
	local healPct = if swing.shot then 0 else Abilities.stat(c, "hit_heal_pct", now)
	if healPct > 0 then
		local healed = math.min(f.maxHealth - f.health, f.maxHealth * healPct / 100)
		f.health += healed
		table.insert(out, {
			ability = "war_bloodrush",
			when = "cast",
			target = "self",
			kind = "heal",
			stat = "health",
			value = healed,
			duration = 0,
			radius = 0,
		})
	end
	if hit.killed then
		local extend = Abilities.stat(c, "kill_extend_s", now) * 1000
		for _, s in c.statuses do
			if s.ability == "war_bloodrush" and now < s.until_ then
				s.until_ += extend
			end
		end
	end
	if hit.slowed or hit.staggered then
		f.stamina = math.min(f.maxStamina, f.stamina + Abilities.perk(c, "focus_on_hit"))
	end
	return out
end

-- Vanish: a kill in darkness puts a Rogue straight back into Unlit, whatever its cooldown.
function Abilities.killed(c: Caster, rules: Rules, now: number): { Event }
	local out: { Event } = {}
	local vanishes = Abilities.perk(c, "unlit_after_kill") > 0 and c.equipped.rog_unlit
	if vanishes and c.env.dark and not c.stances.rog_unlit and not c.fighter.dead then
		enterStance(c, rules, "rog_unlit", now, out)
	end
	return out
end

-- Receiving --------------------------------------------------------------------------------------

-- Apply an effect to a player: heals, Ward's shield, resources, buffs, debuffs, staggers and interrupts.
-- Damage, knockback and world effects are the server's job. Returns events for a cast it broke.
function Abilities.receive(c: Caster, rules: Rules, e: Effect, now: number): { Event }
	local f = c.fighter
	if f.dead then
		return {}
	end
	if e.kind == "heal" then
		f.health = math.min(f.maxHealth, f.health + e.value)
	elseif e.kind == "resource" then
		if e.stat == c.resource then
			f.stamina = math.min(f.maxStamina, f.stamina + e.value)
		end
	elseif e.stat == "absorb" then
		grantShield(f, e, now)
	elseif e.kind == "buff" or e.kind == "debuff" or e.stat == "root" then
		Abilities.addStatus(c.statuses, e, now)
	elseif e.stat == "stagger" then
		Combat.stagger(f, rules.combat, e.duration * 1000, now)
		return Abilities.interrupt(c, rules, now, "stagger")
	elseif e.stat == "interrupt" then
		return Abilities.interrupt(c, rules, now, "interrupt")
	end
	return {}
end

return Abilities
