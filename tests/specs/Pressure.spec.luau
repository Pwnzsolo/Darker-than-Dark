local Combat = require("../../src/shared/Core/Combat")
local Pressure = require("../../src/shared/Core/Pressure")
local G = "../../src/shared/Data/Generated/"
local rows = Pressure.rows(require(G .. "Enemies/FloorPressure"))
local rules = Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))

local function one(
	id: string,
	order: number,
	d: number,
	target: string?,
	elite: boolean?,
	busy: boolean?
): any
	return {
		id = id,
		order = order,
		target = target or "p",
		d = d,
		elite = elite == true,
		busy = busy == true,
	}
end

local function count(s: any): number
	local n = 0
	for _ in s.turns do
		n += 1
	end
	return n
end

return function(T)
	local first = rows[1]
	local function row()
		return first
	end

	T.test("pressure: only the nearest go for a player, and each player has their own", function()
		local s = Pressure.new()
		Pressure.assign(s, row, { one("a", 1, 2), one("b", 2, 3), one("c", 3, 4), one("d", 4, 2, "q") })
		T.eq(count(s), first.attackers + 1)
		T.ok(Pressure.may(s, "a", "p") and Pressure.may(s, "b", "p") and Pressure.may(s, "d", "q"))
		T.ok(not Pressure.may(s, "c", "p"))
		T.ok(not Pressure.may(s, "d", "p"), "a turn is for one player only")
	end)

	T.test(
		"pressure: a turn isn't lost for a hand's breadth or in the middle of a blow, but goes on after a death",
		function()
			local s = Pressure.new()
			Pressure.assign(s, row, { one("a", 1, 2), one("b", 2, 2.5), one("c", 3, 3) })
			Pressure.assign(s, row, { one("a", 1, 2), one("b", 2, 3), one("c", 3, 2.5) })
			T.ok(Pressure.may(s, "b", "p"))
			Pressure.assign(s, row, { one("a", 1, 2), one("b", 2, 6, "p", false, true), one("c", 3, 1) })
			T.ok(Pressure.may(s, "b", "p"), "it is striking")
			Pressure.assign(s, row, { one("a", 1, 2), one("c", 3, 3) })
			T.ok(Pressure.may(s, "c", "p"))
		end
	)

	T.test("pressure: the big ones go first, and the last floor knows no turns", function()
		local s = Pressure.new()
		Pressure.assign(s, row, { one("a", 1, 2), one("b", 2, 2), one("wolf", 3, 4, "p", true) })
		T.ok(Pressure.may(s, "wolf", "p"))
		local all = {}
		for i = 1, 20 do
			table.insert(all, one("m" .. i, i, 2))
		end
		Pressure.assign(s, function()
			return rows[3]
		end, all)
		T.eq(count(s), 20)
	end)

	T.test("pressure: a moment before the first blow, and never two at once", function()
		local s = Pressure.new()
		T.eq(Pressure.blow(s, first, 0, "a", "p"), false)
		T.eq(Pressure.blow(s, first, 0, "b", "p"), false)
		local t = first.first_blow_s + 0.01
		T.eq(Pressure.blow(s, first, t, "a", "p"), true)
		T.eq(Pressure.blow(s, first, t, "b", "p"), false)
		T.eq(Pressure.blow(s, first, t + first.blow_gap_s + 0.01, "b", "p"), true)
		T.eq(Pressure.blow(s, rows[3], 100, "z", "q"), true, "none of it on the last floor")
	end)

	T.test("pressure: it forgets those who are gone", function()
		local s = Pressure.new()
		Pressure.assign(s, row, { one("a", 1, 2) })
		Pressure.blow(s, first, 0, "a", "p")
		Pressure.blow(s, first, 5, "a", "p")
		Pressure.assign(s, row, {})
		T.eq(next(s.turns), nil)
		T.eq(next(s.metAt), nil)
		T.eq(next(s.blowAt), nil)
	end)

	T.test("pressure: the others wait out of the way", function()
		local p = { x = 0, y = 0, z = 0 }
		T.eq(Pressure.hold({ x = 3.2, y = 0, z = 0 }, p), nil)
		T.ok(math.abs((Pressure.hold({ x = 1, y = 0, z = 0 }, p) :: any).x - Pressure.HOLD_M) < 1e-6)
		T.ok(Pressure.hold(p, p) ~= nil, "on top of each other")
	end)

	T.test("pressure: small packs by the entrance and no big ones, a limit on every room", function()
		local n, big = Pressure.pack(first, 1, 4, 0)
		T.eq(n, first.entrance_pack)
		T.eq(big, false)
		n, big = Pressure.pack(first, 2, 4, 0)
		T.eq(n, math.min(first.entrance_pack + 1, first.pack_max))
		T.eq(big, true)
		T.eq((Pressure.pack(first, 5, 4, 0)), first.pack_max)
		T.eq((Pressure.pack(first, 5, 3, first.room_max - 1)), 1)
		T.eq((Pressure.pack(first, 5, 3, first.room_max)), 0)
		T.eq((Pressure.pack(rows[3], 1, 4, 30)), 4)
		T.eq((Pressure.pack(nil, 1, 4, 30)), 4)
	end)

	T.test("pressure: a slower wind-up moves the blow, not how long it lasts", function()
		local f = Combat.newFighter({ base_health = 50, resource_max = 100, resource_regen = 25 })
		Combat.startAttack(f, rules, "hollowed_swipe", 0, first.windup_mult)
		local a = rules.attacks.hollowed_swipe
		T.ok(math.abs(f.windupMs - a.windup_ms * first.windup_mult) < 1e-6)
		Combat.update(f, rules, f.windupMs - 1)
		T.eq(f.phase, "windup")
		Combat.update(f, rules, f.windupMs + 1)
		T.eq(f.phase, "active")
		Combat.update(f, rules, f.windupMs + a.active_ms + 1)
		T.eq(f.phase, "recovery")
	end)

	T.test("pressure: whoever walks back is out of the blow, whoever stands still is not", function()
		-- as Combatants.swing measures it: 2.57 m of box, and about 0.17 m for the arm or leg it meets
		local BOX, PAD, STRIKES_FROM = 9 / 3.5, 0.17, 2
		local SEES = 0.2 -- how long a player needs to answer the glow
		for floor, r in rows do
			local reach = BOX * r.reach_mult + PAD
			T.ok(reach >= STRIKES_FROM * 0.95, `floor {floor}: standing still must not be a way out`)
			if floor == 1 or floor == 4 then
				local windup = 0.5 * r.windup_mult
				local crept = 0.28
				-- from the 1.08 m measured in Studio, at the 2.97 m/s of a Warrior
				T.ok(1.08 - crept + 2.97 * (windup - SEES) > reach, `floor {floor}: stepping back must do`)
			end
		end
	end)
end
