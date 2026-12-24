local Bulwark = require("../../src/shared/Core/Bulwark")
local ChoirSister = require("../../src/shared/Core/ChoirSister")
local Gloamstalker = require("../../src/shared/Core/Gloamstalker")
local Hollowed = require("../../src/shared/Core/Hollowed")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/"
local r = Hollowed.rules(require(G .. "Enemies/AiRules"))
local rows: { [string]: any } = {}
for _, e in require(G .. "Enemies/Enemies") :: any do
	rows[e.id] = e
end
local attacks: { [string]: any } = {}
for _, a in require(G .. "Combat/Attacks") :: any do
	attacks[a.id] = a
end

local dist = Hollowed.dist

local function v(x: number, z: number?): any
	return { x = x, y = 0, z = z or 0 }
end

local function player(id: string, x: number, z: number?, extra: any?): any
	local p = { id = id, pos = v(x, z), visible = true }
	for k, value in extra or {} do
		(p :: any)[k] = value
	end
	return p
end

local function near(T: any, a: number, b: number, msg: string?)
	T.ok(math.abs(a - b) < 1e-3, `{msg or ""} expected {b}, got {a}`)
end

-- Walk up to `speed` metres per second towards where the intent says.
local function walk(pos: any, intent: any, speed: number, dt: number): any
	if intent.moveTo == nil then
		return pos
	end
	local d = dist(pos, intent.moveTo)
	local k = if d > 0 then math.min(1, speed * dt / d) else 0
	return v(pos.x + (intent.moveTo.x - pos.x) * k, pos.z + (intent.moveTo.z - pos.z) * k)
end

return function(T)
	T.test("elites: attacks have the readable wind-ups the spec asks for", function()
		for _, id in { "choir_dirge", "gloam_pounce", "bulwark_slam", "bulwark_cleave", "bulwark_charge" } do
			T.ok(attacks[id].windup_ms >= 700, id)
		end
		T.ok(attacks.choir_spear.windup_ms >= 400 and attacks.gloam_rake.windup_ms >= 400)
		T.eq(attacks.choir_dirge.windup_ms, 1500)
		T.eq(attacks.bulwark_cleave.windup_ms, 1000)
	end)

	-- Choir Sister ----------------------------------------------------------------------------------

	local function sister(): any
		return ChoirSister.new(v(0), 1, rows.en_choir_sister)
	end

	T.test("choir sister: wanders quietly until something happens", function()
		local b = sister()
		for t = 0, 30 do
			local i = ChoirSister.step(b, r, t, v(0), {}, { player("p", 40) }, { { id = "h", pos = v(2) } })
			T.eq(i.state, "wander")
			T.eq(i.sing, nil)
		end
	end)

	T.test("choir sister: sings for undead within 12 m, and stands behind the nearest", function()
		local b = sister()
		local allies =
			{ { id = "a", pos = v(5) }, { id = "b", pos = v(-11) }, { id = "far", pos = v(0, 14) } }
		local i = ChoirSister.step(b, r, 0, v(0), {}, { player("p", 20) }, allies)
		T.eq(i.state, "sing")
		T.eq(table.concat(i.sing :: any, ","), "a,b")
		b.nextAttack = 99
		i = ChoirSister.step(b, r, 0.2, v(8), {}, { player("p", 20) }, allies)
		near(T, (i.moveTo :: any).x, 0, "5 m on the far side of `a` from the player")
	end)

	T.test("choir sister: the song is 20% damage and 2 health a second, and fades by itself", function()
		local by = {}
		for _, e in ChoirSister.songEffects(r) do
			by[e.stat] = e
		end
		T.eq(by.damage_dealt_pct.value, 20)
		T.eq(by.health_per_s.value, 2)
		T.ok(by.health_per_s.duration > 0.5 and by.health_per_s.duration <= 2)
	end)

	T.test("choir sister: a stagger silences her for 6 s", function()
		local b = sister()
		local allies = { { id = "a", pos = v(5) } }
		local players = { player("p", 12) }
		ChoirSister.step(b, r, 0, v(0), {}, players, allies)
		ChoirSister.interrupted(b, r, 1)
		for t = 1, 6 do
			local i = ChoirSister.step(b, r, t, v(0), {}, players, allies)
			T.eq(i.sing, nil)
			T.eq(i.attack, nil)
		end
		T.ok(ChoirSister.step(b, r, 7, v(0), {}, players, allies).sing)
	end)

	T.test("choir sister: Dirge up close, spears further away, never too often", function()
		local b = sister()
		local allies = { { id = "a", pos = v(2) } }
		local seen, last = {}, -99
		for tick = 0, 150 do
			local t = tick / 5
			local i = ChoirSister.step(b, r, t, v(-3), {}, { player("p", 6) }, allies)
			if i.attack then
				T.ok(t - last >= rows.en_choir_sister.attack_interval_s - 1e-6)
				last = t
				table.insert(seen, i.attackId)
			end
		end
		T.eq(table.concat(seen, " ", 1, 4), "choir_dirge choir_spear choir_spear choir_spear")
		T.eq(select(2, string.gsub(table.concat(seen, " "), "dirge", "")), 3)
		local far = ChoirSister.step(sister(), r, 0, v(-3), {}, { player("p", 16) }, allies)
		T.eq(far.attack, nil, "19 m is too far")
	end)

	T.test("choir sister: backs away from a torch, but not from someone in the dark", function()
		local b = sister()
		local allies = { { id = "a", pos = v(3) } }
		local i = ChoirSister.step(b, r, 0, v(0), {}, { player("p", 6, 0, { light = 1 }) }, allies)
		T.eq(i.state, "flee")
		T.ok((i.moveTo :: any).x < 0)
		T.ok(i.sing, "she still sings")
		i = ChoirSister.step(sister(), r, 0, v(0), {}, { player("p", 6) }, allies)
		T.eq(i.state, "sing")
	end)

	T.test("choir sister: alone, she runs to other undead; with none, away; cornered, she fights", function()
		local i = ChoirSister.step(
			sister(),
			r,
			0,
			v(0),
			{},
			{ player("p", 8) },
			{ { id = "a", pos = v(-40) } }
		)
		T.eq(i.state, "flee")
		T.ok((i.moveTo :: any).x < -30)
		local b = sister()
		local fought = false
		for tick = 0, 20 do -- a wall behind her: she never moves
			i = ChoirSister.step(b, r, tick / 5, v(0), {}, { player("p", 8) }, {})
			if i.attack then
				fought = true
			elseif not fought then
				T.ok((i.moveTo :: any).x < 0)
			end
		end
		T.ok(fought)
	end)

	T.test("choir sister: a noise makes her sing before anyone is seen, then she calms down", function()
		local b = sister()
		local allies = { { id = "a", pos = v(5) } }
		local noise = { pos = v(10), radius = 15, at = 0 }
		T.ok(ChoirSister.step(b, r, 0, v(0), { noise }, {}, allies).sing)
		T.eq(ChoirSister.step(b, r, r.give_up_s + 0.1, v(0), {}, {}, allies).state, "wander")
	end)

	-- Gloamstalker ----------------------------------------------------------------------------------

	local function stalker(): any
		return Gloamstalker.new(v(0), 1, rows.en_gloamstalker)
	end

	T.test("gloamstalker: hidden in the dark; light shows and slows it", function()
		local b = stalker()
		local i = Gloamstalker.step(b, r, 0, v(0), {}, {}, false)
		T.eq(i.hidden, true)
		T.eq(i.speedMult, 1)
		i = Gloamstalker.step(b, r, 1, v(0), {}, {}, true)
		T.eq(i.hidden, false)
		T.eq(i.speedMult, 0.7)
	end)

	T.test("gloamstalker: picks the straggler, not the nearest", function()
		local b = stalker()
		local team = { player("a", 8), player("b", 9), player("last", 15, 3) }
		Gloamstalker.step(b, r, 0, v(0), {}, team, false)
		T.eq(b.target, "last")
		team[3].light = 1
		local c = stalker()
		Gloamstalker.step(c, r, 0, v(0), {}, team, false)
		T.ok(c.target ~= "last", "a torch at the rear keeps it off")
	end)

	T.test("gloamstalker: follows a group from behind, and waits", function()
		local b = stalker()
		local look = { facing = v(1) }
		local team = { player("a", 15, 0, look), player("b", 17, 0, look) }
		local i = Gloamstalker.step(b, r, 0, v(0), {}, team, false)
		T.eq(i.state, "stalk")
		near(T, (i.moveTo :: any).x, (if b.target == "a" then 15 else 17) - r.gloam_stalk_m)
		for t = 1, r.gloam_patience_s - 1 do
			T.eq(Gloamstalker.step(b, r, t, v(6), {}, team, false).state, "stalk")
		end
		T.eq(
			Gloamstalker.step(b, r, r.gloam_patience_s, v(6), {}, team, false).state,
			"strike",
			"patience ends"
		)
	end)

	T.test("gloamstalker: pounces on someone alone, rakes twice, then slips away", function()
		local b, pos, seen = stalker(), v(0), {}
		local p = player("p", 12)
		local after = 0
		for tick = 0, 75 do
			local t = tick / 5
			local i = Gloamstalker.step(b, r, t, pos, {}, { p }, false)
			if i.attack then
				table.insert(seen, i.attackId)
				T.eq(i.hidden, false, "seen while it attacks")
			end
			if i.state == "retreat" then
				after = math.max(after, dist(pos, p.pos))
			end
			pos = walk(pos, i, 4.8, 0.2)
			if #seen >= 3 and i.state == "stalk" then
				break
			end
		end
		T.eq(table.concat(seen, " "), "gloam_pounce gloam_rake gloam_rake")
		T.ok(after > 15, "far away again: " .. after)
	end)

	T.test("gloamstalker: a strike that takes too long, or loses its prey, ends", function()
		local b = stalker()
		local p = player("p", 12)
		Gloamstalker.step(b, r, 0, v(0), {}, { p }, false)
		T.eq(b.state, "strike")
		T.eq(Gloamstalker.step(b, r, r.gloam_strike_s + 0.1, v(0), {}, { p }, false).state, "retreat")
		b = stalker()
		Gloamstalker.step(b, r, 0, v(0), {}, { p }, false)
		p.visible = false
		T.eq(Gloamstalker.step(b, r, 0.2, v(0), {}, { p }, false).state, "retreat")
	end)

	T.test("gloamstalker: cornered while retreating, it claws back", function()
		local b = stalker()
		b.state, b.since, b.goal, b.lastSense = "retreat", 0, v(1.5), 0
		local clawed = false
		for tick = 0, 15 do
			clawed = clawed
				or Gloamstalker.step(b, r, tick / 5, v(0), {}, { player("p", 1.5) }, false).attackId
					== "gloam_rake"
		end
		T.ok(clawed)
	end)

	T.test("gloamstalker: goes to look at a noise and gives up later", function()
		local b = stalker()
		local i = Gloamstalker.step(b, r, 0, v(0), { { pos = v(12), radius = 15, at = 0 } }, {}, false)
		T.eq((i.moveTo :: any).x, 12)
		T.eq(Gloamstalker.step(b, r, r.give_up_s + 0.1, v(0), {}, {}, false).state, "wander")
	end)

	-- Ossuary Bulwark -------------------------------------------------------------------------------

	local function bulwark(): any
		return Bulwark.new(v(0), v(1), rows.en_bulwark)
	end

	T.test(
		"E3: the shield blocks everything from the front 140 degrees, and flanks take half again",
		function()
			local east = v(1)
			for deg = -180, 175, 5 do
				local from = v(math.cos(math.rad(deg)) * 3, math.sin(math.rad(deg)) * 3)
				local front = math.abs(deg) <= 70
				T.eq(Bulwark.blocks(r, east, true, v(0), from), front, deg .. " degrees")
				T.eq(Bulwark.flankMult(r, east, v(0), from), if front then 1 else 1.5)
				T.eq(Bulwark.blocks(r, east, false, v(0), from), false, "guard down")
			end
		end
	)

	T.test("bulwark: turns 60 degrees a second, the short way round", function()
		local b = bulwark()
		local p = player("p", 0, -5)
		Bulwark.step(b, r, 0, v(0), {}, { p }, false)
		local i = Bulwark.step(b, r, 0.5, v(0), {}, { p }, false)
		near(T, math.deg(math.atan2(i.facing.z, i.facing.x)), -30)
		for tick = 6, 20 do
			i = Bulwark.step(b, r, tick / 10, v(0), {}, { p }, false)
		end
		near(T, i.facing.z, -1)
		b.yaw = math.rad(170)
		p.pos = v(-5, -0.9)
		Bulwark.step(b, r, 2.2, v(0), {}, { p }, false)
		T.ok(b.yaw > math.rad(170), "through 180, not back round")
	end)

	T.test("bulwark: a player who keeps circling gets behind it", function()
		local b = bulwark()
		local flanked = 0
		for tick = 0, 100 do
			local a = tick / 10 * 1.6 -- 2.5 m away at 4 m/s
			local p = player("p", math.cos(a) * 2.5, math.sin(a) * 2.5)
			local i = Bulwark.step(b, r, tick / 10, v(0), {}, { p }, false)
			if not Bulwark.blocks(r, i.facing, i.guard, v(0), p.pos) then
				flanked += 1
			end
		end
		T.ok(flanked > 40, "open " .. flanked .. " of 100")
	end)

	T.test("bulwark: a stagger drops the guard and stops it", function()
		local b = bulwark()
		local p = player("p", 2)
		Bulwark.step(b, r, 0, v(0), {}, { p }, false)
		Bulwark.staggered(b, 10, r.bulwark_open_s)
		Bulwark.staggered(b, 10, 0.5) -- a shorter one doesn't cut it short
		p.pos = v(-2)
		local i = Bulwark.step(b, r, 11.9, v(0), {}, { p }, false)
		T.eq(i.guard, false)
		T.eq(i.attack, nil)
		near(T, i.facing.x, 1, "it can't turn either")
		T.eq(Bulwark.step(b, r, 12, v(0), {}, { p }, false).guard, true)
	end)

	T.test("bulwark: slam and cleave in turn, only at what is in front, and not while busy", function()
		local b = bulwark()
		local seen = {}
		for tick = 0, 60 do
			local i = Bulwark.step(b, r, tick / 5, v(0), {}, { player("p", 2) }, false)
			table.insert(seen, i.attackId)
		end
		T.eq(table.concat(seen, " ", 1, 4), "bulwark_slam bulwark_cleave bulwark_slam bulwark_cleave")
		T.eq(Bulwark.step(bulwark(), r, 0, v(0), {}, { player("p", -2) }, false).attack, nil, "behind it")
		b = bulwark()
		b.yaw = 1
		local i = Bulwark.step(b, r, 0, v(0), {}, { player("p", 2) }, true)
		i = Bulwark.step(b, r, 1, v(0), {}, { player("p", 2) }, true)
		T.eq(i.attack, nil)
		near(T, i.facing.x, math.cos(1), "doesn't turn during an attack")
	end)

	T.test("bulwark: charges in a straight line, inside its leash, with a pause between", function()
		local b = bulwark()
		local i = Bulwark.step(b, r, 0, v(0), {}, { player("p", 6) }, false)
		T.eq(i.attackId, "bulwark_charge")
		near(T, (i.chargeTo :: any).x, r.bulwark_charge_m)
		for tick = 1, 49 do
			i = Bulwark.step(b, r, tick / 5, v(0), {}, { player("p", 6) }, false)
			T.ok(i.attackId ~= "bulwark_charge")
		end
		i = Bulwark.step(b, r, 10, v(0), {}, { player("p", 6) }, false)
		T.eq(i.attackId, "bulwark_charge")
		b = bulwark()
		i = Bulwark.step(b, r, 0, v(8), {}, { player("p", 14) }, false)
		T.ok(i.chargeTo == nil or (i.chargeTo :: any).x <= r.bulwark_leash_m)
	end)

	T.test("bulwark: a taunt holds it", function()
		local b = bulwark()
		local a, c = player("near", 2), player("shout", 5, 1, { taunting = true })
		Bulwark.step(b, r, 0, v(0), {}, { a, c }, false)
		T.eq(b.target, "shout")
		c.taunting = nil
		Bulwark.step(b, r, 1, v(0), {}, { a, c }, false)
		T.eq(b.target, "near")
	end)

	T.test("bulwark: ignores players beyond its leash and goes back to its post", function()
		local b, pos = bulwark(), v(0)
		T.eq(Bulwark.step(b, r, 0, pos, {}, { player("p", 15.5) }, false).state, "guard")
		local p = player("p", 9)
		for tick = 1, 30 do
			local i = Bulwark.step(b, r, tick / 5, pos, {}, { p }, false)
			pos = walk(pos, i, 2.4, 0.2)
			p.pos = v(9 + tick / 3)
			T.ok(dist(pos, v(0)) <= r.bulwark_leash_m + 1e-6)
		end
		T.ok(dist(pos, v(0)) > 2)
		local i
		for tick = 31, 150 do
			i = Bulwark.step(b, r, tick / 5, pos, {}, {}, false)
			pos = walk(pos, i, 2.4, 0.2)
		end
		T.eq((i :: any).state, "guard")
		near(T, (i :: any).facing.x, 1, "watching the same way as before")
	end)

	T.test("bulwark: turns to a noise without leaving its post", function()
		local b = bulwark()
		local i
		for tick = 0, 10 do
			i = Bulwark.step(b, r, tick / 5, v(0), { { pos = v(0, 9), radius = 15, at = 0 } }, {}, false)
			T.eq(i.moveTo, nil)
		end
		near(T, (i :: any).facing.z, 1)
	end)

	T.test("elites: 200 random scenes never give a broken intent", function()
		local rng = Rng.new(11)
		local function finite(p: any): boolean
			return p == nil or (p.x == p.x and p.z == p.z and math.abs(p.x) < 1e4 and math.abs(p.z) < 1e4)
		end
		for scene = 1, 200 do
			local a, g, b = sister(), stalker(), bulwark()
			local pa, pg, pb = v(0), v(0), v(0)
			for tick = 0, 150 do
				local t = tick / 5
				local players, allies = {}, {}
				for n = 1, rng:int(0, 4) do
					local p = player("p" .. n, rng:int(-15, 15), rng:int(-15, 15), { light = rng:int(0, 1) })
					p.visible = rng:int(1, 5) > 1
					table.insert(players, p)
				end
				for n = 1, rng:int(0, 3) do
					table.insert(allies, { id = "h" .. n, pos = v(rng:int(-20, 20), rng:int(-20, 20)) })
				end
				local ia: any = ChoirSister.step(a, r, t, pa, {}, players, allies)
				local ig: any = Gloamstalker.step(g, r, t, pg, {}, players, rng:int(1, 4) == 1)
				local ib: any = Bulwark.step(b, r, t, pb, {}, players, rng:int(1, 4) == 1)
				for _, i in { ia, ig, ib } do
					assert(finite(i.moveTo), "scene " .. scene)
					assert(i.stop == (i.moveTo == nil))
					assert((i.attack == nil) == (i.attackId == nil))
					assert(i.attackId == nil or attacks[i.attackId])
				end
				assert(finite(ib.chargeTo) and finite(ib.facing))
				pa, pg, pb = walk(pa, ia, 3, 0.2), walk(pg, ig, 4.8, 0.2), walk(pb, ib, 2.4, 0.2)
				assert(dist(pb, v(0)) <= r.bulwark_leash_m + 1e-6)
			end
		end
	end)
end
