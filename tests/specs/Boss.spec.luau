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
	if i.rush then
		s.pos = i.rush.to
		s.rushes = (s.rushes or 0) + 1
	end
	if i.mirror then
		s.copies = #i.mirror.at
	elseif i.unmask then
		s.copies = 0
	end
	if i.shell then
		s.hearts = #i.shell.at
	elseif i.shellEnds then
		s.hearts = 0
	end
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

	-- Runs until `what` is in an intent, and gives that intent back.
	local function untilHas(s: any, what: string, seconds: number): any
		for _ = 1, math.round(seconds / 0.2) do
			local i = step(s)
			if i[what] then
				return i
			end
		end
		error("no " .. what)
	end

	T.test("boss: Velmora dives three times, each down a lane that was shown first", function()
		local s = hall("en_countess", { { id = "a", pos = v(6, 2) } })
		local lane = untilHas(s, "lane", 20).lane
		for n = 1, 3 do
			T.ok(lane.at - s.now >= 0.8, "time to step aside")
			local rush = untilHas(s, "rush", 3).rush
			T.ok(s.now >= lane.at - 1e-6, "not before the lane is full")
			T.ok(Hollowed.dist(rush.to, lane.to) < 1e-6, "down the lane that was shown")
			T.ok(Boss.inside(s.brain.arena, rush.to))
			if n < 3 then
				lane = untilHas(s, "lane", 3).lane
			end
		end
		run(s, 3)
		T.eq(s.rushes, 3)
		T.eq(s.brain.exposedUntil, 0, "her dives never daze her")
	end)

	T.test("boss: Mossback is dazed when his charge hits nobody, and only then", function()
		for _, struck in { false, true } do
			local s = hall("en_troll_king", { { id = "a", pos = v(6, 2) } })
			untilHas(s, "rush", 20)
			s.struck = struck
			local dazed, blows = 0, 0
			run(s, 4, function(i)
				dazed += if i.exposed then 1 else 0
				blows += if i.state == "exposed" and (i.attack or i.casting) then 1 else 0
			end)
			T.eq(dazed, if struck then 0 else 1)
			T.eq(blows, 0, "does nothing while it is dazed")
			T.ok(struck or Boss.takenMult(s.brain, r, s.now, 1) == r.boss_exposed_mult)
		end
	end)

	T.test("boss: the Masquerade ends when she is found, or when time runs out", function()
		for _, found in { true, false } do
			local s = hall("en_countess", { { id = "a", pos = v(3, 0) } })
			s.health = 0.7
			local at = untilHas(s, "mirror", 60).mirror.at
			T.eq(#at, 3)
			for _, p in at do
				T.ok(Hollowed.dist(p, s.pos) > 2, "she stands apart from the false ones")
			end
			run(s, 2, function(i)
				T.eq(i.state, "mirror")
				T.eq(i.attack, nil)
			end)
			if found then
				s.health -= 0.01
				local i = step(s)
				T.eq(i.unmask, "found")
				T.eq(i.exposed, 5)
			else
				local i = untilHas(s, "unmask", 9)
				T.eq(i.unmask, "missed")
				T.eq(i.exposed, nil)
			end
		end
	end)

	T.test("boss: a false one that breaks goes off a moment later, after a warning", function()
		local s = hall("en_countess", { { id = "a", pos = v(3, 0) } })
		s.health = 0.7
		untilHas(s, "mirror", 60)
		local b: any = Boss.copyBroken(s.brain, v(2, 2), s.now)
		T.ok(b.at - s.now >= 1)
		local went = false
		run(s, 2, function(i)
			went = went or table.find(i.blasts, b) ~= nil
		end)
		T.ok(went)
	end)

	T.test("boss: Ashmaw's shell holds until the last crystal, then he is open", function()
		local s = hall("en_archfiend", { { id = "a", pos = v(3, 0) } })
		s.health = 0.7
		local at = untilHas(s, "shell", 60).shell.at
		T.eq(#at, 2, "alone there are two crystals")
		run(s, 3)
		T.eq(Boss.takenMult(s.brain, r, s.now, 1), r.boss_shell_mult)
		s.hearts = 0
		local i = step(s)
		T.eq(i.shellEnds, "broken")
		T.eq(i.exposed, 6)
		T.eq(i.state, "exposed")
		T.eq(Boss.takenMult(s.brain, r, s.now, 1), r.boss_exposed_mult)
		run(s, 7)
		T.eq(Boss.takenMult(s.brain, r, s.now, 1), 1)
	end)

	T.test("boss: a shell nobody breaks fades by itself, without a reward", function()
		local s = hall("en_archfiend", { { id = "a", pos = v(3, 0) } })
		s.health = 0.7
		untilHas(s, "shell", 60)
		local i = untilHas(s, "shellEnds", 23)
		T.eq(i.shellEnds, "faded")
		T.eq(i.exposed, nil)
	end)

	T.test("boss: a bigger party faces more crystals and a tougher boss, but is still quicker", function()
		local shell: any = nil
		for _, m in Boss.moves(moveRows, "en_archfiend") do
			shell = if m.kind == "shell" then m else shell
		end
		T.eq(Boss.hearts(shell, 1), 2)
		T.eq(Boss.hearts(shell, 4), 5)
		T.eq(Boss.hearts(shell, 9), 5)
		local s = hall("en_archfiend", {})
		local one, four = Boss.takenMult(s.brain, r, 0, 1), Boss.takenMult(s.brain, r, 0, 4)
		T.eq(one, 1)
		T.ok(four < one and four * 4 > one)
	end)

	T.test("boss: an empty hall ends the Masquerade, the shell and a charge too", function()
		for id, what in { en_countess = "mirror", en_archfiend = "shell", en_troll_king = "lane" } do
			local p = { id = "a", pos = v(3, 0) }
			local s = hall(id, { p })
			s.health = 0.7
			untilHas(s, what, 60)
			p.pos = v(40, 0)
			untilHas(s, "reset", r.boss_reset_s + 20)
			local b = s.brain
			T.ok(not (b.mirror or b.shell or b.rush or b.beam or b.cast or b.awake))
		end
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
