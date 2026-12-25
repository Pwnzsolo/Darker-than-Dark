local Combat = require("../../src/shared/Core/Combat")
local Impact = require("../../src/shared/Core/Impact")
local G = "../../src/shared/Data/Generated/"
local combat = Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
local p: { [string]: number } = {}
for _, r in require(G .. "Classes/ClassRules") do
	p[r.param] = r.value
end

local function fighter(armor: number?): any
	return Combat.newFighter(
		{ base_health = 100, resource_max = 100, resource_regen = 20 },
		{ armor = armor }
	)
end

return function(T)
	T.test("impact: an arc covers what is ahead of the attacker and nothing behind", function()
		T.ok(Impact.inArc(0, -1, 0, -5, 60))
		T.ok(Impact.inArc(0, -2, 1, -2, 60), "27 degrees off")
		T.ok(not Impact.inArc(0, -1, 2, -2, 60), "45 degrees off")
		T.ok(Impact.inArc(0, -1, 5, -1, 170), "well to the side of a Cleave")
		T.ok(not Impact.inArc(0, -1, 0, 3, 170))
		T.ok(Impact.inArc(0, -1, 0, 3, 360))
		T.ok(Impact.inArc(0, -1, 0, 0, 60), "right on top of them")
	end)

	T.test("impact: elites move less, bosses not at all, and a guard shortens the throw", function()
		T.eq(Impact.throw(4, Impact.weight("basic", p), false, p), 4)
		T.eq(Impact.throw(4, Impact.weight("elite", p), false, p), 4 * p.weight_elite)
		T.eq(Impact.throw(4, Impact.weight("boss", p), false, p), 0)
		T.eq(Impact.throw(4, Impact.weight(nil, p), true, p), 4 * p.throw_guard_mult, "a player")
		T.eq(Impact.slide(0), 0)
		T.eq(Impact.slide(0.5), 0.75)
		T.eq(Impact.slide(2), 1)
	end)

	T.test("impact: a knockdown ends attacks, and elites stagger instead of falling", function()
		local f = fighter()
		Combat.startAttack(f, combat, "sword_heavy", 0)
		T.eq(Impact.hold(f, combat, p, "knockdown", 1.2, 1, false, 100), "knockdown")
		T.eq(f.phase, "stagger")
		T.eq(f.attack, nil)
		T.eq(f.downUntil, 1300)
		Combat.update(f, combat, 1300)
		T.eq(f.phase, "idle")
		local elite = fighter()
		T.eq(Impact.hold(elite, combat, p, "knockdown", 1.2, 0.5, false, 0), "stagger")
		T.eq(elite.phaseEnd, 600)
		T.ok(elite.downUntil < 0)
		T.eq(Impact.hold(fighter(), combat, p, "stagger", 1, 0, false, 0), nil, "a boss")
	end)

	T.test("impact: a player can't be held twice in a row, a monster can", function()
		local you, monster = fighter(), fighter()
		for _, f in { you, monster } do
			T.eq(Impact.hold(f, combat, p, "stagger", 0.6, 1, f == you, 0), "stagger")
		end
		T.eq(Impact.hold(you, combat, p, "stagger", 0.8, 1, true, 200, true), "stagger", "the same throw")
		T.eq(you.phaseEnd, 1000)
		local free = 1000 + p.control_immunity_s * 1000
		T.eq(Impact.hold(you, combat, p, "knockdown", 1.2, 1, true, free - 1), nil)
		T.eq(Impact.hold(monster, combat, p, "knockdown", 1.2, 1, false, free - 1), "knockdown")
		T.eq(Impact.hold(you, combat, p, "knockdown", 1.2, 1, true, free), "knockdown")
	end)

	T.test(
		"impact: a blow is blocked from the front, parried by a perfect block, and spends stamina",
		function()
			local function blow(since: number, inFront: boolean, breaks: boolean?): (any, any, any)
				local a, d = fighter(), fighter()
				Combat.startBlock(d, combat, since)
				local r = Combat.strike(combat, a, d, {
					damage = 30,
					inFront = inFront,
					breaksGuard = breaks,
					parry = true,
					now = 1000,
				})
				return r, a, d
			end
			local r, a, d = blow(0, true)
			T.eq(r.kind, "blocked")
			T.eq(d.health, 100)
			T.eq(d.stamina, 70)
			r = blow(0, false)
			T.eq(r.kind, "hit")
			T.eq(r.damage, 30)
			for _, breaks in { false, true } do
				r, a, d = blow(900, true, breaks)
				T.eq(r.kind, "parried")
				T.eq(a.phase, "stagger")
				T.eq(d.health, 100)
			end
			r, a, d = blow(0, true, true)
			T.eq(r.kind, "guard_broken")
			T.eq(d.health, 70)
			T.eq(d.blocking, false)
		end
	)

	T.test("impact: planted, blows from the front stop until the stamina is gone", function()
		local a, d = fighter(), fighter()
		d.braced = true
		local function swing(inFront: boolean, now: number): string
			assert(Combat.startAttack(a, combat, "sword_light", now))
			Combat.update(a, combat, now + 280)
			return Combat.resolveHit(combat, a, d, {
				weaponDamage = 60,
				zone = "torso",
				direction = "left",
				inFront = inFront,
				now = now + 280,
			}).kind
		end
		T.eq(swing(true, 0), "blocked")
		T.eq(d.health, 100)
		T.eq(swing(false, 5000), "hit")
		T.eq(d.health, 40)
		T.eq(d.stamina, 40, "no breath comes back while planted")
		T.eq(swing(true, 10000), "guard_broken")
		T.eq(d.braced, false)
	end)
end
