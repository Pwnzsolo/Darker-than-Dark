local Combat = require("../../src/shared/Core/Combat")
local Dodge = require("../../src/shared/Core/Dodge")
local G = "../../src/shared/Data/Generated/"
local rules = Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
local p = rules.p

local classes = {}
for _, c in require(G .. "Classes/Classes") do
	classes[c.id] = c
end

local HERE = { x = 1, y = 2, z = 3 }
local NORTH = { x = 0, y = 0, z = -1 }

local function roller(classId: string?, plate: boolean?): (any, any)
	local class = classes[classId or "warrior"]
	return Combat.newFighter(class, { plate = plate }), Dodge.new(class.resource)
end

local function roll(s: any, f: any, now: number, move: any?, weight: any?): (any, string?)
	return Dodge.try(s, f, rules, { from = HERE, move = move, facing = NORTH }, weight or "light", now)
end

local function near(T: any, got: number, want: number, msg: string?)
	T.ok(math.abs(got - want) < 1e-6, string.format("%s: expected %s, got %s", msg or "", want, got))
end

return function(T)
	T.test("dodge: rolls where the player is moving, or backwards when standing still", function()
		local f, s = roller()
		local path = roll(s, f, 0, { x = 30, y = 5, z = 40 })
		near(T, path.dir.x, 0.6)
		near(T, path.dir.y, 0, "flat")
		near(T, path.dir.z, 0.8)
		T.eq(path.from.x, 1)
		T.eq(path.distance, p.dodge_distance_m)
		T.eq(path.duration, p.dodge_duration_ms)
		for _, still in
			{ false, { x = 0, y = 0, z = 0 }, { x = 0, y = 1, z = 0 }, { x = 0 / 0, y = 0, z = 0 } }
		do
			f, s = roller()
			path = roll(s, f, 0, still or nil)
			near(T, path.dir.z, 1, "away from where they look")
		end
		f, s = roller()
		local up = { x = 0, y = 1, z = 0 }
		local _, why = Dodge.try(s, f, rules, { from = HERE, facing = up }, "light", 0)
		T.eq(why, "no direction")
		T.eq(f.stamina, f.maxStamina, "a refused roll is free")
	end)

	T.test("dodge: costs stamina and waits for the cooldown", function()
		local f, s = roller()
		T.ok(roll(s, f, 0))
		near(T, f.stamina, 100 - p.dodge_stamina)
		T.eq((select(2, roll(s, f, p.dodge_cooldown_ms - 1))), "cooldown")
		T.eq(Dodge.cooldownLeft(s, p.dodge_cooldown_ms - 1), 1)
		T.ok(roll(s, f, p.dodge_cooldown_ms))
		f.stamina = p.dodge_stamina - 1
		f.lastSpend = 5000
		T.eq((select(2, roll(s, f, 5000))), "no stamina")
	end)

	T.test("dodge: Mages and Rogues keep their Resonance and Focus, but wait longer", function()
		for _, id in { "mage", "rogue" } do
			local f, s = roller(id)
			f.stamina = 0
			T.ok(roll(s, f, 0), id)
			T.eq(f.stamina, 0)
			T.eq((select(2, roll(s, f, p.dodge_cooldown_ms))), "cooldown")
			T.ok(roll(s, f, p.dodge_cooldown_free_ms), id)
		end
		T.ok(p.dodge_cooldown_free_ms > p.dodge_cooldown_ms)
	end)

	T.test("dodge: heavier armour rolls shorter and slower, and plate costs more", function()
		T.eq(Dodge.weight(nil), "light")
		T.eq(Dodge.weight("cloth"), "light")
		T.eq(Dodge.weight("leather"), "light")
		T.eq(Dodge.weight("mail"), "medium")
		T.eq(Dodge.weight("plate"), "heavy")
		local last = nil
		for _, weight in { "light", "medium", "heavy" } do
			local f, s = roller()
			local path = roll(s, f, 0, nil, weight)
			if last then
				T.ok(path.distance < last.distance, weight .. " goes less far")
				T.ok(path.duration > last.duration, weight .. " takes longer")
			end
			last = path
		end
		local f, s = roller("warrior", true)
		roll(s, f, 0, nil, "heavy")
		near(T, f.stamina, 100 - p.dodge_stamina * p.plate_stamina_mult)
	end)

	T.test("dodge: refused while attacking, casting, staggered or dead", function()
		local f, s = roller()
		Combat.startAttack(f, rules, "sword_light", 0)
		for _, t in { 10, 300, 500 } do
			T.eq((select(2, roll(s, f, t))), "attacking")
		end
		Combat.stagger(f, rules, 400, 5000)
		T.eq((select(2, roll(s, f, 5399))), "staggered")
		f.casting = true
		T.eq((select(2, roll(s, f, 5400))), "casting")
		f.casting = false
		T.ok(roll(s, f, 5400))
		f.dead = true
		T.eq((select(2, roll(s, f, 9000))), "dead")
	end)

	T.test("dodge: rolling drops the guard", function()
		local f, s = roller()
		Combat.startBlock(f, rules, 0)
		T.ok(roll(s, f, 100))
		T.eq(f.blocking, false)
	end)

	T.test("dodge: invulnerable only in the middle of the roll", function()
		local f, s = roller()
		T.eq(Dodge.invulnerable(s, rules, 0), false, "before any roll")
		roll(s, f, 1000)
		local from = 1000 + p.dodge_invuln_from_ms
		T.eq(Dodge.invulnerable(s, rules, from - 1), false)
		T.eq(Dodge.invulnerable(s, rules, from), true)
		T.eq(Dodge.invulnerable(s, rules, from + p.dodge_invuln_ms - 1), true)
		T.eq(Dodge.invulnerable(s, rules, from + p.dodge_invuln_ms), false)
		T.eq(Dodge.rolling(s, 999), false)
		T.eq(Dodge.rolling(s, from + p.dodge_invuln_ms), true, "a slow end that can be punished")
		T.eq(Dodge.rolling(s, 1000 + p.dodge_duration_ms), false)
	end)

	T.test("dodge: a stopped roll is over but still cools down", function()
		local f, s = roller()
		roll(s, f, 0)
		Dodge.stop(s, 100)
		T.eq(Dodge.rolling(s, 100), false)
		T.eq(Dodge.invulnerable(s, rules, 100), false)
		T.eq((select(2, roll(s, f, 101))), "cooldown")
	end)

	T.test("dodge: the path starts and ends where it says, never going back", function()
		local f, s = roller()
		local path = roll(s, f, 0, { x = 1, y = 0, z = 0 })
		T.eq(Dodge.at(path, -50).x, 1)
		near(T, Dodge.at(path, path.duration).x, 1 + path.distance)
		near(T, Dodge.at(path, 99999).x, 1 + path.distance)
		local last = 0
		for t = 0, path.duration, 25 do
			local at = Dodge.at(path, t)
			T.ok(at.x > last)
			T.eq(at.y, 2)
			last = at.x
		end
	end)
end
