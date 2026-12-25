local Creature = require("../../src/shared/Core/Creature")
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

local function v(x: number, z: number?): any
	return { x = x, y = 0, z = z or 0 }
end

local function player(x: number, z: number?, facing: any?): any
	return { id = "p", pos = v(x, z), facing = facing }
end

local noise = function(x: number, now: number): any
	return { pos = v(x), radius = 20, at = now, source = "p" }
end

return function(T)
	T.test("creatures: a Warrior standing still lasts 12 s against any single basic one", function()
		local warrior = nil
		for _, c in require(G .. "Classes/Classes") :: any do
			if c.id == "warrior" then
				warrior = c
			end
		end
		for id, a in
			{
				en_goblin = "goblin_stab",
				en_goblin_archer = "goblin_shot",
				en_ooze_cube = "ooze_bump",
				en_ooze_small = "ooze_bump",
				en_gnoll = "gnoll_slash",
				en_imp = "imp_throw",
				en_geode = "geode_bite",
			}
		do
			local at = attacks[a]
			local every =
				math.max(rows[id].attack_interval_s, (at.windup_ms + at.active_ms + at.recovery_ms) / 1000)
			T.ok(rows[id].damage * math.ceil(12 / every) <= warrior.base_health, id)
			T.ok(at.windup_ms >= 350, id .. " can be read")
		end
		for _, id in { "troll_club", "golem_pound", "demon_charge", "geode_burst" } do
			T.ok(attacks[id].windup_ms >= 700, id)
		end
	end)

	T.test("goblin: runs once when badly hurt, then comes back", function()
		local b = Creature.new("goblin", v(0), 1)
		T.eq(Creature.step(b, r, 0, v(0), {}, { player(1) }, 1, false).attack, "p")
		local i = Creature.step(b, r, 1, v(0), {}, { player(1) }, 0.2, false)
		T.eq(i.state, "flee")
		T.eq(i.attack, nil)
		T.ok((i.moveTo :: any).x < 0, "away from the player")
		i = Creature.step(b, r, 1 + r.goblin_flee_s, v(0), {}, { player(1) }, 0.1, false)
		T.eq(i.attack, "p")
	end)

	T.test("gnoll: the second of a pair gets behind before it strikes; the first goes straight in", function()
		local looks = v(1) -- the player looks along +x, at both gnolls
		local first = Creature.new("gnoll", v(3), 1, false)
		T.eq(Creature.step(first, r, 0, v(1.5), {}, { player(0, 0, looks) }, 1, false).attack, "p")

		local b, pos, t, struck = Creature.new("gnoll", v(3), 1, true), v(3, 0.2), 0, nil :: any
		while t < 10 and not struck do
			local i = Creature.step(b, r, t, pos, {}, { player(0, 0, looks) }, 1, false)
			if i.attack then
				struck = pos
			elseif i.moveTo then
				local d = Hollowed.dist(pos, i.moveTo)
				local k = if d > 0 then math.min(1, 0.68 / d) else 0
				pos = v(pos.x + (i.moveTo.x - pos.x) * k, pos.z + (i.moveTo.z - pos.z) * k)
			end
			t += 0.2
		end
		T.ok(struck and struck.x < 0, "struck from behind")
		T.ok(t <= r.gnoll_flank_s, "in time: " .. t)
	end)

	T.test("gnoll: gives up circling a player who keeps turning", function()
		local b = Creature.new("gnoll", v(3), 1, true)
		local i: any = nil
		for t = 0, r.gnoll_flank_s + 0.2, 0.2 do
			i = Creature.step(b, r, t, v(1.5), {}, { player(0, 0, v(1)) }, 1, false)
		end
		T.eq(i.attack, "p")
	end)

	T.test("troll: heals only when left alone", function()
		local b = Creature.new("troll", v(0), 1)
		T.eq(Creature.step(b, r, 0, v(0), {}, {}, 1, false).heal, 0, "full health")
		T.eq(Creature.step(b, r, 1, v(0), {}, {}, 0.5, false).heal, 0, "just hurt")
		T.eq(Creature.step(b, r, 1 + r.troll_heal_after_s, v(0), {}, {}, 0.5, false).heal, r.troll_heal_per_s)
		T.eq(Creature.step(b, r, 6, v(0), {}, {}, 0.4, false).heal, 0, "hurt again")
	end)

	T.test("demon: charges past where the player stood, not up close, with a pause between", function()
		local b = Creature.new("demon", v(0), 1)
		-- it hears them first: charging needs a chase
		Creature.step(b, r, 0, v(0), {}, { player(2) }, 1, false)
		b.nextSpecial = 0
		local i = Creature.step(b, r, 0.2, v(0), { noise(6, 0.2) }, { player(6) }, 1, false)
		T.eq(i.attackId, "demon_charge")
		T.ok((i.chargeTo :: any).x > 6)
		i = Creature.step(b, r, 0.4, v(0), { noise(6, 0.4) }, { player(6) }, 1, false)
		T.eq(i.attackId, nil)
		b = Creature.new("demon", v(0), 1)
		T.eq(Creature.step(b, r, 0, v(0), {}, { player(1.5) }, 1, false).attackId, nil)
	end)

	T.test("golem: a hit from behind does over three times the damage of one from the front", function()
		local front = Creature.stoneMult(r, v(1), v(0), v(2))
		local back = Creature.stoneMult(r, v(1), v(0), v(-2))
		T.ok(front < 1 and back >= front * 3)
		T.eq(Creature.stoneMult(r, v(1), v(0), v(0, 2)), back, "the side counts as open")
	end)

	T.test("geode: bursts after a hard hit, not after small ones, and not twice in a row", function()
		local b = Creature.new("geode", v(0), 1)
		local function at(t: number, health: number, busy: boolean?): any
			return Creature.step(b, r, t, v(0), {}, { player(1.5) }, health, busy == true).attackId
		end
		T.eq(at(0, 1), nil)
		T.eq(at(0.2, 0.9), nil)
		T.eq(at(0.4, 0.6, true), nil, "waits for its own swing to end")
		T.eq(at(0.6, 0.6), "geode_burst")
		T.eq(at(0.8, 0.3), nil, "too soon")
	end)

	T.test("creatures: 300 random scenes never give a broken intent", function()
		local rng = Rng.new(11)
		local kinds = { "plain", "goblin", "gnoll", "troll", "demon", "golem", "geode" }
		for n = 1, 300 do
			local b = Creature.new(kinds[n % #kinds + 1] :: any, v(0), n, n % 2 == 0)
			local health = 1
			for t = 0, 20 do
				local p = player(rng:int(-12, 12), rng:int(-12, 12), v(rng:int(-1, 1), rng:int(-1, 1)))
				health = math.max(0.05, health - rng:next() * 0.2)
				local i = Creature.step(
					b,
					r,
					t * 0.5,
					v(rng:int(-5, 5)),
					if rng:next() < 0.5 then { noise(p.pos.x, t * 0.5) } else {},
					if rng:next() < 0.8 then { p } else {},
					health,
					rng:next() < 0.3
				)
				assert(i.attackId == nil or i.attack ~= nil)
				assert(i.moveTo == nil or (i.moveTo.x == i.moveTo.x and i.moveTo.z == i.moveTo.z))
				assert(i.heal >= 0)
			end
		end
	end)
end
