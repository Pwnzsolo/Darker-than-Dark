local RaidTimeline = require("../../src/shared/Core/RaidTimeline")
local Rng = require("../../src/shared/Core/Rng")
local rows: any = require("../../src/shared/Data/Generated/Raid/RaidTimeline")
local murk: any = require("../../src/shared/Data/Generated/Raid/RaidRules")
local rules = RaidTimeline.rules(rows, murk, 3)
local SITES = { "chapel", "well", "gatehouse" }

local function near(T: any, a: number, b: number, msg: string?)
	T.ok(math.abs(a - b) < 1e-6, `{msg or ""} expected {b}, got {a}`)
end

return function(T)
	T.test("R1: a full raid at 10 steps a second fires every row once, on time and in order", function()
		local t = RaidTimeline.new(rules, 1, SITES)
		local n = 0
		for tick = 0, 17000 do
			local clock = tick / 10
			for _, e in RaidTimeline.advance(t, clock) do
				n += 1
				T.eq(e.kind, rows[n].event)
				T.eq(e.layer, rows[n].layer)
				T.eq(e.at, rows[n].time_s)
				T.ok(clock - e.at < 0.11)
			end
		end
		T.eq(n, #rows)
		T.eq(#RaidTimeline.advance(t, 1e9), 0)
	end)

	T.test("timeline: random steps, stalls and a clock that repeats lose and double nothing", function()
		local rng = Rng.new(20)
		for seed = 1, 200 do
			local t = RaidTimeline.new(rules, seed, SITES)
			local clock, seen = 0, {}
			while clock < 1700 do
				clock += rng:next() * (if rng:int(1, 10) == 1 then 500 else 5)
				for _ = 1, rng:int(1, 2) do
					for _, e in RaidTimeline.advance(t, clock) do
						table.insert(seen, e.kind .. e.layer)
					end
				end
			end
			T.eq(#seen, #rows)
			for i, r in rows do
				T.eq(seen[i], r.event .. r.layer)
			end
		end
	end)

	T.test("timeline: warnings say when, and only the lighting beacon says where", function()
		local t = RaidTimeline.new(rules, 7, SITES)
		for _, e in RaidTimeline.advance(t, 2000) do
			if e.kind == "murk_warning" then
				T.eq((e.leadsTo :: number) - e.at, rules.p.warning_lead_s)
			elseif e.kind == "last_light_warning" then
				T.eq((e.leadsTo :: number) - e.at, 120)
			else
				T.eq(e.leadsTo, nil)
			end
			T.eq(e.site ~= nil, e.kind == "last_light", e.kind)
		end
	end)

	T.test("timeline: the seed picks the Last Light site, all of them about as often", function()
		local count: { [string]: number } = {}
		for seed = 1, 3000 do
			local site = RaidTimeline.new(rules, seed, SITES).site
			T.eq(site, RaidTimeline.new(rules, seed, SITES).site)
			count[site] = (count[site] or 0) + 1
		end
		for _, site in SITES do
			T.ok(count[site] > 850 and count[site] < 1150, `{site}: {count[site]}`)
		end
		T.eq(RaidTimeline.new(rules, 1, {}).site, nil)
	end)

	T.test("timeline: layers seal at the warning and are swallowed after it", function()
		local function states(clock: number): string
			local out = {}
			for layer = 1, 3 do
				table.insert(out, RaidTimeline.layerState(rules, layer, clock))
			end
			return table.concat(out, " ")
		end
		T.eq(states(0), "open open open")
		T.eq(states(599.9), "open open open")
		T.eq(states(600), "open open sealed")
		T.eq(states(840), "open open swallowed")
		T.eq(states(1080), "open sealed swallowed")
		T.eq(states(1320), "open swallowed swallowed")
		T.eq(states(1680), "swallowed swallowed swallowed")
	end)

	T.test("timeline: ways down seal, ways up never do", function()
		T.eq(RaidTimeline.canEnter(rules, 2, 3, 599), true)
		T.eq(RaidTimeline.canEnter(rules, 2, 3, 600), false)
		T.eq(RaidTimeline.canEnter(rules, 1, 2, 600), true)
		T.eq(RaidTimeline.canEnter(rules, 1, 2, 1080), false)
		for clock = 0, 1700, 50 do
			T.ok(RaidTimeline.canEnter(rules, 3, 2, clock) and RaidTimeline.canEnter(rules, 2, 1, clock))
		end
	end)

	T.test("timeline: ropes, Last Light, the end and the HUD timer", function()
		T.eq(RaidTimeline.ropesOpenAt(rules), 360)
		T.eq(RaidTimeline.lastLightLit(rules, 1559), false)
		T.eq(RaidTimeline.lastLightLit(rules, 1560), true)
		T.eq(RaidTimeline.lastLightLit(rules, 1680), false)
		T.eq(RaidTimeline.ended(rules, 1679), false)
		T.eq(RaidTimeline.ended(rules, 1680), true)
		local e: any, left = RaidTimeline.next(rules, 590)
		T.eq(e.kind, "murk_warning")
		T.eq(left, 10)
		T.eq(RaidTimeline.next(rules, 1680), nil)
	end)

	T.test("timeline: a map with one layer has no Murk events until the end", function()
		local one = RaidTimeline.rules(rows, murk, 1)
		local seen = {}
		for _, e in RaidTimeline.advance(RaidTimeline.new(one, 1, SITES), 2000) do
			table.insert(seen, e.kind)
		end
		T.eq(table.concat(seen, " "), "raid_start rope_climbs_open last_light_warning last_light raid_end")
		T.eq(RaidTimeline.layerState(one, 1, 1400), "open")
	end)

	T.test("R2: Murk damage ramps, and nobody lives 30 s in it", function()
		T.eq(RaidTimeline.murkRate(rules, 0), 5)
		T.eq(RaidTimeline.murkRate(rules, 9.9), 5)
		T.eq(RaidTimeline.murkRate(rules, 10), 6)
		local _, damage = RaidTimeline.murkStep(rules, 0, true, 30)
		near(T, damage, 50 + 60 + 70)
		T.ok(damage > 130, "more than a Warrior's health")
	end)

	T.test("murk: damage doesn't depend on the step length", function()
		local rng = Rng.new(3)
		for _ = 1, 200 do
			local exposure, total, clock = 0, 0, 0
			while clock < 45 do
				local dt = math.min(45 - clock, rng:next() * 4)
				local d
				exposure, d = RaidTimeline.murkStep(rules, exposure, true, dt)
				total += d
				clock += dt
			end
			near(T, total, 50 + 60 + 70 + 80 + 45)
		end
	end)

	T.test("murk: stepping out for a moment doesn't reset the ramp", function()
		local e = RaidTimeline.murkStep(rules, 0, true, 25)
		local d
		e, d = RaidTimeline.murkStep(rules, e, false, 2)
		T.eq(e, 23)
		T.eq(d, 0)
		T.eq((RaidTimeline.murkStep(rules, e, false, 60)), 0)
	end)

	T.test("murk: light shrinks and monsters hit harder only on swallowed layers", function()
		T.eq(RaidTimeline.murkEffects(rules, 3, 839).lightRadius, 1)
		local m = RaidTimeline.murkEffects(rules, 3, 840)
		T.eq(m.lightRadius, 0.5)
		T.eq(m.monsterDamage, 1.3)
		T.eq(RaidTimeline.murkEffects(rules, 2, 840).monsterDamage, 1)
	end)
end
