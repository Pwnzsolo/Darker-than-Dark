local Combat = require("../../src/shared/Core/Combat")
local LagComp = require("../../src/shared/Core/LagComp")
local Projectile = require("../../src/shared/Core/Projectile")
local G = "../../src/shared/Data/Generated/"
local rows = Projectile.rows(require(G .. "Combat/Projectiles"))
local rules = Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
local templates = require(G .. "Items/ItemTemplates")

local ORIGIN = { x = 0, y = 0, z = 0 }
local EAST = { x = 1, y = 0, z = 0 }
local BOW = 22 -- Short Bow damage

local classes = {}
for _, c in require(G .. "Classes/Classes") do
	classes[c.id] = c
end

local function near(got: number, want: number, msg: string?)
	if math.abs(got - want) > 1e-6 then
		error(string.format("%s: expected %f, got %f", msg or "", want, got), 2)
	end
end

local function arrow(id: string?, dir: any?): any
	return Projectile.launch(rows[id or "arrow"], ORIGIN, dir or EAST)
end

-- Shoot a target and return the result, the target and the shooter.
local function shoot(extra: any?, opts: any?): (any, any, any)
	local o = opts or {}
	local shooter = Combat.newFighter(classes.ranger, { team = o.shooterTeam })
	local target = Combat.newFighter(classes[o.class or "warrior"], { team = o.team, armor = o.armor })
	if o.blockAt then
		assert(Combat.startBlock(target, rules, o.blockAt))
	end
	local hit = { weaponDamage = BOW, zone = "torso", inFront = false, now = 1000 }
	for k, v in extra or {} do
		hit[k] = v
	end
	return Projectile.resolveHit(rules, arrow(o.id), shooter, target, hit), target, shooter
end

return function(T)
	T.test("projectile: drops with gravity, the same at any step rate", function()
		local row = rows.arrow
		for _, rate in { 10, 30, 60 } do
			local p = arrow()
			for _ = 1, rate / 2 do
				Projectile.step(p, 1 / rate)
			end
			near(p.pos.x, row.speed_mps * 0.5, "distance")
			near(p.pos.y, -row.gravity_mps2 * 0.25 / 2, "drop")
		end
	end)

	T.test("projectile: segments join up and stop at the maximum range", function()
		for id, row in rows do
			local p = arrow(id)
			local at, flown = ORIGIN, 0
			for _ = 1, 600 do
				local s = Projectile.step(p, 1 / 60)
				if s == nil then
					break
				end
				T.eq(s.from, at, id .. ": gap in the path")
				at = s.to
				flown += math.sqrt((s.to.x - s.from.x) ^ 2 + (s.to.y - s.from.y) ^ 2)
			end
			T.eq(p.done, true, id)
			near(flown, row.max_range_m, id)
			T.eq(Projectile.step(p, 1), nil, "spent")
		end
	end)

	T.test("projectile: a weapon's shorter reach limits the range, a longer one doesn't extend it", function()
		local short = Projectile.launch(rows.bolt, ORIGIN, EAST, 20)
		T.eq(short.left, 20)
		T.eq(Projectile.launch(rows.bolt, ORIGIN, EAST, 99).left, rows.bolt.max_range_m)
		-- one huge step still ends at the range, not beyond it
		local s: any = Projectile.step(short, 10)
		T.ok(math.sqrt(s.to.x ^ 2 + s.to.y ^ 2) <= 20 + 1e-6)
	end)

	T.test("projectile: speed does not depend on the length of the aim vector", function()
		local p = arrow("arrow", { x = 0, y = 0, z = 250 })
		near(p.vel.z, rows.arrow.speed_mps)
		T.eq((pcall(arrow, "arrow", ORIGIN)), false, "no direction")
	end)

	T.test("projectile: aim lands on targets level, above and below, and refuses the impossible", function()
		for _, target in { { x = 20, y = 0, z = 0 }, { x = 9, y = 4, z = -12 }, { x = -15, y = -5, z = 8 } } do
			local p = arrow("arrow", Projectile.aim(rows.arrow, ORIGIN, target))
			local closest = math.huge
			for _ = 1, 2000 do
				local s = Projectile.step(p, 1 / 2000)
				if s then
					local d =
						math.sqrt((s.to.x - target.x) ^ 2 + (s.to.y - target.y) ^ 2 + (s.to.z - target.z) ^ 2)
					closest = math.min(closest, d)
				end
			end
			T.ok(closest < 0.05, "missed by " .. closest)
		end
		T.eq(Projectile.aim(rows.arrow, ORIGIN, { x = 500, y = 0, z = 0 }), nil)
	end)

	T.test("projectile: head, torso and limb hits use the combat multipliers", function()
		near(shoot({ zone = "head" }).damage, BOW * rules.p.zone_head)
		near(shoot().damage, BOW)
		near(shoot({ zone = "limb" }).damage, BOW * rules.p.zone_limb)
		near(shoot(nil, { id = "volley_arrow" }).damage, BOW / 2, "volley arrow")
		local armoured = shoot(nil, { armor = 50 }).damage
		near(armoured, BOW * (1 - Combat.armorReduction(rules, 50)))
	end)

	T.test("projectile: a frontal block stops an arrow for stamina and never parries it", function()
		-- 100 ms before impact would parry a sword
		for _, blockAt in { 0, 900 } do
			local r, target, shooter = shoot({ inFront = true }, { blockAt = blockAt })
			T.eq(r.kind, "blocked")
			T.eq(target.health, target.maxHealth)
			near(target.maxStamina - target.stamina, BOW * rules.p.block_stamina_per_damage)
			T.eq(shooter.phase, "idle", "the shooter is not staggered")
		end
		local r = shoot({ inFront = false }, { blockAt = 0 })
		T.eq(r.kind, "hit", "a guard does not cover the back")
	end)

	T.test("projectile: a heavy arrow breaks a tired guard; a sword is still parried", function()
		local r, target = shoot({ inFront = true, weaponDamage = 200 }, { blockAt = 0 })
		T.eq(r.kind, "guard_broken")
		T.eq(target.blocking, false)
		local a, d = Combat.newFighter(classes.warrior), Combat.newFighter(classes.warrior)
		assert(Combat.startAttack(a, rules, "sword_light", 720))
		assert(Combat.startBlock(d, rules, 900))
		local melee = { weaponDamage = 18, zone = "torso", direction = "left", inFront = true, now = 1000 }
		T.eq(Combat.resolveHit(rules, a, d, melee).kind, "parried")
	end)

	T.test("projectile: the guard faces the arrow's flight, not the shooter", function()
		local p = arrow() -- flying east
		T.eq(Projectile.inFront(rules, p, { x = -1, y = 0, z = 0 }), true)
		T.eq(Projectile.inFront(rules, p, { x = 1, y = 0, z = 0 }), false, "in the back")
		local half = rules.p.block_cone_deg / 2
		local function facing(deg: number): any
			return { x = -math.cos(math.rad(deg)), y = 0, z = math.sin(math.rad(deg)) }
		end
		T.eq(Projectile.inFront(rules, p, facing(half - 1)), true)
		T.eq(Projectile.inFront(rules, p, facing(half + 1)), false)
	end)

	T.test("projectile: friendly fire is reduced, self hits ignored, and one arrow hits once", function()
		near(shoot(nil, { shooterTeam = "a", team = "a" }).damage, BOW * rules.p.friendly_fire)
		near(shoot(nil, { shooterTeam = "a", team = "b" }).damage, BOW)
		local f, p = Combat.newFighter(classes.ranger), arrow()
		local hit = { weaponDamage = BOW, zone = "torso", inFront = false, now = 0 }
		T.eq(Projectile.resolveHit(rules, p, f, f, hit).kind, "ignored")
		T.eq(p.done, false, "flies on")
		Projectile.resolveHit(rules, p, f, Combat.newFighter(classes.mage), hit)
		T.eq(Projectile.step(p, 0.1), nil)
	end)

	T.test("projectile: an arrow in the air still lands after its shooter dies", function()
		local shooter, target = Combat.newFighter(classes.ranger), Combat.newFighter(classes.mage)
		local p = arrow()
		shooter.dead = true
		local hit = { weaponDamage = BOW, zone = "torso", inFront = false, now = 0 }
		T.eq(Projectile.resolveHit(rules, p, shooter, target, hit).kind, "hit")
		target.dead = true
		T.eq(Projectile.resolveHit(rules, arrow(), shooter, target, hit).kind, "ignored")
	end)

	T.test("projectile: launches from where the shooter was rewindMs ago, within the cap", function()
		-- running east at 6 m/s, recorded 20 times a second for half a second
		local h = LagComp.new(300)
		for t = 0, 500, 50 do
			LagComp.record(h, t, { x = 6 * t / 1000, y = 0, z = 0 })
		end
		local interp, cap = rules.p.interp_delay_ms, rules.p.rewind_cap_ms
		local function from(rttSec: number): number
			local ms = LagComp.rewindMs(rttSec, interp, cap, true)
			return (Projectile.launchPoint(h, 500, ms, Projectile.lerp) :: any).x
		end
		near(from(0), 3 - 6 * interp / 1000)
		near(from(0.1), 3 - 6 * (100 + interp) / 1000, "between two samples or on one")
		near(from(0.033), 3 - 6 * (33 + interp) / 1000, "interpolated")
		near(from(2), 3 - 6 * cap / 1000, "never past the cap")
		T.eq(Projectile.launchPoint(LagComp.new(300), 500, 50, Projectile.lerp), nil, "no history yet")
	end)

	T.test("balance: three War Bow headshots kill any class in full leather", function()
		local damage, leather = 0, {}
		for _, t in templates do
			if t.id == "wpn_war_bow" then
				damage = t.damage
			elseif t.family == "leather" then
				leather[t.slot] = math.max(leather[t.slot] or 0, t.armor_phys)
			end
		end
		local armor = 0
		for _, a in leather do
			armor += a
		end
		for _, id in { "rogue", "ranger" } do
			local dealt =
				shoot({ weaponDamage = damage, zone = "head" }, { class = id, armor = armor }).damage
			T.ok(math.ceil(classes[id].base_health / dealt) <= 3, id .. " takes " .. dealt)
		end
	end)
end
