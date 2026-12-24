local Combat = require("../../src/shared/Core/Combat")
local G = "../../src/shared/Data/Generated/"
local classes = require(G .. "Classes/Classes")
local rules = Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))

local SWORD = 18 -- Arming Sword base damage (item_templates.csv)
local PLATE = 83 -- best plate in every slot

local function class(id: string): any
	for _, c in classes do
		if c.id == id then
			return c
		end
	end
	error("no class " .. id)
end

local function warrior(opts: any?)
	return Combat.newFighter(class("warrior"), opts)
end

-- Swing a light attack and return the time its active window opens.
local function swingAt(f, id: string, now: number): number
	assert(Combat.startAttack(f, rules, id, now))
	return now + rules.attacks[id].windup_ms
end

local function hit(a, d, now: number, extra: any?)
	local h = { weaponDamage = SWORD, zone = "torso", direction = "left", inFront = true, now = now }
	for k, v in extra or {} do
		h[k] = v
	end
	return Combat.resolveHit(rules, a, d, h)
end

return function(T)
	T.test("attack phases follow the data: wind-up, active, recovery, idle", function()
		local f = warrior()
		local a = rules.attacks.sword_light
		swingAt(f, "sword_light", 0)
		Combat.update(f, rules, a.windup_ms - 1)
		T.eq(f.phase, "windup")
		Combat.update(f, rules, a.windup_ms)
		T.eq(f.phase, "active")
		Combat.update(f, rules, a.windup_ms + a.active_ms)
		T.eq(f.phase, "recovery")
		Combat.update(f, rules, a.windup_ms + a.active_ms + a.recovery_ms)
		T.eq(f.phase, "idle")
		-- catching up several phases in one big step also works
		swingAt(f, "sword_light", 10000)
		Combat.update(f, rules, 20000)
		T.eq(f.phase, "idle")
	end)

	T.test("a hit only lands during the active window, once per swing", function()
		local a, d = warrior(), warrior()
		local active = swingAt(a, "sword_light", 0)
		T.eq(hit(a, d, active - 1, { inFront = false }).kind, "ignored")
		T.eq(hit(a, d, active, { inFront = false }).kind, "hit")
		T.eq(hit(a, d, active + 10, { inFront = false }).kind, "ignored")
		T.eq(d.health, d.maxHealth - SWORD)
	end)

	T.test("C3: a block raised within the perfect-block window parries, just outside it blocks", function()
		local w = rules.p.parry_window_ms
		for _, case in { { w - 10, "parried" }, { w + 10, "blocked" } } do
			local a, d = warrior(), warrior()
			local active = swingAt(a, "sword_heavy", 0)
			assert(Combat.startBlock(d, rules, active - case[1]))
			T.eq(hit(a, d, active).kind, case[2], "block raised " .. case[1] .. " ms before")
		end
		local a, d = warrior(), warrior()
		local active = swingAt(a, "sword_heavy", 0)
		Combat.startBlock(d, rules, active - 100)
		hit(a, d, active)
		T.eq(a.phase, "stagger", "a parried attacker is staggered")
		T.eq(a.phaseEnd, active + rules.attacks.parry.stagger_ms)
	end)

	T.test("a perfect block earns a riposte: faster wind-up, more damage, once", function()
		local a, d = warrior(), warrior()
		local active = swingAt(a, "sword_heavy", 0)
		Combat.startBlock(d, rules, active - 50)
		T.eq(hit(a, d, active).kind, "parried")
		T.eq(d.riposteUntil, active + rules.p.riposte_window_ms)
		Combat.stopBlock(d, rules, active + 10)
		local light = rules.attacks.sword_light
		local t = active + 20
		assert(Combat.startAttack(d, rules, "sword_light", t))
		T.eq(d.phaseEnd, t + light.windup_ms * rules.p.riposte_windup_mult, "riposte winds up faster")
		local strike = t + light.windup_ms * rules.p.riposte_windup_mult
		local before = a.health
		local r = Combat.resolveHit(
			rules,
			d,
			a,
			{ weaponDamage = SWORD, zone = "torso", direction = "left", inFront = false, now = strike }
		)
		T.eq(r.kind, "hit")
		local expected = SWORD
			* light.damage_mult
			* rules.p.riposte_damage_mult
			* (1 - Combat.armorReduction(rules, a.armor))
		T.ok(math.abs((before - a.health) - expected) < 1e-6, "riposte hits harder")
		-- the next attack is an ordinary one
		local later = strike + 5000
		assert(Combat.startAttack(d, rules, "sword_light", later))
		T.eq(d.phaseEnd, later + light.windup_ms)
	end)

	T.test("a riposte window runs out", function()
		local a, d = warrior(), warrior()
		local active = swingAt(a, "sword_heavy", 0)
		Combat.startBlock(d, rules, active - 50)
		hit(a, d, active)
		Combat.stopBlock(d, rules, active + 10)
		local t = active + rules.p.riposte_window_ms + 1
		assert(Combat.startAttack(d, rules, "sword_light", t))
		T.eq(d.phaseEnd, t + rules.attacks.sword_light.windup_ms)
	end)

	T.test("blocks stop damage from the front only and drain stamina", function()
		local a, d = warrior(), warrior()
		local active = swingAt(a, "sword_light", 0)
		Combat.startBlock(d, rules, 0)
		local r = hit(a, d, active)
		T.eq(r.kind, "blocked")
		T.eq(d.health, d.maxHealth)
		T.eq(d.stamina, d.maxStamina - SWORD)
		local b = warrior()
		active = swingAt(b, "sword_light", 0)
		T.eq(hit(b, d, active, { inFront = false }).kind, "hit", "a block does not cover the back")
	end)

	T.test("C5: blocks drain stamina to 0, guard breaks, regen starts 800 ms later", function()
		local d = warrior()
		Combat.startBlock(d, rules, 0)
		local t, kind = 0, ""
		for _ = 1, 20 do
			local a = warrior()
			t += 1000
			local active = swingAt(a, "sword_heavy", t)
			kind = hit(a, d, active).kind
			t = active
			if kind ~= "blocked" then
				break
			end
		end
		T.eq(kind, "guard_broken")
		T.eq(d.stamina, 0)
		T.eq(d.blocking, false)
		T.eq((Combat.startBlock(d, rules, t + 1)), false, "cannot block at 0 stamina")
		T.eq((Combat.startAttack(d, rules, "sword_heavy", t + 1)), false, "no heavy at 0 stamina")
		Combat.update(d, rules, t + 799)
		T.eq(d.stamina, 0, "no regen inside the delay")
		Combat.update(d, rules, t + 1800)
		T.ok(math.abs(d.stamina - d.regenPerS) < 1e-6, "one second of regen after the delay")
	end)

	T.test("light attacks chain up to 3 times inside the chain window", function()
		local f = warrior()
		local a = rules.attacks.sword_light
		local t = 0
		for i = 1, 3 do
			assert(Combat.startAttack(f, rules, "sword_light", t))
			T.eq(f.chain, i)
			local recoveryEnd = t + a.windup_ms + a.active_ms + a.recovery_ms
			T.eq((Combat.startAttack(f, rules, "sword_light", recoveryEnd - a.chain_window_ms - 1)), false)
			t = recoveryEnd - a.chain_window_ms
		end
		T.eq((Combat.startAttack(f, rules, "sword_light", t)), false, "fourth chain refused")
	end)

	T.test("heavy hits stagger an unguarded target and interrupt its swing", function()
		local a, d = warrior(), warrior()
		local active = swingAt(a, "sword_heavy", 0)
		swingAt(d, "sword_heavy", active - 100)
		T.eq(hit(a, d, active, { inFront = false }).kind, "hit")
		T.eq(d.phase, "stagger")
		T.eq(d.attack, nil)
		T.ok(math.abs(d.health - (d.maxHealth - SWORD * 2.2)) < 1e-6)
	end)

	T.test("feint cancels a wind-up into block for 15 stamina", function()
		local f = warrior()
		swingAt(f, "sword_heavy", 0)
		local before = f.stamina
		assert(Combat.feint(f, rules, 100))
		T.eq(f.blocking, true)
		T.eq(f.stamina, before - 15)
	end)

	T.test("wall bounce ends the swing and adds 300 ms recovery", function()
		local a, d = warrior(), warrior()
		local active = swingAt(a, "sword_light", 0)
		Combat.wallBounce(a, rules, active + 20)
		T.eq(a.phase, "recovery")
		T.eq(a.phaseEnd, active + 20 + rules.attacks.sword_light.recovery_ms + 300)
		T.eq(hit(a, d, active + 30).kind, "ignored")
	end)

	T.test("plate costs 20% more stamina", function()
		local f = warrior({ plate = true })
		swingAt(f, "sword_heavy", 0)
		T.ok(math.abs(f.stamina - (100 - 25 * 1.2)) < 1e-6)
	end)

	T.test("head hits count only for overhead and thrust; friendly fire is halved", function()
		local function dmg(extra, team)
			local a, d = warrior({ team = team }), warrior({ team = "t" })
			hit(a, d, swingAt(a, "sword_light", 0), extra)
			return d.maxHealth - d.health
		end
		T.ok(math.abs(dmg({ zone = "head", direction = "overhead" }) - SWORD * 1.5) < 1e-6)
		T.ok(math.abs(dmg({ zone = "head", direction = "left" }) - SWORD) < 1e-6)
		T.ok(math.abs(dmg({ zone = "limb" }) - SWORD * 0.7) < 1e-6)
		T.ok(math.abs(dmg({}, "t") - SWORD * 0.5) < 1e-6)
	end)

	T.test("balance: 4-6 light hits kill unarmoured Mage/Rogue/Ranger; plate cuts ~45%", function()
		for _, id in { "mage", "rogue", "ranger" } do
			local hits = math.ceil(class(id).base_health / SWORD)
			T.ok(hits >= 4 and hits <= 6, id .. " dies in " .. hits .. " hits")
		end
		local red = Combat.armorReduction(rules, PLATE)
		T.ok(red > 0.4 and red < 0.5, "plate reduction " .. red)
		-- full-plate Warrior vs full-plate Warrior: seconds of pure light-attack chains to kill
		local a = rules.attacks.sword_light
		local hits = math.ceil(class("warrior").base_health / (SWORD * (1 - red)))
		local cycle = a.windup_ms + a.active_ms + a.recovery_ms - a.chain_window_ms
		local seconds = hits * cycle / 1000
		T.ok(
			seconds >= 6 and seconds <= 12,
			string.format("plate duel takes %.1f s of unanswered hits", seconds)
		)
	end)

	T.test("dead fighters cannot act or be hit again", function()
		local a, d = warrior(), warrior()
		d.health = 1
		T.eq(hit(a, d, swingAt(a, "sword_light", 0), { inFront = false }).kind, "killed")
		T.eq(d.dead, true)
		T.eq((Combat.startAttack(d, rules, "sword_light", 5000)), false)
		local b = warrior()
		T.eq(hit(b, d, swingAt(b, "sword_light", 0), { inFront = false }).kind, "ignored")
	end)

	T.test("held hit: a block that arrives during the hold parries; after the window it blocks", function()
		local hold = 200
		-- block lands 120 ms after contact, judged at contact + hold: pressed 80 ms before the
		-- defender's own view of impact, inside the parry window
		local a, d = warrior(), warrior()
		local t = swingAt(a, "sword_light", 0)
		local held = Combat.claimHit(rules, a, d, t)
		T.ok(held, "claimed")
		T.eq(Combat.claimHit(rules, a, d, t + 10), nil, "only once per swing")
		Combat.startBlock(d, rules, t + 120)
		T.eq(hit(a, d, t + hold, { held = held }).kind, "parried")
		-- block already up long before contact: an ordinary block
		local a2, d2 = warrior(), warrior()
		Combat.startBlock(d2, rules, 0)
		local t2 = swingAt(a2, "sword_light", 0)
		local held2 = Combat.claimHit(rules, a2, d2, t2)
		T.eq(hit(a2, d2, t2 + hold, { held = held2 }).kind, "blocked")
		-- no block at all: the hit lands even though the attacker is past the active window
		local a3, d3 = warrior(), warrior()
		local t3 = swingAt(a3, "sword_light", 0)
		local held3 = Combat.claimHit(rules, a3, d3, t3)
		T.eq(hit(a3, d3, t3 + 400, { held = held3 }).kind, "hit")
		-- trades: a held hit still lands if its attacker died meanwhile
		local a4, d4 = warrior(), warrior()
		local t4 = swingAt(a4, "sword_light", 0)
		local held4 = Combat.claimHit(rules, a4, d4, t4)
		a4.dead = true
		T.eq(hit(a4, d4, t4 + 100, { held = held4 }).kind, "hit")
	end)

	T.test("hurt: an ability ignores zones and guards, but armour and shields count", function()
		local f = warrior()
		Combat.startBlock(f, rules, 0)
		f.shield, f.shieldUntil = 10, 1000
		local full = 30 * (1 - Combat.armorReduction(rules, f.armor))
		local before = f.health
		T.eq(Combat.hurt(rules, f, 30, 100).kind, "hit")
		T.ok(math.abs(before - f.health - (full - 10)) < 1e-6, "the shield soaked 10")
		T.eq(Combat.hurt(rules, f, 1e4, 200).kind, "killed")
		T.ok(f.dead)
		T.eq(Combat.hurt(rules, f, 30, 300).kind, "ignored")
	end)
end
