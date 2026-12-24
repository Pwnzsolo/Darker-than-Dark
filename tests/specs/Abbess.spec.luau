local Abbess = require("../../src/shared/Core/Abbess")
local Hollowed = require("../../src/shared/Core/Hollowed")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/"
local r = Hollowed.rules(require(G .. "Enemies/AiRules"))
local row: any = nil
for _, e in require(G .. "Enemies/Enemies") :: any do
	if e.id == "en_abbess" then
		row = e
	end
end
local attacks: { [string]: any } = {}
for _, a in require(G .. "Combat/Attacks") :: any do
	attacks[a.id] = a
end

local function v(x: number, z: number): any
	return { x = x, y = 0, z = z }
end

-- A small arena that does what the server would do with each intent.
local function arena(players: { any }): any
	local s = {
		brain = Abbess.new(v(0, 0), 5, row),
		now = 0,
		pos = v(0, 0),
		health = 1,
		players = players,
		minions = 0,
		braziers = {},
		log = {}, -- one-time events in order
		last = nil :: any,
	}
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		table.insert(s.braziers, { id = "z" .. i, pos = v(math.cos(a) * 10, math.sin(a) * 10), lit = true })
	end
	return s
end

local function step(s: any): any
	s.now += 0.2
	local i: any = Abbess.step(s.brain, r, s.now, s.pos, s)
	if i.moveTo then
		local d = Hollowed.dist(s.pos, i.moveTo)
		local k = if d > 0 then math.min(1, 3.2 * i.speedMult * 0.2 / d) else 0
		s.pos = v(s.pos.x + (i.moveTo.x - s.pos.x) * k, s.pos.z + (i.moveTo.z - s.pos.z) * k)
	end
	for _, id in i.snuff or {} do
		for _, z in s.braziers do
			if z.id == id then
				z.lit = false
			end
		end
	end
	s.minions += #(i.summon or {})
	if i.reset then
		s.health, s.minions = 1, 0
		for _, z in s.braziers do
			z.lit = true
		end
	end
	for _, name in { "woke", "phase", "casting", "broken", "snuff", "summon", "reset" } do
		if i[name] then
			local extra = if name == "phase" then i.phase elseif name == "casting" then i.casting.kind else ""
			table.insert(s.log, name .. extra)
		end
	end
	s.last = i
	return i
end

local function run(s: any, seconds: number)
	for _ = 1, math.ceil(seconds / 0.2 - 1e-6) do
		step(s)
	end
end

local function far(x: number, z: number?): any
	return { id = "p" .. x, pos = v(x, z or 0) }
end

-- In phase 2 with every brazier just put out.
local function phase2(players: { any }): any
	local s = arena(players)
	step(s)
	s.health = 0.6
	run(s, r.abbess_extinguish_cast_s + 0.4)
	assert(s.brain.phase == 2)
	table.clear(s.log)
	return s
end

return function(T)
	T.test("abbess: sleeps until someone enters the arena", function()
		local s = arena({ far(20) })
		run(s, 10)
		T.eq(s.last.state, "asleep")
		T.eq(#s.log, 0)
		s.players[1].pos = v(12, 0)
		T.ok(step(s).bell, "loud: other teams hear it")
		T.eq(table.concat(s.log, " "), "woke phase1")
	end)

	T.test("abbess phase 1: sweeps, and every third attack is a slam with a longer warning", function()
		local s = arena({ far(2) })
		local seen = {}
		for _ = 1, 35 do
			local i = step(s)
			if i.attack then
				T.eq(i.attack, "p2")
				table.insert(seen, i.attackId)
			end
		end
		T.eq(table.concat(seen, " ", 1, 3), "abbess_sweep abbess_sweep abbess_slam")
		T.ok(attacks.abbess_slam.windup_ms > attacks.abbess_sweep.windup_ms)
		T.ok(attacks.abbess_sweep.windup_ms >= 600, "time to react")
	end)

	T.test("abbess phase 1: calls Hollowed every 30 s, after a warning, up to the limit", function()
		local s = arena({ far(5) })
		run(s, r.abbess_summon_first_s + 0.2)
		T.eq(s.last.state, "cast")
		T.eq(s.last.stop, true)
		T.eq(s.minions, 0, "not yet")
		run(s, r.abbess_summon_cast_s)
		T.eq(s.minions, 4)
		run(s, r.abbess_summon_s + r.abbess_summon_cast_s + 0.4)
		T.eq(s.minions, 6, "only up to the limit")
		table.clear(s.log)
		run(s, 40)
		T.eq(table.concat(s.log, " "), "", "none while six are alive")
		s.minions = 1
		run(s, r.abbess_summon_cast_s + 0.4)
		T.eq(s.minions, 5)
	end)

	T.test("abbess: Hollowed rise inside the arena, apart from each other", function()
		local s = arena({ far(5) })
		for _ = 1, 100 do
			local i = step(s)
			for a, p in i.summon or {} do
				T.ok(Hollowed.dist(p, v(0, 0)) < r.abbess_arena_m)
				for c, q in i.summon do
					T.ok(a == c or Hollowed.dist(p, q) > 5)
				end
			end
		end
	end)

	T.test("E6: at 60% she warns, then every brazier goes out", function()
		local s = arena({ far(5) })
		step(s)
		s.health = 0.61
		run(s, 3)
		T.eq(s.brain.phase, 1)
		s.health = 0.6
		table.clear(s.log)
		run(s, 1)
		T.eq(table.concat(s.log, " "), "castingextinguish")
		T.ok(s.braziers[1].lit)
		run(s, r.abbess_extinguish_cast_s)
		T.eq(table.concat(s.log, " "), "castingextinguish phase2 snuff")
		for _, z in s.braziers do
			T.eq(z.lit, false)
		end
	end)

	T.test("abbess phase 2: hunts the brightest light, or the nearest player when all is dark", function()
		local s = phase2({ far(3), far(-8), far(0, 9) })
		s.players[2].light, s.players[3].light = 1, 0.5
		step(s)
		T.eq(s.brain.target, "p-8")
		s.players[2].light = 0
		step(s)
		T.eq(s.brain.target, "p0")
		s.players[3].light = nil
		s.pos = v(2, 0)
		step(s)
		T.eq(s.brain.target, "p3")
	end)

	T.test("abbess phase 2: unseen in the dark, seen in light or when she attacks", function()
		local s = phase2({ far(8) })
		s.pos = v(0, 0)
		T.eq(step(s).hidden, true)
		s.players[1].light = 1
		s.pos = v(8 - r.abbess_torch_light_m + 0.5, 0)
		T.eq(step(s).hidden, false, "in torchlight")
		s.players[1].light = 0
		run(s, 3)
		local shown = false
		for _ = 1, 20 do
			local i = step(s)
			if i.attack then
				shown = true
				T.eq(i.hidden, false)
				T.eq(step(s).hidden, false, "through the wind-up")
			end
		end
		T.ok(shown)
	end)

	T.test("E6: relighting a brazier stuns her for 3 s, each time", function()
		local s = phase2({ far(5) })
		run(s, 1)
		s.braziers[2].lit = true
		local i = step(s)
		T.eq(i.state, "stunned")
		T.eq(i.broken, true)
		T.eq(i.hidden, false)
		T.eq(step(s).broken, false, "once per brazier")
		run(s, 2)
		s.braziers[3].lit = true
		run(s, 2.8)
		T.eq(s.last.state, "stunned", "the second one starts it again")
		run(s, 0.6)
		T.eq(s.last.state, "fight")
	end)

	T.test("abbess phase 2: puts them out again once three burn; a relit brazier breaks that", function()
		local s = phase2({ far(5) })
		for n = 1, 3 do
			s.braziers[n].lit = true
		end
		run(s, 5)
		T.eq(s.last.state, "fight", "not so soon")
		run(s, r.abbess_extinguish_s - 5)
		T.eq(s.last.state, "cast")
		s.braziers[4].lit = true
		T.eq(step(s).state, "stunned")
		run(s, r.abbess_stun_s + 1)
		T.ok(s.braziers[1].lit, "broken")
		T.eq(s.last.state, "fight")
		run(s, r.abbess_extinguish_s)
		T.eq(s.braziers[1].lit, false, "she tries again later")
		s.braziers[1].lit = true
		T.eq(step(s).state, "stunned", "and it can be relit again")
	end)

	T.test("E6: at 25% the Murk floods in and she speeds up, seen by all", function()
		local s = phase2({ far(5) })
		s.health = 0.25
		step(s)
		T.eq(s.last.state, "cast")
		T.eq(s.last.murk, false)
		run(s, r.abbess_surge_cast_s)
		T.eq(s.brain.phase, 3)
		T.eq(s.last.murk, true)
		T.eq(s.last.speedMult, r.abbess_surge_speed)
		run(s, 5)
		T.eq(s.last.hidden, false)
		s.braziers[1].lit = true
		T.ok(step(s).state ~= "stunned", "light no longer stops her")
		T.eq(s.last.murk, true)
	end)

	T.test("abbess: a huge hit doesn't skip phase 2", function()
		local s = arena({ far(5) })
		step(s)
		s.health = 0.1
		run(s, 8)
		T.eq(table.concat(s.log, " "), "woke phase1 castingextinguish phase2 snuff castingsurge phase3")
	end)

	T.test("abbess: an empty arena resets the fight; a short step outside doesn't", function()
		local s = phase2({ far(5) })
		s.players[1].pos = v(30, 0)
		run(s, r.abbess_reset_s - 1)
		s.players[1].pos = v(5, 0)
		step(s)
		T.eq(s.brain.phase, 2)
		s.players = {}
		s.pos = v(9, 0)
		run(s, r.abbess_reset_s + 0.4)
		T.eq(s.last.state, "return")
		run(s, 5)
		T.eq(s.last.state, "asleep")
		T.eq(s.health, 1)
		T.eq(s.brain.phase, 1)
		T.eq(s.brain.target, nil)
		table.clear(s.log)
		s.players = { far(5) }
		step(s)
		T.eq(table.concat(s.log, " "), "woke phase1", "ready for the next team")
	end)

	T.test("abbess: never leaves the arena", function()
		local s = arena({ far(13.5), far(0, -13.5) })
		for n = 1, 600 do
			if n % 40 == 0 then
				s.players[1].pos = v(13.5, (n % 80) / 80)
			end
			step(s)
			T.ok(Hollowed.dist(s.pos, v(0, 0)) <= r.abbess_arena_m + 1e-6)
		end
	end)

	T.test("abbess: 300 random fights always finish in order", function()
		local rng = Rng.new(19)
		for fight = 1, 300 do
			local s = arena({ far(5), far(-6), far(0, 7) })
			s.brain = Abbess.new(v(0, 0), fight, row)
			local phases, hitting = "", 0
			for _ = 1, 3000 do
				for _, p in s.players do
					p.pos = v(
						math.clamp(p.pos.x + rng:next() * 2 - 1, -9, 9),
						math.clamp(p.pos.z + rng:next() * 2 - 1, -9, 9)
					)
					if rng:int(1, 40) == 1 then
						p.light = rng:int(0, 2)
					end
				end
				if rng:int(1, 30) == 1 then
					s.braziers[rng:int(1, 6)].lit = true
				end
				s.minions = math.max(0, s.minions - (if rng:int(1, 20) == 1 then 1 else 0))
				s.health -= rng:next() * 0.004
				local i = step(s)
				if i.phase then
					phases ..= i.phase
				end
				if i.attack then
					hitting += 1
					assert(i.moveTo == nil and i.stop and i.state == "fight")
				end
				assert(not (i.hidden and s.brain.phase ~= 2))
				assert(s.minions <= r.abbess_summon_max)
				if s.health <= 0 then
					break
				end
			end
			assert(phases == "123", `fight {fight}: {phases}`)
			assert(hitting > 5, "she fought back")
		end
	end)
end
