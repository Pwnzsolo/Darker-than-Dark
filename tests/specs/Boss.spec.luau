local Boss = require("../../src/shared/Core/Boss")
local Hollowed = require("../../src/shared/Core/Hollowed")
local G = "../../src/shared/Data/Generated/"
local r = Hollowed.rules(require(G .. "Enemies/AiRules"))
local moveRows: any = require(G .. "Enemies/BossMoves")
local BOSSES = { "en_countess", "en_troll_king", "en_archfiend" }

local function v(x: number, z: number): any
	return { x = x, y = 0, z = z }
end

-- A hall of 22 by 22 metres that does what the server would do with each intent.
local function hall(boss: string, players: { any }): any
	return {
		brain = Boss.new({ centre = v(0, 0), half = v(11, 11) }, Boss.moves(moveRows, boss), 3),
		now = 0,
		pos = v(0, 0),
		health = 1,
		players = players,
		minions = 0,
		busy = false,
		hits = 0,
		cast = {} :: { [string]: number },
		shown = {} :: { any },
	}
end

local function step(s: any): any
	s.now += 0.2
	local i: any = Boss.step(s.brain, r, s.now, s.pos, s)
	if i.moveTo then
		local d = Hollowed.dist(s.pos, i.moveTo)
		local k = if d > 0 then math.min(1, 3.2 * i.speedMult * 0.2 / d) else 0
		s.pos = v(s.pos.x + (i.moveTo.x - s.pos.x) * k, s.pos.z + (i.moveTo.z - s.pos.z) * k)
	end
	s.pos = i.blinkTo or s.pos
	for _, m in i.marks do
		table.insert(s.shown, { mark = m, since = s.now })
	end
	if i.casting then
		s.cast[i.casting.move] = (s.cast[i.casting.move] or 0) + 1
	end
	if i.summon then
		s.minions += #i.summon.at
	end
	if i.reset then
		s.health, s.minions = 1, 0
	end
	return i
end

local function run(s: any, seconds: number, each: ((any) -> ())?)
	for _ = 1, math.round(seconds / 0.2) do
		local i = step(s)
		if each then
			each(i)
		end
	end
end

return function(T)
	T.test("boss: sleeps until someone comes into its hall", function()
		local p = { id = "a", pos = v(14, 0) }
		local s = hall("en_countess", { p })
		run(s, 10, function(i)
			T.eq(i.state, "asleep")
			T.eq(i.attack, nil)
		end)
		p.pos = v(9, 0)
		T.ok(step(s).woke)
		T.ok(not step(s).woke, "wakes once")
	end)

	T.test("boss: every boss uses every one of its moves, and calls no more monsters than allowed", function()
		for _, id in BOSSES do
			local s = hall(id, { { id = "a", pos = v(3, 0) }, { id = "b", pos = v(-9, 6) } })
			s.health = 0.3
			run(s, 90, function()
				T.ok(s.minions <= r.boss_minions_max, id .. " called too many")
			end)
			for _, m in Boss.moves(moveRows, id) do
				T.ok(s.cast[m.move], `{id} never used {m.move}`)
			end
		end
	end)

	T.test("boss: moves held back for later stay back while it is healthy", function()
		for _, id in BOSSES do
			local s = hall(id, { { id = "a", pos = v(3, 0) } })
			run(s, 90)
			for _, m in Boss.moves(moveRows, id) do
				T.ok(m.health_share == 1 or not s.cast[m.move], `{id} used {m.move} too early`)
			end
		end
	end)

	T.test("boss: every circle is shown for the whole warning before it goes off", function()
		for _, id in BOSSES do
			local s = hall(id, { { id = "a", pos = v(3, 0) }, { id = "b", pos = v(-9, 6) } })
			s.health = 0.3
			local cast = {}
			for _, m in Boss.moves(moveRows, id) do
				cast[m.damage] = m.cast_s
			end
			local n = 0
			run(s, 90, function(i)
				for _, b in i.blasts do
					n += 1
					for _, x in s.shown do
						if x.mark == b then
							T.ok(s.now - x.since >= cast[b.damage] - 1e-6, id .. ": went off early")
							return
						end
					end
					error(id .. ": went off without a warning")
				end
			end)
			T.ok(n > 5)
		end
	end)

	T.test("boss: stepping out of the circles in time avoids them all", function()
		for _, id in BOSSES do
			local p = { id = "a", pos = v(6, 0) }
			local s = hall(id, { p })
			s.health = 0.3
			run(s, 60, function(i)
				-- to the nearest spot no circle covers, at a walk
				local best, bestD = p.pos, math.huge
				for x = -10, 10 do
					for z = -10, 10 do
						local clear = true
						for _, b in s.brain.blasts do
							clear = clear and Hollowed.dist(b.pos, v(x, z)) > b.radius + 0.3
						end
						local d = Hollowed.dist(p.pos, v(x, z))
						if clear and d < bestD then
							best, bestD = v(x, z), d
						end
					end
				end
				local pace = math.min(1, 3 * 0.2 / math.max(bestD, 1e-6))
				p.pos = v(p.pos.x + (best.x - p.pos.x) * pace, p.pos.z + (best.z - p.pos.z) * pace)
				for _, b in i.blasts do
					T.ok(Hollowed.dist(b.pos, p.pos) > b.radius, id .. ": caught at a walk")
				end
			end)
		end
	end)

	T.test("boss: never leaves its hall, even to follow someone", function()
		for _, id in BOSSES do
			local p = { id = "a", pos = v(10.9, 10.9) }
			local s = hall(id, { p })
			run(s, 60, function()
				p.pos = v(if s.now % 20 < 10 then 10.9 else 13, 10.9)
				T.ok(math.abs(s.pos.x) <= 10.01 and math.abs(s.pos.z) <= 10.01, id .. " is at its door")
			end)
		end
	end)

	T.test("boss: goes home and starts over when its hall stays empty", function()
		local p = { id = "a", pos = v(9, 9) }
		local s = hall("en_troll_king", { p })
		run(s, 12)
		s.health, s.minions = 0.4, 3
		p.pos = v(30, 0)
		local reset = 0
		run(s, r.boss_reset_s - 1, function(i)
			reset += if i.reset then 1 else 0
		end)
		T.eq(reset, 0, "gives up too soon")
		run(s, 15, function(i)
			reset += if i.reset then 1 else 0
			T.eq(#i.blasts, 0)
		end)
		T.eq(reset, 1)
		T.eq(s.health, 1)
		T.ok(Hollowed.dist(s.pos, v(0, 0)) <= 1.5)
		p.pos = v(5, 0)
		T.ok(step(s).woke, "can be woken again")
	end)

	T.test("boss: rages once when it is nearly beaten, and is faster for it", function()
		local s = hall("en_archfiend", { { id = "a", pos = v(8, 0) } })
		run(s, 2)
		s.health = 0.2
		local raged, fast = 0, false
		run(s, 20, function(i)
			raged += if i.raged then 1 else 0
			fast = fast or i.speedMult > 1
		end)
		T.eq(raged, 1)
		T.ok(fast)
	end)

	T.test("boss: starts nothing in the middle of a blow", function()
		local s = hall("en_countess", { { id = "a", pos = v(1, 0) } })
		s.busy = true
		run(s, 30, function(i)
			T.eq(i.attack, nil)
			T.eq(i.casting, nil)
		end)
	end)
end
