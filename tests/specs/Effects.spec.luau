local Effects = require("../../src/shared/Core/Effects")
local Rng = require("../../src/shared/Core/Rng")

local function near(T: any, a: number, b: number, msg: string?)
	T.ok(math.abs(a - b) < 1e-6, `{msg or ""} expected {b}, got {a}`)
end

return function(T)
	T.test("effects: the strongest counts, and a weaker one takes over", function()
		local list = {}
		Effects.give(list, "chill", "slow_pct", 30, 5, 0)
		Effects.give(list, "pinning", "slow_pct", 50, 2, 0)
		T.eq(Effects.strongest(list, "slow_pct", 1000), 50)
		T.eq(Effects.strongest(list, "slow_pct", 2000), 30)
		T.eq(Effects.strongest(list, "slow_pct", 5000), 0)
		T.eq(Effects.left(list, "slow_pct", 1000), 4000)
	end)

	T.test("effects: the same source starts again instead of stacking", function()
		local list = {}
		Effects.give(list, "chill", "slow_pct", 30, 2, 0)
		Effects.give(list, "chill", "slow_pct", 30, 2, 1500)
		T.eq(#list, 1)
		T.eq(Effects.has(list, "slow_pct", 3400), true)
		Effects.expire(list, 3500)
		T.eq(#list, 0)
	end)

	T.test("effects: modifiers put everything together", function()
		local list = {}
		local m = Effects.modifiers(list, 0)
		T.eq(m.speed, 1)
		T.eq(m.damageTaken, 1)
		T.eq(m.hidden, false)
		Effects.give(list, "haste", "move_speed_pct", 20, 5, 0)
		Effects.give(list, "chill", "slow_pct", 50, 5, 0)
		Effects.give(list, "hold", "damage_taken_pct", -30, 5, 0)
		Effects.always(list, "ancestry", { stagger_taken_pct = -12 }, 0)
		m = Effects.modifiers(list, 1)
		near(T, m.speed, 0.6)
		near(T, m.damageTaken, 0.7)
		near(T, m.stagger, 0.88)
		Effects.give(list, "snare", "root", 1, 1, 0)
		T.eq(Effects.modifiers(list, 1).speed, 0)
		near(T, Effects.modifiers(list, 1e9).stagger, 0.88, "ancestry stays")
	end)

	T.test("effects: being revealed beats being hidden", function()
		local list = {}
		Effects.give(list, "smoke", "unseen", 1, 5, 0)
		T.eq(Effects.modifiers(list, 1).hidden, true)
		Effects.give(list, "flare", "revealed", 1, 2, 0)
		T.eq(Effects.modifiers(list, 1).hidden, false)
		T.eq(Effects.modifiers(list, 2500).hidden, true)
	end)

	T.test("effects: burns and healing over time are exact, also across their end", function()
		local list = {}
		Effects.give(list, "firebolt", "burn_per_s", 4, 4, 1000)
		Effects.give(list, "draught", "health_per_s", 5, 2, 1000)
		local tick = Effects.tick(list, 0, 10000)
		near(T, tick.damage, 16)
		near(T, tick.by.burn_per_s, 16)
		near(T, tick.heal, 10)
	end)

	T.test("effects: a stronger burn covers a weaker one, then the weaker one goes on", function()
		local list = {}
		Effects.give(list, "torch", "burn_per_s", 2, 6, 0)
		Effects.give(list, "firebolt", "burn_per_s", 4, 4, 1000)
		near(T, Effects.tick(list, 0, 10000).damage, 2 * 1 + 4 * 4 + 2 * 1)
	end)

	T.test("effects: different kinds of damage add up, resistance only helps its own", function()
		local list = {}
		Effects.give(list, "firebolt", "burn_per_s", 4, 4, 0)
		Effects.give(list, "venom", "poison_per_s", 3, 5, 0)
		Effects.give(list, "venom", "healing_taken_pct", -50, 5, 0)
		Effects.give(list, "draught", "health_per_s", 10, 5, 0)
		Effects.always(list, "ancestry", { burn_taken_pct = -25 }, 0)
		local tick = Effects.tick(list, 0, 5000)
		near(T, tick.by.burn_per_s, 12)
		near(T, tick.by.poison_per_s, 15)
		near(T, tick.damage, 27)
		near(T, tick.heal, 25)
	end)

	T.test("effects: an antidote ends every poison and nothing else", function()
		local list = {}
		Effects.give(list, "venom", "poison_per_s", 3, 5, 0)
		Effects.give(list, "spider", "poison_per_s", 1, 9, 0)
		Effects.give(list, "firebolt", "burn_per_s", 4, 4, 0)
		T.eq(Effects.cure(list, "poison_per_s"), true)
		T.eq(Effects.cure(list, "poison_per_s"), false)
		T.eq(#list, 1)
	end)

	T.test("effects: dropping a source ends all it gave", function()
		local list = {}
		Effects.give(list, "stance", "damage_taken_pct", -30, math.huge, 0)
		Effects.give(list, "stance", "walk_only", 1, math.huge, 0)
		Effects.give(list, "chill", "slow_pct", 30, 5, 0)
		Effects.drop(list, "stance")
		T.eq(#list, 1)
	end)

	T.test("effects: damage never depends on how time is cut up", function()
		local rng = Rng.new(22)
		for _ = 1, 300 do
			local plan = {}
			for i = 1, 6 do
				local stats = { "burn_per_s", "poison_per_s", "health_per_s", "burn_taken_pct" }
				table.insert(plan, {
					"s" .. i,
					stats[rng:int(1, 4)],
					rng:int(1, 9),
					rng:int(1, 5000) / 1000,
					rng:int(0, 3000),
				})
			end
			table.sort(plan, function(a, b)
				return a[5] < b[5]
			end)
			local whole: any, parts: any = {}, {}
			for _, p in plan do
				Effects.give(whole, p[1], p[2], p[3], p[4], p[5])
			end
			local all = Effects.tick(whole, 0, 9000)
			local damage, heal, now, next = 0, 0, 0, 1
			while now < 9000 do
				local to = math.min(9000, now + rng:int(1, 700))
				if plan[next] and plan[next][5] <= to then
					to = plan[next][5]
				end
				local t = Effects.tick(parts, now, to)
				damage += t.damage
				heal += t.heal
				Effects.expire(parts, to)
				while plan[next] and plan[next][5] <= to do
					local p = plan[next]
					Effects.give(parts, p[1], p[2], p[3], p[4], p[5])
					next += 1
				end
				now = to
			end
			near(T, damage, all.damage)
			near(T, heal, all.heal)
		end
	end)
end
