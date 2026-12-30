local Combat = require("../../src/shared/Core/Combat")
local Abilities = require("../../src/shared/Core/Abilities")
local G = "../../src/shared/Data/Generated/"
local classRows = require(G .. "Classes/Classes")
local abilityRows = require(G .. "Classes/Abilities")
local combat = Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
local rules = Abilities.rules(
	abilityRows,
	require(G .. "Classes/Effects"),
	require(G .. "Classes/Talents"),
	require(G .. "Classes/TalentEffects"),
	require(G .. "Classes/ClassRules"),
	combat
)

local DARK = { dark = true, slow = true }
local LIT = { dark = false, slow = true }

local function class(id: string): any
	for _, c in classRows do
		if c.id == id then
			return c
		end
	end
	error("no class " .. id)
end

local function caster(classId: string, abilities: { string }, talents: { string }?, fighterOpts: any?): any
	local row = class(classId)
	local c, err = Abilities.new(rules, row, Combat.newFighter(row, fighterOpts), abilities, talents or {})
	assert(c, err)
	return c
end

-- A caster with this ultimate, fully charged.
local function charged(classId: string, ultimate: string, abilities: { string }?): any
	local row = class(classId)
	local c: any, err = Abilities.new(rules, row, Combat.newFighter(row), abilities or {}, {}, ultimate)
	assert(c, err)
	c.charge = 100
	return c
end

-- Use an ability and run its cast to the end. Returns the last event and the time.
local function use(c: any, id: string, now: number, opts: any?): (any, number)
	assert(Abilities.start(c, rules, id, now, opts))
	local at = now + rules.abilities[id].cast_ms
	local events = Abilities.update(c, rules, at)
	return events[#events], at
end

local function effect(ev: any, stat: string): any
	for _, e in ev.effects do
		if e.stat == stat then
			return e
		end
	end
	error(ev.ability .. " has no effect " .. stat)
end

local function near(T: any, got: number, want: number, msg: string?)
	T.ok(math.abs(got - want) < 1e-6, string.format("%s: expected %s, got %s", msg or "", want, got))
end

return function(T)
	-- Rules shared by every class ------------------------------------------------------------------

	T.test("abilities: loadouts respect class, slots and duplicates", function()
		local w = class("warrior")
		local function try(abilities, talents)
			return (Abilities.new(rules, w, Combat.newFighter(w), abilities, talents or {}))
		end
		T.ok(try({ "war_brace", "war_cleave", "war_war_cry" }, { "war_blood_rush", "war_cleave_reap" }))
		local five = { "war_brace", "war_cleave", "war_war_cry", "war_crush", "war_shield_charge" }
		T.eq(try(five), nil, "4 slots")
		T.eq(try({ "war_standfast" }), nil, "an ultimate is not an ability")
		for ultimate, fine in
			{ war_standfast = true, war_cleave = false, mag_false_dawn = false, war_x = false }
		do
			local c = Abilities.new(rules, w, Combat.newFighter(w), {}, {}, ultimate)
			T.eq(c ~= nil, fine, ultimate)
		end
		T.eq(try({ "mag_firebolt" }), nil, "other class")
		T.eq(try({ "war_brace", "war_brace" }), nil, "duplicate")
		T.eq(try({ "war_nothing" }), nil, "unknown")
		T.eq(try({}, { "rog_venom" }), nil, "other class's talent")
		T.eq(try({}, { "war_blood_rush", "war_blood_rush" }), nil, "twice the same talent")
		T.eq(try({}, { "war_cleave_reap", "war_cleave_whirl" }), nil, "one talent for each ability")
		T.eq(Abilities.checkTalents({ "war_blood_rush" }, rules, "warrior", 0), "too many talents")
	end)

	T.test("abilities: every ability can be used, costs what its data says and then cools down", function()
		for _, a in abilityRows do
			local ult = a.slot == "ultimate"
			local c = if ult then charged(a.class, a.id) else caster(a.class, { a.id })
			local mode = rules.effects[a.id][1].mode
			Abilities.update(c, rules, 0, DARK)
			local stance = a.kind == "stance" or a.kind == "toggle"
			local at = a.cast_ms
			assert(Abilities.start(c, rules, a.id, 0, { mode = if mode ~= "" then mode else nil, ammo = 5 }))
			local paid = if stance or ult or a.cost_resource == "ammo" then 0 else a.cost
			local have, most = Abilities.resource(c)
			near(T, most - have, paid, a.id .. " cost")
			local ev: any = nil
			for _, x in Abilities.update(c, rules, at) do
				ev = if x.ability == a.id then x else ev
			end
			T.eq(ev.kind, if stance then "stance_start" else "release", a.id)
			T.ok(#ev.effects > 0, a.id)
			if ult then
				T.eq((select(2, Abilities.start(c, rules, a.id, at + 60000))), "not charged", a.id)
			elseif not stance then
				T.eq(ev.ammo, if a.cost_resource == "ammo" then a.cost else 0, a.id)
				T.eq(Abilities.cooldownLeft(c, a.id, at), a.cooldown_s * 1000, a.id)
				local ok, why = Abilities.start(c, rules, a.id, at + 1000, { mode = ev.mode, ammo = 5 })
				T.eq(ok, false)
				T.eq(why, "cooldown", a.id)
			end
		end
	end)

	T.test(
		"abilities: nothing comes out before the cast ends, and casting blocks attack and guard",
		function()
			local c = caster("mage", { "mag_firebolt" })
			assert(Abilities.start(c, rules, "mag_firebolt", 0))
			local ms = rules.abilities.mag_firebolt.cast_ms
			T.eq(#Abilities.update(c, rules, ms - 1), 0)
			T.eq((Combat.startAttack(c.fighter, combat, "dagger_light", ms - 1)), false)
			T.eq((Combat.startBlock(c.fighter, combat, ms - 1)), false)
			T.eq(#Abilities.update(c, rules, ms), 1)
			T.eq((Combat.startAttack(c.fighter, combat, "dagger_light", ms + 1)), true)
		end
	)

	T.test("abilities: refused while busy, blocking, dead, broke or not equipped", function()
		local c = caster("warrior", { "war_cleave", "war_shield_charge" })
		local function why(now: number)
			return (select(2, Abilities.start(c, rules, "war_cleave", now)))
		end
		T.eq((select(2, Abilities.start(c, rules, "war_brace", 0))), "not equipped")
		Combat.startAttack(c.fighter, combat, "sword_light", 0)
		T.eq(why(1), "busy")
		Combat.startBlock(c.fighter, combat, 5000)
		T.eq(why(5001), "blocking")
		Combat.stopBlock(c.fighter, combat, 5002)
		c.fighter.stamina = 19
		c.fighter.lastSpend = 5002
		T.eq(why(5003), "no stamina")
		c.fighter.dead = true
		T.eq(why(9000), "dead")
	end)

	T.test("abilities: a hit breaks a long cast, which is refunded but goes on cooldown", function()
		local c = caster("mage", { "mag_chain_lightning" })
		assert(Abilities.start(c, rules, "mag_chain_lightning", 0))
		T.eq(c.power, 4)
		T.eq(c.fighter.stamina, 100, "spells don't tire a Mage")
		T.eq(#Abilities.tookHit(c, rules, { kind = "hit", damage = 0 }, 400), 0, "fully absorbed")
		local events = Abilities.tookHit(c, rules, { kind = "hit", damage = 5 }, 500)
		T.eq(events[1].kind, "interrupted")
		T.eq(c.power, 6)
		T.eq(c.fighter.casting, false)
		T.eq(#Abilities.update(c, rules, 900), 0, "no lightning")
		T.eq(Abilities.cooldownLeft(c, "mag_chain_lightning", 500), 12000)
	end)

	T.test("abilities: a plain hit does not break a short cast, a stagger does", function()
		for _, staggered in { false, true } do
			local c = caster("warrior", { "war_shield_charge" })
			assert(Abilities.start(c, rules, "war_shield_charge", 0))
			T.eq(#Abilities.tookHit(c, rules, { kind = "hit", damage = 5 }, 50), 0)
			if staggered then
				Combat.stagger(c.fighter, combat, 400, 50)
			end
			local events = Abilities.update(c, rules, 150)
			T.eq(#events, 1)
			T.eq(events[1].kind, if staggered then "interrupted" else "release")
		end
	end)

	T.test("abilities: a stagger that ended between two updates still breaks the cast", function()
		local c = caster("mage", { "mag_flame_wall" })
		assert(Abilities.start(c, rules, "mag_flame_wall", 0))
		Combat.stagger(c.fighter, combat, 100, 10)
		T.eq(Abilities.update(c, rules, 1100)[1].kind, "interrupted")
	end)

	T.test("abilities: letting go of a cast costs nothing; dying drops it", function()
		local c = caster("mage", { "mag_firebolt" })
		assert(Abilities.start(c, rules, "mag_firebolt", 0))
		T.eq(Abilities.cancel(c), true)
		T.eq(c.power, 6)
		assert(Abilities.start(c, rules, "mag_firebolt", 1))
		c.fighter.dead = true
		local events = Abilities.update(c, rules, 2000)
		T.eq(#events, 1)
		T.eq(events[1].reason, "dead")
	end)

	T.test("abilities: effects on one stat do not add up, and run out", function()
		local c = caster("rogue", {})
		local function slow(ability: string, value: number, duration: number)
			Abilities.receive(c, rules, {
				ability = ability,
				when = "hit",
				target = "enemy",
				kind = "debuff",
				stat = "slow_pct",
				value = value,
				duration = duration,
				radius = 0,
			}, 0)
		end
		slow("mag_frost_lance", 40, 3)
		slow("rng_pinning_shot", 50, 1)
		T.eq(Abilities.stat(c, "slow_pct", 500), 50)
		T.eq(Abilities.stat(c, "slow_pct", 1500), 40)
		T.eq(Abilities.stat(c, "slow_pct", 3000), 0)
	end)

	-- Ultimates ------------------------------------------------------------------------------------

	T.test("ultimates: charge comes from fighting and time, and stops when full", function()
		local c = charged("warrior", "war_standfast")
		c.charge = 0
		T.eq((select(2, Abilities.start(c, rules, "war_standfast", 0))), "not charged")
		Abilities.gainCharge(c, rules, 100, 0)
		near(T, Abilities.charge(c), 0.15)
		Abilities.gainCharge(c, rules, 0, 100)
		near(T, Abilities.charge(c), 0.35)
		Abilities.update(c, rules, 100000)
		near(T, Abilities.charge(c), 0.5, "15 more in 100 s")
		Abilities.gainCharge(c, rules, 9999, 0)
		T.eq(Abilities.charge(c), 1)
		Abilities.update(c, rules, 200000)
		T.eq(Abilities.charge(c), 1)
		local minutes = 100 / rules.p.ult_charge_per_s / 60
		T.ok(minutes > 10 and minutes < 14, "a 28-minute raid gives about two without a fight")
	end)

	T.test("ultimates: using one empties the charge; nothing charges without one equipped", function()
		local c = charged("ranger", "rng_long_hunt")
		local ev = use(c, "rng_long_hunt", 0)
		T.eq(effect(ev, "reveal_moving").radius, 35)
		T.ok(Abilities.charge(c) < 0.01)
		c = caster("ranger", { "rng_snare" })
		Abilities.gainCharge(c, rules, 500, 500)
		Abilities.update(c, rules, 100000)
		T.eq(Abilities.charge(c), 0)
	end)

	T.test("ultimates: a broken cast keeps its charge but waits; death loses it", function()
		local c = charged("mage", "mag_false_dawn")
		assert(Abilities.start(c, rules, "mag_false_dawn", 0))
		T.ok(Abilities.charge(c) == 0, "taken at the start")
		T.eq(Abilities.tookHit(c, rules, { kind = "hit", damage = 5 }, 500)[1].kind, "interrupted")
		T.eq(Abilities.charge(c), 1)
		T.eq((select(2, Abilities.start(c, rules, "mag_false_dawn", 600))), "cooldown")
		assert(Abilities.start(c, rules, "mag_false_dawn", 10500))
		T.eq(Abilities.cancel(c), true)
		T.eq(Abilities.charge(c), 1, "letting go is free")
		assert(Abilities.start(c, rules, "mag_false_dawn", 10600))
		c.fighter.dead = true
		Abilities.gainCharge(c, rules, 100, 100)
		Abilities.update(c, rules, 11000)
		T.eq(Abilities.charge(c), 0)
	end)

	T.test("ultimates: Standfast shields the Warrior and allies, and draws monsters", function()
		local c, ally = charged("warrior", "war_standfast"), caster("mage", {})
		local ev, t = use(c, "war_standfast", 0)
		T.eq(c.fighter.shield, 50)
		T.eq(c.fighter.shieldUntil, t + 10000)
		for _, e in ev.effects do
			if e.target == "allies" then
				Abilities.receive(ally, rules, e, t)
			end
		end
		T.eq(ally.fighter.shield, 50)
		T.eq(effect(ev, "taunt").radius, 8)
	end)

	T.test("shields: a weaker one never replaces a stronger one that still holds", function()
		local ally = caster("mage", {})
		local function shield(value: number, now: number)
			local e: any = { ability = "x", when = "cast", target = "ally", kind = "buff", stat = "absorb" }
			e.value, e.duration, e.radius = value, 8, 0
			Abilities.receive(ally, rules, e, now)
			return ally.fighter.shield
		end
		T.eq(shield(60, 0), 60)
		T.eq(shield(50, 1000), 60)
		ally.fighter.shield = 10
		T.eq(shield(50, 2000), 50, "mostly used up")
		ally.fighter.shield = 60
		T.eq(shield(50, 20000), 50, "run out")
	end)

	T.test("ultimates: Mirrorwalk hides in light and on the run until it ends or you attack", function()
		local RUN = { dark = false, slow = false }
		for _, attack in { false, true } do
			local c = charged("rogue", "rog_mirrorwalk", { "rog_ambush" })
			Abilities.update(c, rules, 0, RUN)
			local ev, t = use(c, "rog_mirrorwalk", 0)
			T.eq(effect(ev, "decoy").value, 3)
			T.eq(Abilities.hidden(c), true)
			if attack then
				Abilities.attackStarted(c, rules, t + 100)
			else
				Abilities.update(c, rules, t + 2999, RUN)
				T.eq(Abilities.hidden(c), true)
				Abilities.update(c, rules, t + 3000, RUN)
			end
			T.eq(Abilities.hidden(c), false)
		end
	end)

	T.test("ultimates: none is a damage multiplier, and none holds a player for more than 2 s", function()
		for _, a in abilityRows do
			if a.slot == "ultimate" then
				for _, e in rules.effects[a.id] do
					T.ok(not string.find(e.stat, "damage_mult") and e.stat ~= "heavy_damage_pct", a.id)
					T.ok((e.stat ~= "root" and e.stat ~= "stagger") or e.duration_s <= 2, a.id)
				end
			end
		end
	end)

	-- Warrior --------------------------------------------------------------------------------------

	T.test("warrior: Hold the Line braces the front, drains stamina, and ends when pressed again", function()
		local c = caster("warrior", { "war_hold_the_line" })
		local ev, t = use(c, "war_hold_the_line", 0)
		T.eq(effect(ev, "knockback").when, "contact")
		T.eq(c.fighter.braced, true)
		Abilities.update(c, rules, t + 1000)
		near(T, c.fighter.stamina, 90)
		T.ok(Abilities.stat(c, "walk_only", t + 1000) > 0)
		assert(Abilities.start(c, rules, "war_hold_the_line", t + 1000))
		T.eq(Abilities.update(c, rules, t + 1000)[1].kind, "stance_end")
		T.eq(c.fighter.braced, false)
		T.eq(Abilities.cooldownLeft(c, "war_hold_the_line", t + 1000), 8000, "cools down from the end")
	end)

	T.test("warrior: Hold the Line ends on exhaustion, a stagger, a swing or a roll", function()
		local function planted(): (any, number)
			local c = caster("warrior", { "war_hold_the_line" })
			local _, t = use(c, "war_hold_the_line", 0)
			return c, t
		end
		local c, t = planted()
		T.eq(Abilities.update(c, rules, t + 10500)[1].reason, "exhausted")
		T.eq(c.fighter.braced, false)
		c, t = planted()
		Combat.stagger(c.fighter, combat, 400, t)
		T.eq(Abilities.update(c, rules, t + 50)[1].reason, "stagger")
		c, t = planted()
		assert(Combat.startAttack(c.fighter, combat, "sword_light", t))
		local _, events = Abilities.attackStarted(c, rules, t)
		T.eq(events[1].reason, "attacked")
		T.eq(c.fighter.braced, false)
		c, t = planted()
		T.eq(Abilities.unbrace(c, rules, t, "rolled")[1].reason, "rolled")
		T.eq(#Abilities.unbrace(c, rules, t, "rolled"), 0)
	end)

	T.test("warrior: Shield Charge staggers whoever it hits for 700 ms", function()
		local c, foe = caster("warrior", { "war_shield_charge" }), caster("mage", { "mag_firebolt" })
		local ev, t = use(c, "war_shield_charge", 0)
		T.eq(ev.range, 8)
		assert(Abilities.start(foe, rules, "mag_firebolt", t))
		T.eq(Abilities.receive(foe, rules, effect(ev, "stagger"), t)[1].kind, "interrupted")
		T.eq(foe.fighter.phase, "stagger")
		T.eq(foe.fighter.phaseEnd, t + 700)
	end)

	T.test(
		"warrior: Brace and War Cry describe their effects; War Cry gives stamina, not Resonance",
		function()
			local c = caster("warrior", { "war_brace", "war_war_cry" })
			local ev, t = use(c, "war_brace", 0)
			T.eq(effect(ev, "bar_door").duration, 20)
			ev = use(c, "war_war_cry", t)
			T.eq(effect(ev, "taunt").duration, 6)
			T.eq(effect(ev, "taunt").radius, 10)
			local ranger, mage = caster("ranger", {}), caster("mage", {})
			ranger.fighter.stamina, mage.fighter.stamina, mage.power = 50, 50, 2
			Abilities.receive(ranger, rules, effect(ev, "stamina"), t)
			Abilities.receive(mage, rules, effect(ev, "stamina"), t)
			T.eq(ranger.fighter.stamina, 70)
			T.eq(mage.fighter.stamina, 70, "everyone has stamina")
			T.eq(mage.power, 2, "a Mage's Resonance is not stamina")
		end
	)

	T.test("warrior: hits don't break a blow being wound up, a stagger does", function()
		for _, id in { "war_cleave", "war_crush", "war_groundbreaker" } do
			for _, staggered in { false, true } do
				local ult = rules.abilities[id].slot == "ultimate"
				local c = if ult then charged("warrior", id) else caster("warrior", { id })
				assert(Abilities.start(c, rules, id, 0))
				T.eq(#Abilities.tookHit(c, rules, { kind = "hit", damage = 20 }, 100), 0, id)
				if staggered then
					Combat.stagger(c.fighter, combat, 200, 100)
				end
				local ev = Abilities.update(c, rules, rules.abilities[id].cast_ms)[1]
				T.eq(ev.kind, if staggered then "interrupted" else "release", id)
			end
		end
	end)

	T.test("warrior: a blow leaves the Warrior open for a moment", function()
		local c = caster("warrior", { "war_crush" })
		local ev, t = use(c, "war_crush", 0)
		T.eq(effect(ev, "guard_break").value, 1)
		T.eq(effect(ev, "knockdown").duration, 1.2)
		T.eq(c.fighter.phase, "recovery")
		T.eq((Combat.startAttack(c.fighter, combat, "sword_light", t + 100)), false)
		T.eq((Combat.startBlock(c.fighter, combat, t + 100)), false)
		T.eq((Combat.startBlock(c.fighter, combat, t + rules.p.strike_recovery_ms)), true)
	end)

	T.test(
		"warrior: every starting ability moves or blocks someone, and none only changes a number",
		function()
			for _, id in
				{ "war_hold_the_line", "war_shield_charge", "war_cleave", "war_crush", "war_groundbreaker" }
			do
				local moves = false
				for _, e in rules.effects[id] do
					moves = moves or e.stat == "knockback"
					T.ok(not string.find(e.stat, "taken_pct") and not string.find(e.stat, "damage_pct"), id)
				end
				T.ok(moves, id)
			end
		end
	)

	T.test("warrior: plate raises ability costs", function()
		local c = caster("warrior", { "war_cleave" }, {}, { plate = true })
		use(c, "war_cleave", 0)
		near(T, c.fighter.stamina, 100 - 25 * 1.2)
	end)

	-- Talents --------------------------------------------------------------------------------------

	-- What a caster's ability comes to, as text.
	local function shape(c: any, id: string): string
		local out = {}
		for _, name in { "cost", "cooldown_s", "range_m", "duration_s", "arc_deg" } do
			table.insert(out, tostring(Abilities.field(c, rules, id, name)))
		end
		local modes: { [string]: boolean } = {}
		for _, row in rules.effects[id] do
			modes[row.mode] = true
		end
		for mode in modes do
			for _, e in Abilities.effects(c, rules, id, mode) do
				table.insert(out, `{mode} {e.when} {e.target} {e.stat} {e.value} {e.duration} {e.radius}`)
			end
		end
		table.sort(out)
		return table.concat(out, "\n")
	end

	T.test("talents: every one on an ability changes it, and only it", function()
		for id, t in rules.talents do
			if t.ability == "" then
				continue
			end
			local with, without = caster(t.class, {}, { id }), caster(t.class, {})
			if t.stat == "" then
				T.ok(shape(with, t.ability) ~= shape(without, t.ability), id .. " changes nothing")
			else
				T.eq(Abilities.talent(with, t.stat), t.value, id)
			end
			for _, a in abilityRows do
				if a.class == t.class and a.id ~= t.ability then
					T.eq(shape(with, a.id), shape(without, a.id), id .. " also changes " .. a.id)
				end
			end
		end
	end)

	T.test(
		"talents: with any of them, nothing holds a player over 2 s, and everything still does something",
		function()
			local holds = { stagger = true, knockdown = true, root = true, pin = true }
			for id, t in rules.talents do
				if t.ability == "" then
					continue
				end
				local c = caster(t.class, {}, { id })
				for _, row in rules.effects[t.ability] do
					local effects = Abilities.effects(c, rules, t.ability, row.mode)
					T.ok(#effects > 0, id)
					for _, e in effects do
						T.ok(
							not holds[e.stat] or (e.duration > 0 and e.duration <= 2),
							`{id}: {e.stat} {e.duration}`
						)
					end
				end
			end
		end
	)

	T.test("talents: cost, wait and reach follow the talent when the ability is used", function()
		local c = caster(
			"warrior",
			{ "war_shield_charge", "war_hold_the_line" },
			{ "war_charge_full_tilt", "war_line_advance" }
		)
		local ev, t = use(c, "war_shield_charge", 0)
		near(T, ev.range, 12)
		near(T, Abilities.cooldownLeft(c, "war_shield_charge", t), 14000 * 1.2)
		c.fighter.stamina = 100
		_, t = use(c, "war_hold_the_line", t)
		T.eq(Abilities.stat(c, "walk_only", t), 0, "Moving Wall lets you run")
		local before = c.fighter.stamina
		Abilities.update(c, rules, t + 1000)
		near(T, before - c.fighter.stamina, 17)
		c = caster("cleric", {}, { "cle_rebuke_round" })
		T.eq(Abilities.field(c, rules, "cle_rebuke", "arc_deg"), 360)
		T.eq(Abilities.field(caster("cleric", {}), rules, "cle_rebuke", "arc_deg"), 90)
	end)

	T.test("abilities: hurrying takes seconds off every wait, never below ready", function()
		local c = caster("warrior", { "war_cleave", "war_shield_charge" })
		local _, t = use(c, "war_cleave", 0)
		Abilities.hurry(c, 4)
		near(T, Abilities.cooldownLeft(c, "war_cleave", t), 4000)
		T.eq(Abilities.cooldownLeft(c, "war_shield_charge", t), 0)
		Abilities.hurry(c, 9)
		T.eq(Abilities.cooldownLeft(c, "war_cleave", t), 0)
	end)

	T.test("talents: Ghost Strike hides the Rogue after the stab, not during it", function()
		local c = caster("rogue", { "rog_ambush" }, { "rog_ambush_ghost" })
		Abilities.update(c, rules, 0, LIT)
		local ev, t = use(c, "rog_ambush", 0)
		T.eq(ev.hidden, false, "seen while stabbing")
		T.eq(Abilities.hidden(c), true)
		Abilities.update(c, rules, t + 1600)
		T.eq(Abilities.hidden(c), false)
	end)

	-- Mage -----------------------------------------------------------------------------------------

	T.test("mage: Kindle hangs a light or bursts one, and needs to be told which", function()
		local c = caster("mage", { "mag_kindle" })
		c.powerRegen = 0
		T.eq((select(2, Abilities.start(c, rules, "mag_kindle", 0))), "unknown mode")
		local ev, t = use(c, "mag_kindle", 0, { mode = "light" })
		T.eq(effect(ev, "light").duration, 12)
		T.eq(#ev.effects, 2, "harms nobody")
		near(T, c.power, 5, "one point")
		ev = use(c, "mag_kindle", t + 8000, { mode = "burst" })
		T.eq(effect(ev, "knockback").value, 3)
		T.eq(effect(ev, "fire").target, "enemies")
		T.eq(effect(ev, "snuff").value, 1, "the light it burst is gone")
	end)

	T.test("mage: Resonance runs out, comes back slowly, and faster by hitting", function()
		local c = caster("mage", { "mag_firebolt" })
		c.power = 1
		local _, t = use(c, "mag_firebolt", 0)
		t += 3000
		Abilities.update(c, rules, t)
		T.eq((select(2, Abilities.start(c, rules, "mag_firebolt", t))), "no resonance")
		for _ = 1, 3 do
			Abilities.hitLanded(c, {})
		end
		T.eq((Abilities.start(c, rules, "mag_firebolt", t)), true, "three hits pay for a spell")
		c = caster("mage", {})
		c.power = 0
		Abilities.update(c, rules, 30000)
		near(T, c.power, class("mage").resource_regen * 30)
	end)

	T.test("mage: Firebolt, Flame Wall, Frost Lance and Chain Lightning carry their numbers", function()
		local c = caster("mage", { "mag_firebolt", "mag_flame_wall", "mag_frost_lance" })
		local ev, t = use(c, "mag_firebolt", 0)
		T.eq(effect(ev, "fire").value, 30)
		T.eq(effect(ev, "burn_per_s").value * effect(ev, "burn_per_s").duration, 16)
		ev, t = use(c, "mag_flame_wall", t)
		T.eq(effect(ev, "fire").when, "zone")
		T.eq(effect(ev, "sight_block").duration, 6)
		ev = use(c, "mag_frost_lance", t)
		T.eq(effect(ev, "frost").value, 24)
		T.eq(effect(ev, "slow_pct").value, 40)
		T.eq(effect(ev, "root").duration, 1)
		c = caster("mage", { "mag_chain_lightning" })
		ev = use(c, "mag_chain_lightning", 0)
		T.eq(effect(ev, "lightning").value, 28)
		T.eq(effect(ev, "chain_targets").value, 2)
		T.eq(effect(ev, "damage_mult").value, 1.5)
	end)

	T.test("mage: talents change the spells they name", function()
		local c = caster(
			"mage",
			{ "mag_firebolt", "mag_chain_lightning", "mag_kindle" },
			{ "mag_firebolt_pool", "mag_chain_web", "mag_kindle_lantern", "mag_deep_reserves" }
		)
		T.eq(c.power, 7)
		T.eq(c.maxPower, 7)
		local ev, t = use(c, "mag_firebolt", 0)
		for _, e in ev.effects do
			T.ok(e.stat ~= "knockback", "Burning Ground no longer throws")
		end
		ev, t = use(c, "mag_chain_lightning", t)
		T.eq(effect(ev, "chain_targets").value, 4)
		near(T, effect(ev, "lightning").value, 21)
		T.eq(effect(use(c, "mag_kindle", t, { mode = "light" }), "light").duration, 24)
	end)

	T.test("mage: Ward soaks 60 damage in combat for 8 s, or makes a dome", function()
		local c, ally = caster("mage", { "mag_ward" }), caster("rogue", {})
		local ev, t = use(c, "mag_ward", 0, { mode = "ally" })
		Abilities.receive(ally, rules, effect(ev, "absorb"), t)
		local function strike(damage: number, now: number): any
			local foe = Combat.newFighter(class("warrior"), { now = now })
			assert(Combat.startAttack(foe, combat, "sword_light", now - 280))
			local h =
				{ weaponDamage = damage, zone = "torso", direction = "left", inFront = false, now = now }
			return Combat.resolveHit(combat, foe, ally.fighter, h)
		end
		T.eq(strike(40, t + 1000).damage, 0)
		T.eq(ally.fighter.health, 95)
		T.eq(strike(40, t + 2000).damage, 20, "the rest gets through")
		Abilities.receive(ally, rules, effect(ev, "absorb"), t)
		T.eq(strike(40, t + 8000).damage, 40, "expired")
		ev = use(c, "mag_ward", t + 16000, { mode = "dome" })
		T.eq(effect(ev, "projectile_dome").radius, 5)
	end)

	-- Rogue ----------------------------------------------------------------------------------------

	T.test("rogue: Unlit needs darkness, hides only while slow, and builds Focus while hidden", function()
		local c = caster("rogue", { "rog_unlit" })
		Abilities.update(c, rules, 0, LIT)
		T.eq((select(2, Abilities.start(c, rules, "rog_unlit", 0))), "in light")
		Abilities.update(c, rules, 1, DARK)
		c.power, c.powerRegen = 0, 0
		local _, t = use(c, "rog_unlit", 1)
		T.eq(Abilities.hidden(c), true)
		Abilities.update(c, rules, t + 2000)
		near(T, c.power, 2 * rules.p.unlit_focus_per_s)
		Abilities.update(c, rules, t + 3000, { dark = true, slow = false })
		T.eq(Abilities.hidden(c), false, "running")
		near(T, c.power, 2 * rules.p.unlit_focus_per_s)
		Abilities.update(c, rules, t + 3100, DARK)
		T.eq(Abilities.hidden(c), true, "slows down again")
	end)

	T.test("rogue: light or attacking breaks Unlit", function()
		local c = caster("rogue", { "rog_unlit" })
		Abilities.update(c, rules, 0, DARK)
		local _, t = use(c, "rog_unlit", 0)
		T.eq(Abilities.update(c, rules, t + 10, LIT)[1].reason, "light")
		t += 5000
		Abilities.update(c, rules, t, DARK)
		_, t = use(c, "rog_unlit", t)
		local _, events = Abilities.attackStarted(c, rules, t)
		T.eq(events[1].reason, "attacked")
		T.eq(Abilities.hidden(c), false)
		-- stepping into light during the cast wastes it
		t += 5000
		assert(Abilities.start(c, rules, "rog_unlit", t))
		T.eq(Abilities.update(c, rules, t + 300, LIT)[1].kind, "interrupted")
	end)

	T.test("rogue: Ambush drops whoever it takes from behind or out of hiding", function()
		local c = caster("rogue", { "rog_unlit", "rog_ambush" })
		Abilities.update(c, rules, 0, DARK)
		local _, t = use(c, "rog_unlit", 0)
		assert(Abilities.start(c, rules, "rog_ambush", t))
		local events = Abilities.update(c, rules, t + rules.abilities.rog_ambush.cast_ms)
		T.eq(events[1].kind, "release")
		T.eq(events[1].hidden, true, "still hidden as it goes in")
		T.eq(events[2].kind, "stance_end", "and seen after it")
		T.eq(Abilities.hidden(c), false)
		local behind = {}
		for _, e in events[1].effects do
			if e.when == "backstab" then
				behind[e.stat] = e
			end
		end
		T.eq(behind.knockdown.duration, 1.2)
		T.ok(behind.weapon_pct.value > 0)
		c.power = 100
		T.eq((use(c, "rog_ambush", t + 30000)).hidden, false, "in the open")
	end)

	T.test("rogue: an Ambush from hiding with the best dagger leaves a Mage above 40% health", function()
		local pct, dagger = 0, 0
		for _, e in rules.effects.rog_ambush do
			pct += if e.stat == "weapon_pct" then e.value else 0
		end
		for _, item in require(G .. "Items/ItemTemplates") do
			if item.family == "dagger" then
				dagger = math.max(dagger, item.damage)
			end
		end
		local most = dagger * pct / 100
		T.ok(dagger > 0 and most <= class("mage").base_health * 0.6, most .. " damage")
	end)

	T.test("rogue: Slip Through cuts everyone on the way, and a held Rogue can't dash", function()
		local c = caster("rogue", { "rog_slip" })
		local ev, t = use(c, "rog_slip", 0)
		T.eq(effect(ev, "pierce").value, 1)
		T.eq(effect(ev, "weapon_pct").when, "hit")
		Abilities.receive(c, rules, {
			ability = "rng_snare",
			when = "trap",
			target = "enemy",
			kind = "control",
			stat = "root",
			value = 1,
			duration = 2,
			radius = 1,
		}, t + 20000)
		T.eq((select(2, Abilities.start(c, rules, "rog_slip", t + 20001))), "rooted")
		T.eq((Abilities.start(c, rules, "rog_slip", t + 22000)), true)
	end)

	T.test("rogue: Smoke Vial, Nightfall, Caltrops and Decoy describe their effects", function()
		local c = caster("rogue", { "rog_smoke_vial", "rog_caltrops" })
		local ev, t = use(c, "rog_smoke_vial", 0)
		T.eq(effect(ev, "sight_block").radius, 5)
		c.power = 100
		ev = use(c, "rog_caltrops", t)
		T.eq(effect(ev, "slow_pct").value, 50)
		T.eq(effect(ev, "noise").when, "zone")
		c = caster("rogue", { "rog_decoy" })
		T.eq(effect(use(c, "rog_decoy", 0), "decoy").duration, 3)
		c = charged("rogue", "rog_nightfall")
		Abilities.update(c, rules, 0, LIT)
		ev, t = use(c, "rog_nightfall", 0)
		T.eq(effect(ev, "snuff").radius, 20)
		T.eq(Abilities.hidden(c), true, "even in light")
		Abilities.addStatus(c.statuses, {
			ability = "cle_hallow",
			when = "cast",
			target = "enemies",
			kind = "debuff",
			stat = "revealed",
			value = 1,
			duration = 1,
			radius = 5,
		}, t)
		T.eq(Abilities.hidden(c), false, "holy light shows them")
	end)

	T.test("rogue: Vanish and Opportunist", function()
		local c = caster("rogue", { "rog_unlit" }, { "rog_unlit_vanish", "rog_opportunist" })
		c.power, c.powerRegen = 10, 0
		Abilities.update(c, rules, 0, LIT)
		T.eq(#Abilities.killed(c, rules, 0), 0, "not in light")
		Abilities.update(c, rules, 1, DARK)
		Abilities.hitLanded(c, {})
		T.eq(c.power, 10 + c.powerPerHit)
		Abilities.hitLanded(c, { slowed = true })
		T.eq(c.power, 18 + 2 * c.powerPerHit)
		T.eq(Abilities.killed(c, rules, 1)[1].kind, "stance_start")
		T.eq(Abilities.hidden(c), true)
	end)

	-- Ranger ---------------------------------------------------------------------------------------

	T.test("ranger: Rope Arrow hauls the Ranger to the aim point, Flare Arrow lights a place", function()
		local c = caster("ranger", { "rng_rope_arrow", "rng_flare_arrow" })
		local ev, t = use(c, "rng_flare_arrow", 0)
		T.eq(ev.ammo, 0, "no arrows from the bag")
		T.eq(effect(ev, "light").radius, 15)
		T.eq(effect(ev, "reveal").duration, 20)
		near(T, c.fighter.stamina, 80)
		ev = use(c, "rng_rope_arrow", t)
		T.eq(effect(ev, "to_aim").value, 1)
		T.eq(ev.range, 18)
	end)

	T.test("ranger: Pinning Shot carries its target back and nails them to a wall", function()
		local c = caster("ranger", { "rng_pinning_shot" })
		local ev = use(c, "rng_pinning_shot", 0)
		T.eq(effect(ev, "knockback").value, 3)
		T.eq(effect(ev, "pin").duration, 1.5)
		T.eq(effect(ev, "weapon_pct").when, "hit")
		near(T, c.fighter.stamina, 70)
	end)

	T.test("ranger: Break Away kicks and leaps back at once", function()
		local c = caster("ranger", { "rng_break_away" })
		local ev, t = use(c, "rng_break_away", 0)
		T.eq(t, 0)
		T.eq(effect(ev, "backward").value, 1)
		T.eq(effect(ev, "knockback").target, "enemies")
	end)

	T.test("ranger: one snare at a time, two with Trap Expert; they spring once and expire", function()
		local c = caster("ranger", { "rng_snare" })
		local first, t = use(c, "rng_snare", 0)
		T.eq(effect(first, "root").duration, 2)
		assert(Abilities.start(c, rules, "rng_snare", t + 20000))
		local events = Abilities.update(c, rules, t + 21500)
		T.eq(events[1].kind, "trap_removed")
		T.eq(events[1].trap, first.trap)
		T.eq(Abilities.trapSprung(c, first.trap), false, "already replaced")
		T.eq(Abilities.trapSprung(c, events[2].trap), true)
		T.eq(Abilities.trapSprung(c, events[2].trap), false, "only once")

		c = caster("ranger", { "rng_snare" }, { "rng_snare_two" })
		first, t = use(c, "rng_snare", 0)
		use(c, "rng_snare", t + 20000)
		T.eq(#c.traps, 2)
		T.eq(Abilities.update(c, rules, t + 100000)[1].reason, "expired")
		T.eq(#c.traps, 1)
	end)

	T.test("ranger: Read the Signs shows 60 s of tracks, 120 s with Long Memory", function()
		local c = caster("ranger", { "rng_read_signs" })
		T.eq(effect(use(c, "rng_read_signs", 0), "tracks").value, 60)
		c = caster("ranger", { "rng_read_signs" }, { "rng_signs_memory" })
		T.eq(effect(use(c, "rng_read_signs", 0), "tracks").value, 120)
	end)

	-- Cleric ---------------------------------------------------------------------------------------

	T.test("cleric: Lifeline heals and pulls a teammate, or heals the Cleric for less", function()
		local c, ally = caster("cleric", { "cle_lifeline" }), caster("rogue", {})
		T.eq((select(2, Abilities.start(c, rules, "cle_lifeline", 0))), "unknown mode")
		c.fighter.health, ally.fighter.health = 50, 50
		local ev, t = use(c, "cle_lifeline", 0, { mode = "ally" })
		T.eq(c.fighter.health, 50)
		T.eq(effect(ev, "pull").target, "ally")
		Abilities.receive(ally, rules, effect(ev, "health"), t)
		T.eq(ally.fighter.health, 85)
		Abilities.receive(ally, rules, effect(ev, "health"), t)
		T.eq(ally.fighter.health, 95, "never above full")
		c.power = 100
		use(c, "cle_lifeline", t + 20000, { mode = "self" })
		T.eq(c.fighter.health, 75)
	end)

	T.test("cleric: Last Light keeps everyone near alive for 5 s, and then no longer", function()
		local c, ally = charged("cleric", "cle_last_light"), caster("mage", {})
		local ev, t = use(c, "cle_last_light", 0)
		for _, e in ev.effects do
			if e.target == "allies" then
				Abilities.receive(ally, rules, e, t)
			end
		end
		for _, f in { c.fighter, ally.fighter } do
			T.eq(Combat.hurt(combat, f, 500, t + 4900).kind, "hit")
			T.eq(f.health, 1)
			T.eq(Combat.hurt(combat, f, 500, t + 5100).kind, "killed")
		end
	end)

	T.test("cleric: Devotion comes from blows that land, more with Zeal", function()
		local c = caster("cleric", {})
		c.power, c.powerRegen = 0, 0
		Abilities.hitLanded(c, {})
		T.eq(c.power, class("cleric").resource_per_hit)
		local zeal = caster("cleric", {}, { "cle_zeal" })
		zeal.power = 0
		Abilities.hitLanded(zeal, {})
		T.eq(zeal.power, class("cleric").resource_per_hit + rules.talents.cle_zeal.value)
	end)

	T.test("cleric: Wide Circle widens all of Hallowed Ground and heals less", function()
		local plain = use(caster("cleric", { "cle_hallow" }), "cle_hallow", 0)
		local wide = use(caster("cleric", { "cle_hallow" }, { "cle_hallow_wide" }), "cle_hallow", 0)
		near(T, effect(wide, "health_per_s").value, effect(plain, "health_per_s").value * 0.75)
		near(T, effect(wide, "knockback").radius, effect(plain, "knockback").radius * 1.35)
	end)

	-- Every class ----------------------------------------------------------------------------------

	T.test(
		"starting kits: every class can put control on an enemy, and none holds a player over 2 s",
		function()
			local control = { knockback = true, stagger = true, knockdown = true, root = true }
			for _, a in abilityRows do
				for _, e in rules.effects[a.id] do
					if control[e.stat] and e.stat ~= "knockback" then
						T.ok(e.duration_s <= 2, a.id)
					end
				end
			end
			for _, row in classRows do
				local n = 0
				for _, a in abilityRows do
					if a.class == row.id and a.start > 0 then
						for _, e in rules.effects[a.id] do
							if control[e.stat] and e.target ~= "ally" then
								n += 1
								break
							end
						end
					end
				end
				T.ok(n >= 2, row.id .. " has " .. n)
			end
		end
	)

	-- Necromancer, Paladin, Shadow Knight ----------------------------------------------------------

	T.test("abilities: Raise Dead takes a body or the bare floor, Burst Bones only a body", function()
		local full = use(caster("necromancer", { "nec_raise" }), "nec_raise", 0, { mode = "body" })
		local bones = use(caster("necromancer", { "nec_raise" }), "nec_raise", 0, { mode = "bones" })
		T.eq(#full.effects, 1)
		T.ok(effect(bones, "raise").value < effect(full, "raise").value)
		T.ok(effect(bones, "raise").duration < effect(full, "raise").duration)
		local ok, why = Abilities.start(caster("necromancer", { "nec_burst" }), rules, "nec_burst", 0, {})
		T.eq(ok, false)
		T.eq(why, "unknown mode")
	end)

	T.test("abilities: health lost to an enemy feeds Malice, and nobody else's resource", function()
		local k = caster("shadow_knight", {})
		k.power = 0
		Abilities.gainCharge(k, rules, 0, 20)
		near(T, k.power, 20 * rules.p.malice_per_damage_taken)
		Abilities.gainCharge(k, rules, 50, 0)
		near(T, k.power, 20 * rules.p.malice_per_damage_taken, "not from damage dealt")
		local pal = caster("paladin", {})
		pal.power = 0
		Abilities.gainCharge(pal, rules, 0, 20)
		T.eq(pal.power, 0)
	end)

	T.test("abilities: Blood Price costs health, gives Malice and never kills", function()
		local k = caster("shadow_knight", { "shk_price" })
		k.power = 0
		local before = k.fighter.health
		local ev = use(k, "shk_price", 0)
		near(T, k.fighter.health, before - effect(ev, "blood_price").value)
		near(T, k.power, effect(ev, "malice").value)
		local weak = caster("shadow_knight", { "shk_price" })
		weak.fighter.health = 4
		use(weak, "shk_price", 0)
		T.eq(weak.fighter.health, 1)
	end)

	T.test(
		"abilities: every ability of the new classes does something to an enemy, a friend or the place",
		function()
			local FELT = { damage = true, control = true, heal = true, world = true }
			for _, a in abilityRows do
				if a.class == "necromancer" or a.class == "paladin" or a.class == "shadow_knight" then
					local felt = a.id == "shk_blade" -- its blows throw
					for _, e in rules.effects[a.id] do
						felt = felt or FELT[e.kind]
					end
					T.ok(felt, a.id)
				end
			end
		end
	)
end
