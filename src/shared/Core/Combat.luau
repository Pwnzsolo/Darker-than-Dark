--!strict
-- Melee combat rules (SPEC_M1_MELEE_COMBAT). Pure: no Roblox services. The server owns one Fighter per
-- character, calls Combat.update every simulation step, and turns client intents (attack, block, feint)
-- into calls here. Geometry (did the blade touch, is the defender facing the attacker, which zone) is
-- decided by the caller and passed in; everything numeric comes from Data/Combat.
-- Times are in milliseconds on the server clock.

local Combat = {}

export type Rules = {
	p: { [string]: number },
	attacks: { [string]: any },
}

export type Phase = "idle" | "windup" | "active" | "recovery" | "stagger"

export type Fighter = {
	health: number,
	maxHealth: number,
	stamina: number,
	maxStamina: number,
	regenPerS: number,
	armor: number,
	plate: boolean,
	team: string?,
	dead: boolean,
	zoneMult: { [string]: number }?, -- per-zone overrides (e.g. Hollowed take x2 to the head)

	phase: Phase,
	phaseEnd: number,
	attack: any?,
	chain: number,
	windupMs: number, -- how long the wind-up of the attack in progress is
	hitThisSwing: { [any]: boolean },

	blocking: boolean,
	blockSince: number,
	braced: boolean, -- Hold the Line: blows from the front are blocked, without a raised guard
	downUntil: number, -- knocked flat until then; the phase is "stagger"
	steadyUntil: number, -- players: no ability can stagger or fell them again before this (Core/Impact)

	-- perfect block (parry): an attack started before riposteUntil is a riposte, faster and harder
	riposteUntil: number,
	riposteAttack: any?, -- the attack row of the riposte in progress, if any

	-- set by Core/Abilities
	casting: boolean, -- no attacks or guard until the cast ends; a stagger or death clears it
	shield: number, -- damage a Ward still absorbs
	shieldUntil: number,
	undyingUntil: number, -- Last Light: health can't fall below 1 before this

	lastSpend: number,
	lastUpdate: number,
}

export type HitResult = {
	kind: "ignored" | "parried" | "blocked" | "guard_broken" | "hit" | "killed",
	damage: number,
}

export type FighterOpts = { armor: number?, plate: boolean?, team: string?, now: number? }

-- Build rules from the generated CombatRules and Attacks tables.
function Combat.rules(ruleRows: { any }, attackRows: { any }): Rules
	local r: Rules = { p = {}, attacks = {} }
	for _, row in ruleRows do
		r.p[row.param] = row.value
	end
	for _, a in attackRows do
		r.attacks[a.id] = a
	end
	return r
end

function Combat.newFighter(classRow: any, opts: FighterOpts?): Fighter
	local o: FighterOpts = opts or {}
	local now = o.now or 0
	return {
		health = classRow.base_health,
		maxHealth = classRow.base_health,
		-- classes have both stamina and a resource (Core/Abilities); monsters only name the one
		stamina = classRow.stamina_max or classRow.resource_max,
		maxStamina = classRow.stamina_max or classRow.resource_max,
		regenPerS = classRow.stamina_regen or classRow.resource_regen,
		armor = o.armor or 0,
		plate = o.plate or false,
		team = o.team,
		dead = false,
		zoneMult = nil,
		phase = "idle",
		phaseEnd = 0,
		attack = nil,
		chain = 0,
		windupMs = 0,
		hitThisSwing = {},
		blocking = false,
		blockSince = 0,
		braced = false,
		downUntil = -math.huge,
		steadyUntil = -math.huge,
		riposteUntil = -math.huge,
		riposteAttack = nil,
		casting = false,
		shield = 0,
		shieldUntil = 0,
		undyingUntil = 0,
		lastSpend = -math.huge,
		lastUpdate = now,
	}
end

local function spend(f: Fighter, rules: Rules, amount: number, now: number)
	local cost = amount * (if f.plate then rules.p.plate_stamina_mult else 1)
	f.stamina = math.max(0, f.stamina - cost)
	f.lastSpend = now
end

-- Spend stamina outside attacks (sprinting). Plate multiplier applies.
function Combat.spendStamina(f: Fighter, rules: Rules, amount: number, now: number)
	spend(f, rules, amount, now)
end

local function enter(f: Fighter, phase: Phase, endsAt: number)
	f.phase = phase
	f.phaseEnd = endsAt
end

-- Advance phases and regenerate stamina. Call every step (any rate; it catches up on missed phases).
function Combat.update(f: Fighter, rules: Rules, now: number)
	if f.dead then
		return
	end
	while f.phase ~= "idle" and now >= f.phaseEnd do
		local a = f.attack
		if f.phase == "windup" and a then
			enter(f, "active", f.phaseEnd + a.active_ms)
		elseif f.phase == "active" and a then
			enter(f, "recovery", f.phaseEnd + a.recovery_ms)
		else
			f.phase = "idle"
			f.attack = nil
			f.chain = 0
		end
	end
	local regenFrom = math.max(f.lastUpdate, f.lastSpend + rules.p.stamina_regen_delay_ms)
	if not f.blocking and not f.braced and now > regenFrom then
		f.stamina = math.min(f.maxStamina, f.stamina + f.regenPerS * (now - regenFrom) / 1000)
	end
	f.lastUpdate = now
end

-- Start an attack by id (e.g. "sword_light"). Lights chain from the end of another light's recovery.
-- `slower`: the wind-up takes this many times as long (Core/Pressure).
function Combat.startAttack(
	f: Fighter,
	rules: Rules,
	attackId: string,
	now: number,
	slower: number?
): (boolean, string?)
	local a = rules.attacks[attackId]
	if not a then
		return false, "unknown attack"
	end
	Combat.update(f, rules, now)
	if f.dead then
		return false, "dead"
	end
	if f.blocking then
		return false, "blocking"
	end
	if f.casting then
		return false, "casting"
	end
	local chaining = false
	if f.phase == "recovery" and f.attack and f.attack.kind == "light" and a.kind == "light" then
		chaining = f.phaseEnd - now <= f.attack.chain_window_ms and f.chain < 3
		if not chaining then
			return false, "busy"
		end
	elseif f.phase ~= "idle" then
		return false, "busy"
	end
	if a.kind ~= "light" and f.stamina <= 0 then
		return false, "no stamina"
	end
	spend(f, rules, a.stamina, now)
	f.attack = a
	f.chain = if chaining then f.chain + 1 else 1
	f.hitThisSwing = {}
	-- the counter after a perfect block winds up faster
	local riposte = now <= f.riposteUntil
	f.riposteAttack = if riposte then a else nil
	f.riposteUntil = if riposte then -math.huge else f.riposteUntil
	f.windupMs = a.windup_ms * (if riposte then rules.p.riposte_windup_mult or 1 else 1) * (slower or 1)
	enter(f, "windup", now + f.windupMs)
	return true, nil
end

-- Raise the guard. Not possible mid-swing (use feint) or with no stamina.
function Combat.startBlock(f: Fighter, rules: Rules, now: number): (boolean, string?)
	Combat.update(f, rules, now)
	if f.dead then
		return false, "dead"
	end
	if f.phase ~= "idle" or f.casting then
		return false, "busy"
	end
	if f.stamina <= 0 then
		return false, "no stamina"
	end
	if not f.blocking then
		f.blocking = true
		f.blockSince = now
	end
	return true, nil
end

function Combat.stopBlock(f: Fighter, rules: Rules, now: number)
	Combat.update(f, rules, now)
	if f.blocking then
		f.blocking = false
		f.lastSpend = math.max(f.lastSpend, now - rules.p.stamina_regen_delay_ms)
	end
end

-- Cancel a wind-up into a block.
function Combat.feint(f: Fighter, rules: Rules, now: number): (boolean, string?)
	Combat.update(f, rules, now)
	if f.phase ~= "windup" then
		return false, "not winding up"
	end
	spend(f, rules, rules.p.feint_stamina, now)
	f.phase = "idle"
	f.attack = nil
	f.chain = 0
	if f.stamina > 0 then
		f.blocking = true
		f.blockSince = now
	end
	return true, nil
end

-- The swing hit a wall or door frame: it stops and recovery gets longer.
function Combat.wallBounce(f: Fighter, rules: Rules, now: number)
	Combat.update(f, rules, now)
	local a = f.attack
	if f.phase == "active" and a then
		enter(f, "recovery", now + a.recovery_ms + rules.p.wall_bounce_recovery_ms)
		f.chain = 3 -- a bounced swing cannot chain
	end
end

function Combat.stagger(f: Fighter, rules: Rules, ms: number, now: number)
	Combat.update(f, rules, now)
	if f.dead or ms <= 0 then
		return
	end
	f.blocking = false
	f.braced = false
	f.casting = false
	f.attack = nil
	f.chain = 0
	enter(f, "stagger", math.max(now + ms, if f.phase == "stagger" then f.phaseEnd else 0))
end

-- A stagger spent on the floor.
function Combat.knockdown(f: Fighter, rules: Rules, ms: number, now: number)
	Combat.stagger(f, rules, ms, now)
	if not f.dead and ms > 0 then
		f.downUntil = math.max(f.downUntil, now + ms)
	end
end

-- Getting the weapon back up after an ability's blow: no attack or guard for a moment.
function Combat.recover(f: Fighter, ms: number, now: number)
	if not f.dead and f.phase == "idle" then
		f.attack = nil
		enter(f, "recovery", now + ms)
	end
end

-- Take damage that is already reduced by armour: a shield soaks first, then health.
local function wound(f: Fighter, damage: number, now: number): HitResult
	if now < f.shieldUntil then
		local soaked = math.min(f.shield, damage)
		f.shield -= soaked
		damage -= soaked
	end
	f.health -= damage
	if f.health < 1 and now < f.undyingUntil then
		f.health = 1
	end
	if f.health <= 0 then
		f.health = 0
		f.dead = true
		f.blocking = false
		f.braced = false
		f.casting = false
		f.phase = "idle"
		f.attack = nil
		return { kind = "killed", damage = damage }
	end
	return { kind = "hit", damage = damage }
end

function Combat.armorReduction(rules: Rules, armor: number): number
	if armor <= 0 then
		return 0
	end
	return math.min(rules.p.armor_cap, armor / (armor + rules.p.armor_k))
end

-- A blow of `raw` damage meets a guard. `parry`: a guard raised just in time turns it back on the attacker.
local function guard(
	rules: Rules,
	attacker: Fighter,
	defender: Fighter,
	raw: number,
	parry: boolean,
	now: number
): HitResult
	if parry and defender.blocking and now - defender.blockSince <= rules.p.parry_window_ms then
		local row = rules.attacks.parry
		Combat.stagger(attacker, rules, if row then row.stagger_ms else 600, now)
		defender.riposteUntil = now + (rules.p.riposte_window_ms or 0)
		return { kind = "parried", damage = 0 }
	end
	spend(defender, rules, raw * rules.p.block_stamina_per_damage, now)
	local chip = raw * rules.p.block_chip * (1 - Combat.armorReduction(rules, defender.armor))
	defender.health -= chip
	if defender.health <= 0 then
		defender.health = 0
		defender.dead = true
		return { kind = "killed", damage = chip }
	end
	if defender.stamina <= 0 then
		defender.blocking = false
		defender.braced = false
		return { kind = "guard_broken", damage = chip }
	end
	return { kind = "blocked", damage = chip }
end

local ZONE = { head = "zone_head", torso = "zone_torso", limb = "zone_limb" }

-- Resolve the attacker's active swing touching the defender.
-- hit.inFront: the attacker is inside the defender's block cone (caller checks block_cone_deg).
-- hit.direction: "left" | "right" | "overhead" | "thrust"; head hits only count for overhead and thrust.
function Combat.resolveHit(
	rules: Rules,
	attacker: Fighter,
	defender: Fighter,
	hit: {
		weaponDamage: number,
		zone: string,
		direction: string,
		inFront: boolean,
		now: number,
		-- A held hit (lag compensation, T-035): contact was claimed earlier with Combat.claimHit,
		-- and is judged now with the attack as it was then.
		held: any?,
		-- An arrow or bolt (Core/Projectile): a guard blocks it but cannot parry it.
		projectile: boolean?,
	}
): HitResult
	local now = hit.now
	Combat.update(attacker, rules, now)
	Combat.update(defender, rules, now)
	local a = hit.held or attacker.attack
	if hit.held then
		-- the swing already connected, so it still counts if the attacker died during the hold
		if defender.dead then
			return { kind = "ignored", damage = 0 }
		end
	else
		if
			attacker.dead
			or defender.dead
			or attacker.phase ~= "active"
			or not a
			or attacker.hitThisSwing[defender]
		then
			return { kind = "ignored", damage = 0 }
		end
		attacker.hitThisSwing[defender] = true
	end
	assert(a, "attack")

	local zone = hit.zone
	if zone == "head" and hit.direction ~= "overhead" and hit.direction ~= "thrust" then
		zone = "torso"
	end
	local override = defender.zoneMult and defender.zoneMult[zone]
	local mult = override or rules.p[ZONE[zone] or "zone_torso"]
	if attacker.team ~= nil and attacker.team == defender.team then
		mult *= rules.p.friendly_fire
	end
	local raw = hit.weaponDamage * a.damage_mult * mult
	if attacker.riposteAttack ~= nil and attacker.riposteAttack == a then
		raw *= rules.p.riposte_damage_mult or 1
	end

	if (defender.blocking or defender.braced) and hit.inFront then
		return guard(rules, attacker, defender, raw, not hit.projectile, now)
	end

	local damage = raw * (1 - Combat.armorReduction(rules, defender.armor))
	local result = wound(defender, damage, now)
	if result.kind == "hit" and a.stagger_ms > 0 then
		Combat.stagger(defender, rules, a.stagger_ms, now)
	end
	return result
end

-- Damage that isn't a swing or a projectile (an ability around its caster): no zone and no guard, but
-- armour and shields count.
function Combat.hurt(rules: Rules, f: Fighter, amount: number, now: number): HitResult
	Combat.update(f, rules, now)
	if f.dead then
		return { kind = "ignored", damage = 0 }
	end
	return wound(f, amount * (1 - Combat.armorReduction(rules, f.armor)), now)
end

-- An ability's blow (Cleave, Skull Crusher): a guard in front blocks it like a swing, and a perfect block turns
-- it back if `parry`. One that breaks guards goes through any other guard at full force.
function Combat.strike(
	rules: Rules,
	attacker: Fighter,
	defender: Fighter,
	hit: {
		damage: number,
		inFront: boolean,
		breaksGuard: boolean?,
		parry: boolean?,
		now: number,
	}
): HitResult
	local now = hit.now
	Combat.update(attacker, rules, now)
	Combat.update(defender, rules, now)
	if defender.dead then
		return { kind = "ignored", damage = 0 }
	end
	if hit.inFront and (defender.blocking or defender.braced) then
		local perfect = hit.parry == true
			and defender.blocking
			and now - defender.blockSince <= rules.p.parry_window_ms
		if perfect or not hit.breaksGuard then
			return guard(rules, attacker, defender, hit.damage, hit.parry == true, now)
		end
		defender.blocking, defender.braced = false, false
		local through = Combat.hurt(rules, defender, hit.damage, now)
		return {
			kind = if through.kind == "killed" then "killed" else "guard_broken",
			damage = through.damage,
		}
	end
	return Combat.hurt(rules, defender, hit.damage, now)
end

-- Claim contact with a defender for this swing without judging it yet (it will be judged later with
-- resolveHit{held = attack}). Returns the attack to hold, or nil if this swing can't hit them.
function Combat.claimHit(rules: Rules, attacker: Fighter, defender: Fighter, now: number): any?
	Combat.update(attacker, rules, now)
	local a = attacker.attack
	if
		attacker.dead
		or defender.dead
		or attacker.phase ~= "active"
		or not a
		or attacker.hitThisSwing[defender]
	then
		return nil
	end
	attacker.hitThisSwing[defender] = true
	return a
end

return Combat
