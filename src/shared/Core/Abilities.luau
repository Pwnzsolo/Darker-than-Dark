--!strict
-- Class ability rules (K-3, SPEC_CLASSES). Pure: no Roblox services. The server owns one Caster per
-- player next to their Combat.Fighter, calls Abilities.start from input and Abilities.update every step,
-- and carries out the events that come back (spawn a projectile, light a torch, hurt whoever it hits).
-- What each ability does is data: Data/Classes/effects.csv, and talent_effects.csv for what talents change about it.
-- Times are in milliseconds on the server clock, as in Core/Combat; CSV durations are in seconds.
--
-- A Warrior or Ranger pays with the Fighter's stamina. Every other class's resource is a pool of its own
-- (`power`), because everybody needs stamina to swing, block, sprint and roll. Ammo stays in the inventory: the
-- caller says how much there is and spends it when the release event arrives. An ultimate costs charge instead,
-- which only this module holds.
local Combat = require("./Combat")
local Effects = require("./Effects")

local Abilities = {}

type Fighter = Combat.Fighter

export type Rules = {
	p: { [string]: number },
	combat: Combat.Rules,
	abilities: { [string]: any },
	effects: { [string]: { any } }, -- by ability id, in CSV order
	talents: { [string]: any },
	talentEffects: { [string]: { any } }, -- by talent id, in CSV order
}

-- One thing for the server to apply. `when` says at which moment:
--   cast       now, at the target or point
--   hit        when the projectile, bolt or charge connects
--   zone       to anyone who crosses the area
--   trap       when the trap is sprung
--   backstab   as cast, but only to someone struck from behind or out of hiding
--   active     for as long as the stance is held
--   contact    to an enemy who strikes a stance's front or pushes against it
--   land       where a dash ends
--   splash     to the others near whoever the projectile hits
--   echo       at the same spot, echo_delay_s later
--   after      to the caster, once the ability has given them away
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

export type Status = Effects.Status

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
	hidden: boolean, -- the caster was hidden when it went off
}

export type Env = { dark: boolean, slow: boolean } -- standing in darkness; moving slowly or not at all

type Cast = { id: string, mode: string?, endsAt: number, paid: number, charge: number, ammo: number }

export type Caster = {
	classId: string,
	resource: string,
	fighter: Fighter,
	power: number, -- what is left of a resource that isn't stamina
	maxPower: number,
	powerRegen: number, -- a second
	powerPerHit: number, -- for every blow that lands
	equipped: { [string]: boolean },
	ultimate: string?,
	charge: number, -- towards the ultimate, 0 to 100
	talents: { [string]: number }, -- by stat, for talents the server looks up
	twists: { [string]: string }, -- ability -> the talent that changes it
	readyAt: { [string]: number },
	cast: Cast?,
	stances: { [string]: boolean },
	statuses: { Status },
	traps: { { id: number, ability: string, until_: number } },
	nextTrap: number,
	env: Env,
	lastUpdate: number,
}

-- An attack that has started, kept by the server until it connects (an arrow may be in the air a while).
export type Swing = {
	heavy: boolean,
	shot: boolean,
}

-- What the attack connected with. Everything is optional.
export type Hit = {
	head: boolean?,
	slowed: boolean?,
	staggered: boolean?,
}

-- Setup ------------------------------------------------------------------------------------------

-- Build rules from the generated Abilities, Effects, Talents, TalentEffects and ClassRules tables.
function Abilities.rules(
	abilityRows: { any },
	effectRows: { any },
	talentRows: { any },
	talentEffectRows: { any },
	ruleRows: { any },
	combat: Combat.Rules
): Rules
	local r: Rules =
		{ p = {}, combat = combat, abilities = {}, effects = {}, talents = {}, talentEffects = {} }
	for _, row in abilityRows do
		r.abilities[row.id] = row
		r.effects[row.id] = {}
	end
	for _, row in effectRows do
		table.insert(r.effects[row.ability], row)
	end
	for _, row in talentRows do
		r.talents[row.id] = row
		r.talentEffects[row.id] = {}
	end
	for _, row in talentEffectRows do
		table.insert(r.talentEffects[row.talent], row)
	end
	for _, row in ruleRows do
		r.p[row.param] = row.value
	end
	return r
end

-- Check abilities against the class: right class, no duplicates, no more than the slots allow.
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

-- Check talents: right class, no duplicates, one for each ability, and no more than there are points.
function Abilities.checkTalents(ids: { string }, rules: Rules, class: string, points: number): string?
	if #ids > points then
		return "too many talents"
	end
	local seen, changed = {}, {}
	for _, id in ids do
		local t = rules.talents[id]
		if t == nil then
			return "unknown " .. id
		elseif t.class ~= class then
			return id .. " belongs to another class"
		elseif seen[id] then
			return "duplicate " .. id
		elseif t.ability ~= "" and changed[t.ability] then
			return "two talents on " .. t.ability
		end
		seen[id] = true
		changed[t.ability] = true
	end
	return nil
end

-- Make one per raid: ultimate charge starts empty. Progression.validLoadout has checked how many talents the level
-- allows.
function Abilities.new(
	rules: Rules,
	classRow: any,
	fighter: Fighter,
	abilityIds: { string },
	talentIds: { string },
	ultimateId: string?
): (Caster?, string?)
	local problem = Abilities.checkLoadout(abilityIds, rules.abilities, classRow.id, classRow.ability_slots)
		or Abilities.checkTalents(talentIds, rules, classRow.id, math.huge)
		or Abilities.checkUltimate(ultimateId, rules, classRow.id)
	if problem then
		return nil, problem
	end
	local own = classRow.resource ~= "stamina"
	local c: Caster = {
		classId = classRow.id,
		resource = classRow.resource,
		fighter = fighter,
		power = if own then classRow.resource_max else 0,
		maxPower = if own then classRow.resource_max else 0,
		powerRegen = if own then classRow.resource_regen else 0,
		powerPerHit = classRow.resource_per_hit,
		equipped = {},
		ultimate = ultimateId,
		charge = 0,
		talents = {},
		twists = {},
		readyAt = {},
		cast = nil,
		stances = {},
		statuses = {},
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
	for _, id in talentIds do
		local t = rules.talents[id]
		if t.stat ~= "" then
			c.talents[t.stat] = t.value
		end
		if t.ability ~= "" then
			c.twists[t.ability] = id
		end
	end
	local extra = Abilities.talent(c, "max_resonance")
	c.maxPower += extra
	c.power += extra
	c.powerPerHit += Abilities.talent(c, "resource_on_hit")
	return c, nil
end

-- Value of a talent by its stat (talents.csv), or 0. The server reads the ones that don't change an ability through this.
function Abilities.talent(c: Caster, stat: string): number
	return c.talents[stat] or 0
end

-- A number from an ability's row (cost, cooldown_s, range_m, duration_s) or its arc_deg from class_rules.csv, as this
-- caster's talent has it.
function Abilities.field(c: Caster, rules: Rules, id: string, name: string): number
	local value: number = if name == "arc_deg"
		then rules.p[id .. "_arc_deg"] or 360
		else rules.abilities[id][name]
	local talent = c.twists[id]
	if talent then
		for _, row in rules.talentEffects[talent] do
			if row.op == "ability" and row.stat == name then
				value *= row.value
			end
		end
	end
	return if name == "arc_deg" then math.min(value, 360) else value
end

-- What the class's abilities are paid with: stamina, or its own pool.
function Abilities.resource(c: Caster): (number, number)
	if c.resource == "stamina" then
		return c.fighter.stamina, c.fighter.maxStamina
	end
	return c.power, c.maxPower
end

local function gain(c: Caster, amount: number)
	local f = c.fighter
	if c.resource == "stamina" then
		f.stamina = math.min(f.maxStamina, f.stamina + amount)
	else
		c.power = math.min(c.maxPower, c.power + amount)
	end
end

-- Give back some of what the class's abilities are paid with.
Abilities.gain = gain

-- Everything is ready sooner by this many seconds.
function Abilities.hurry(c: Caster, seconds: number)
	for id, at in c.readyAt do
		c.readyAt[id] = at - seconds * 1000
	end
end

local function pay(c: Caster, rules: Rules, amount: number, now: number)
	if c.resource == "stamina" then
		Combat.spendStamina(c.fighter, rules.combat, amount, now)
	else
		c.power = math.max(0, c.power - amount)
	end
end

-- Statuses ---------------------------------------------------------------------------------------

-- The rules are in Core/Effects; these are the same functions under their old names.
Abilities.strongest = Effects.strongest

function Abilities.stat(c: Caster, stat: string, now: number): number
	return Abilities.strongest(c.statuses, stat, now)
end

-- Add a buff or debuff, replacing an earlier one from the same ability.
function Abilities.addStatus(statuses: { Status }, e: Effect, now: number)
	local seconds = if e.when == "active" then math.huge else e.duration
	Effects.give(statuses, e.ability, e.stat, e.value, seconds, now)
end

local function dropStatuses(c: Caster, ability: string)
	Effects.drop(c.statuses, ability)
end

-- Almost invisible right now: Unlit is on, in darkness, moving slowly; or Mirrorwalk is running.
function Abilities.hidden(c: Caster): boolean
	if Abilities.stat(c, "revealed", c.lastUpdate) > 0 then
		return false
	end
	for _, s in c.statuses do
		if s.stat == "unseen" and c.lastUpdate < s.until_ then
			return not c.fighter.dead
		end
	end
	return c.stances.rog_unlit == true and c.env.dark and c.env.slow and not c.fighter.dead
end

-- Effects ----------------------------------------------------------------------------------------

-- An ability's effects for one mode, with the caster's talent worked in. Later rows of a talent see what earlier ones
-- did, but `mult` and `drop` never touch what the talent itself adds.
function Abilities.effects(c: Caster, rules: Rules, id: string, mode: string?): { Effect }
	local out: { Effect } = {}
	local function add(row: any)
		table.insert(out, {
			ability = id,
			when = row.when,
			target = row.target,
			kind = row.kind,
			stat = row.stat,
			value = row.value,
			duration = row.duration_s,
			radius = row.radius_m,
		})
	end
	for _, row in rules.effects[id] do
		if row.mode == "" or row.mode == mode then
			add(row)
		end
	end
	local talent = c.twists[id]
	local changes = if talent then rules.talentEffects[talent] else {}
	for _, row in changes do
		if row.op == "mult" or row.op == "drop" then
			for i = #out, 1, -1 do
				local e = out[i]
				if (row.stat == "*" or row.stat == e.stat) and (row.when == "" or row.when == e.when) then
					if row.op == "drop" then
						table.remove(out, i)
					else
						e.value *= row.value
						e.duration *= row.duration_s
						e.radius *= row.radius_m
					end
				end
			end
		end
	end
	for _, row in changes do
		if row.op == "add" and (row.mode == "" or row.mode == mode) then
			add(row)
		end
	end
	return out
end

local function newEvent(c: Caster, rules: Rules, kind: any, id: string, reason: string?): Event
	local a = rules.abilities[id]
	return {
		kind = kind,
		ability = id,
		mode = nil,
		effects = {},
		range = Abilities.field(c, rules, id, "range_m"),
		noise = a.noise,
		ammo = 0,
		trap = nil,
		reason = reason,
		hidden = false,
	}
end

-- Ultimate charge ---------------------------------------------------------------------------------

local FULL = 100

-- How full the ultimate is, 0 to 1.
function Abilities.charge(c: Caster): number
	return c.charge / FULL
end

-- Add charge for a fight: damage dealt to enemies and health lost to them. Leave out friendly fire and
-- anything a player does to themselves. Time adds its share in Abilities.update. Health lost feeds Malice too.
function Abilities.gainCharge(c: Caster, rules: Rules, dealt: number, taken: number)
	if c.fighter.dead then
		return
	end
	if c.resource == "malice" then
		gain(c, taken * rules.p.malice_per_damage_taken) -- a Shadow Knight's anger feeds on what is done to them
	end
	if c.ultimate then
		local more = dealt * rules.p.ult_charge_per_damage_dealt + taken * rules.p.ult_charge_per_damage_taken
		c.charge = math.min(FULL, c.charge + more)
	end
end

local function startCooldown(c: Caster, rules: Rules, id: string, now: number)
	c.readyAt[id] = now + Abilities.field(c, rules, id, "cooldown_s") * 1000
end

-- Milliseconds until an ability can be used again.
function Abilities.cooldownLeft(c: Caster, id: string, now: number): number
	return math.max(0, (c.readyAt[id] or 0) - now)
end

local function endStance(c: Caster, rules: Rules, id: string, now: number, reason: string, out: { Event })
	if c.stances[id] then
		c.stances[id] = nil
		dropStatuses(c, id)
		c.fighter.braced = Abilities.stat(c, "brace_front", now) > 0
		startCooldown(c, rules, id, now)
		table.insert(out, newEvent(c, rules, "stance_end", id, reason))
	end
end

local function enterStance(c: Caster, rules: Rules, id: string, now: number, out: { Event })
	c.stances[id] = true
	local ev = newEvent(c, rules, "stance_start", id)
	ev.effects = Abilities.effects(c, rules, id, nil)
	for _, e in ev.effects do
		if e.target == "self" then
			Abilities.addStatus(c.statuses, e, now)
		end
	end
	c.fighter.braced = Abilities.stat(c, "brace_front", now) > 0
	table.insert(out, ev)
end

-- Something else the player does ends a planted stance: a swing, a roll, another ability.
function Abilities.unbrace(c: Caster, rules: Rules, now: number, reason: string): { Event }
	local out: { Event } = {}
	for _, s in table.clone(c.statuses) do
		if s.stat == "brace_front" then
			endStance(c, rules, s.ability, now, reason, out)
		end
	end
	return out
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
	local plate = c.fighter.plate and c.resource == "stamina"
	return Abilities.field(c, rules, a.id, "cost") * (if plate then rules.combat.p.plate_stamina_mult else 1)
end

-- Begin an ability. `mode` picks between the two uses of a spell: Kindle ("light", "burst"), Ward ("ally",
-- "dome"), Lifeline ("ally", "self"). Pressing a stance that is already up ends it. The effects come out of
-- Abilities.update.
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
	if a.kind == "dash" and Abilities.stat(c, "root", now) > 0 then
		return false, "rooted"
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
	local have = Abilities.resource(c)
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
		elseif have < upFront(c, rules, a) or (isStance(a) and a.cost > 0 and have <= 0) then
			return false, "no " .. c.resource
		end
	end

	local charge = if a.slot == "ultimate" then a.cost else 0
	c.charge -= charge
	if upFront(c, rules, a) > 0 then
		pay(c, rules, Abilities.field(c, rules, id, "cost"), now)
	end
	c.cast = {
		id = id,
		mode = if modes then mode else nil,
		endsAt = now + (if c.stances[id] then 0 else a.cast_ms),
		paid = have - Abilities.resource(c),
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
	gain(c, cast.paid)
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
	return { newEvent(c, rules, "interrupted", cast.id, reason) }
end

-- The caster was hit: call with Combat.resolveHit's result. Any damage breaks a long cast, but not a blow being
-- wound up (kind "strike"), which goes through like a swing. A stagger breaks every cast and stance, and is
-- picked up here or in the next update.
function Abilities.tookHit(c: Caster, rules: Rules, result: Combat.HitResult, now: number): { Event }
	local cast = c.cast
	local a = cast and rules.abilities[cast.id]
	local long = a ~= nil and a.kind ~= "strike" and a.cast_ms >= rules.p.hit_interrupt_cast_ms
	if long and result.damage > 0 then
		return Abilities.interrupt(c, rules, now, "hit")
	end
	return {}
end

local function placeTrap(c: Caster, rules: Rules, ev: Event, now: number, out: { Event })
	local limit = rules.p.max_traps + Abilities.talent(c, "max_traps")
	while #c.traps >= limit do
		local old = table.remove(c.traps, 1) :: any
		local gone = newEvent(c, rules, "trap_removed", old.ability, "replaced")
		gone.trap = old.id
		table.insert(out, gone)
	end
	ev.trap = c.nextTrap
	c.nextTrap += 1
	table.insert(c.traps, {
		id = ev.trap :: number,
		ability = ev.ability,
		until_ = now + Abilities.field(c, rules, ev.ability, "duration_s") * 1000,
	})
end

-- Shields don't add up, and a weaker one never takes away what is left of a stronger one.
local function grantShield(f: Fighter, e: Effect, now: number)
	if now < f.shieldUntil and f.shield > e.value then
		return
	end
	f.shield, f.shieldUntil = e.value, now + e.duration * 1000
end

-- Put a self or team effect on someone: a shield, a heal, or a timed status.
local function grant(c: Caster, e: Effect, now: number)
	local f = c.fighter
	if e.kind == "heal" then
		f.health = math.min(f.maxHealth, f.health + e.value)
	elseif e.stat == "absorb" then
		grantShield(f, e, now)
	else
		if e.stat == "undying" then
			f.undyingUntil = math.max(f.undyingUntil, now + e.duration * 1000)
		end
		Abilities.addStatus(c.statuses, e, now)
	end
end

-- Attacking gives a hidden player away.
local function reveal(c: Caster, rules: Rules, now: number, out: { Event })
	for i = #c.statuses, 1, -1 do
		if c.statuses[i].stat == "unseen" then
			table.remove(c.statuses, i)
		end
	end
	endStance(c, rules, "rog_unlit", now, "attacked", out)
end

local function release(c: Caster, rules: Rules, cast: Cast, now: number, out: { Event })
	local a = rules.abilities[cast.id]
	if isStance(a) then
		if c.stances[cast.id] then
			endStance(c, rules, cast.id, now, "released", out)
		elseif cast.id == "rog_unlit" and not c.env.dark then
			startCooldown(c, rules, cast.id, now)
			table.insert(out, newEvent(c, rules, "interrupted", cast.id, "light"))
		else
			enterStance(c, rules, cast.id, now, out)
		end
		return
	end
	startCooldown(c, rules, cast.id, now)
	local ev = newEvent(c, rules, "release", cast.id)
	ev.mode = cast.mode
	ev.ammo = cast.ammo
	ev.effects = Abilities.effects(c, rules, cast.id, cast.mode)
	ev.hidden = Abilities.hidden(c)
	local hurts = false
	for _, e in ev.effects do
		if e.when == "cast" and e.target == "self" and (e.kind == "buff" or e.kind == "heal") then
			grant(c, e, now)
		elseif e.stat == "blood_price" then
			c.fighter.health = math.max(math.min(c.fighter.health, 1), c.fighter.health - e.value)
		elseif e.when == "cast" and e.target == "self" and e.kind == "resource" and e.stat == c.resource then
			gain(c, e.value)
		end
		hurts = hurts or (e.kind == "damage" and a.kind ~= "trap")
	end
	if a.kind == "trap" then
		placeTrap(c, rules, ev, now, out)
	elseif a.kind == "strike" then
		Combat.recover(c.fighter, rules.p.strike_recovery_ms, now)
	end
	table.insert(out, ev)
	if hurts then
		reveal(c, rules, now, out)
	end
	for _, e in ev.effects do
		if e.when == "after" then
			grant(c, e, now)
		end
	end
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
				gain(c, rules.p.unlit_focus_per_s * (now - c.lastUpdate) / 1000)
			end
		elseif a.cost > 0 then
			pay(c, rules, Abilities.field(c, rules, id, "cost") * (now - c.lastUpdate) / 1000, now)
			if Abilities.resource(c) <= 0 then
				endStance(c, rules, id, now, "exhausted", out)
			end
		end
	end
	if f.dead then
		c.charge = 0
	elseif c.ultimate then
		c.charge = math.min(FULL, c.charge + rules.p.ult_charge_per_s * (now - c.lastUpdate) / 1000)
	end
	if not f.dead then
		c.power = math.min(c.maxPower, c.power + c.powerRegen * (now - c.lastUpdate) / 1000)
	end
	c.lastUpdate = now

	local cast = c.cast
	if cast and now >= cast.endsAt then
		endCast(c)
		release(c, rules, cast, now, out)
	end

	Effects.expire(c.statuses, now)
	for i = #c.traps, 1, -1 do
		if now >= c.traps[i].until_ then
			local gone = newEvent(c, rules, "trap_removed", c.traps[i].ability, "expired")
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
-- Unlit and Mirrorwalk. Keep the Swing until the attack connects.
function Abilities.attackStarted(
	c: Caster,
	rules: Rules,
	now: number,
	opts: { heavy: boolean?, shot: boolean? }?
): (Swing, { Event })
	local out: { Event } = {}
	local swing: Swing = {
		heavy = (opts and opts.heavy) or false,
		shot = (opts and opts.shot) or false,
	}
	reveal(c, rules, now, out)
	for _, ev in Abilities.unbrace(c, rules, now, "attacked") do
		table.insert(out, ev)
	end
	return swing, out
end

-- Multiply damage on its way to this player by this.
function Abilities.takenMult(c: Caster, now: number): number
	return 1 + Abilities.stat(c, "damage_taken_pct", now) / 100
end

-- This player's attack hurt someone: it feeds the class's resource (Opportunist adds to it). After a kill also
-- call Abilities.killed.
function Abilities.hitLanded(c: Caster, hit: Hit)
	if not c.fighter.dead then
		local weak = hit.slowed or hit.staggered
		gain(c, c.powerPerHit + (if weak then Abilities.talent(c, "focus_on_hit") else 0))
	end
end

-- Vanish: a kill in darkness puts a Rogue straight back into Unlit, whatever its cooldown.
function Abilities.killed(c: Caster, rules: Rules, now: number): { Event }
	local out: { Event } = {}
	local vanishes = Abilities.talent(c, "unlit_after_kill") > 0 and c.equipped.rog_unlit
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
	if e.kind == "resource" then
		if e.stat == "stamina" then
			f.stamina = math.min(f.maxStamina, f.stamina + e.value)
		elseif e.stat == c.resource then
			gain(c, e.value)
		end
	elseif e.kind == "heal" or e.kind == "buff" or e.kind == "debuff" or e.stat == "root" then
		grant(c, e, now)
	elseif e.stat == "stagger" then
		Combat.stagger(f, rules.combat, e.duration * 1000, now)
		return Abilities.interrupt(c, rules, now, "stagger")
	elseif e.stat == "interrupt" then
		return Abilities.interrupt(c, rules, now, "interrupt")
	end
	return {}
end

return Abilities
