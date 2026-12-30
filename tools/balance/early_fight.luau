-- What a new level 1 player meets on the first mansion floor: which monsters stand near an entrance, and how a fight
-- with them goes with the starter kit, with and without Core/Pressure. Run:  lune run tools/balance/early_fight
-- The rules (Combat, Hollowed, Pressure) are the game's own; the player is a simple one: they stand and hit whoever is
-- nearest (casters and archers shoot and walk backwards), use no abilities and no bandages. "learner" also raises their
-- guard for some of the blows they see coming, 0.35 s after the wind-up begins. Read it as before against after, not as
-- a promise of who wins.
local Combat = require("../../src/shared/Core/Combat")
local Hollowed = require("../../src/shared/Core/Hollowed")
local Layout = require("../../src/shared/Core/Layout")
local Pressure = require("../../src/shared/Core/Pressure")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/"
local ai = Hollowed.rules(require(G .. "Enemies/AiRules"))
local rules = Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
local rows = Pressure.rows(require(G .. "Enemies/FloorPressure"))
local function byId(list: any): any
	local out = {}
	for _, r in list do
		out[r.id] = r
	end
	return out
end
local enemies, classes = byId(require(G .. "Enemies/Enemies")), byId(require(G .. "Classes/Classes"))

local ATTACK = { en_werewolf = "werewolf_claws", en_vampire = "vampire_claws" }
-- weapon family, damage, reach in metres, armour, does it shoot (Config.Kits)
local KIT: { [string]: { any } } = {
	warrior = { "sword", 18, 1, 14, false },
	mage = { "staff", 10, 15, 6, true },
	rogue = { "dagger", 14, 0.6, 19, false },
	ranger = { "bow", 22, 20, 19, true },
	cleric = { "mace", 26, 0.9, 28, false },
	necromancer = { "staff", 10, 15, 6, true },
	paladin = { "sword", 18, 1, 48, false },
	shadow_knight = { "sword_2h", 36, 1.3, 18, false },
}
local ORDER = { "warrior", "mage", "rogue", "ranger", "cleric", "necromancer", "paladin", "shadow_knight" }

-- One fight: `people` of a class against a pack. Returns how many fell, health lost (share of all), seconds.
local function fight(
	class: string,
	people: number,
	pack: { string },
	row: any,
	learner: boolean,
	seed: number
)
	local rng = Rng.new(seed)
	local kit = KIT[class]
	local players, foes = {}, {}
	for i = 1, people do
		local f = Combat.newFighter(classes[class], { armor = kit[4], team = "us" })
		table.insert(
			players,
			{ f = f, pos = { x = (i - 1) * 2, y = 0, z = 0 }, plan = nil :: any, judged = {} }
		)
	end
	for i, id in pack do
		local e = enemies[id]
		local a = rng:next() * 1.2 - 0.6
		local d = 8 + rng:next() * 3
		local f = Combat.newFighter(
			{ base_health = e.health, resource_max = 100, resource_regen = 25 },
			{ armor = e.armor_phys, team = "monsters" }
		)
		local at = { x = math.sin(a) * d, y = 0, z = math.cos(a) * d }
		table.insert(foes, {
			f = f,
			row = e,
			pos = at,
			brain = Hollowed.new(at, seed + i),
			last = -9,
			order = i,
			goal = nil :: any,
			mult = 1,
		})
	end
	local state = Pressure.new()
	local dt, t = 0.05, 0
	local tick = 0
	while t < 90 do
		t += dt
		tick += 1
		local now = t * 1000
		local standing, left = {}, 0
		for _, p in players do
			if not p.f.dead then
				table.insert(standing, { id = p, pos = p.pos })
			end
		end
		if tick % 4 == 0 then
			local list = {}
			for _, m in foes do
				if not m.f.dead and m.brain.state == "chase" and not (m.brain.target :: any).f.dead then
					table.insert(list, {
						id = m,
						order = m.order,
						target = m.brain.target,
						d = Hollowed.dist(m.pos, (m.brain.target :: any).pos),
						elite = m.row.tier == "elite",
						busy = m.f.phase ~= "idle",
					})
				end
			end
			if row then
				Pressure.assign(state, function()
					return row
				end, list)
			end
			for _, m in foes do
				if m.f.dead then
					continue
				end
				-- the fight has begun: they know where everybody is
				local near, nearD = nil, math.huge
				for _, p in standing do
					local d = Hollowed.dist(p.pos, m.pos)
					if d < nearD then
						near, nearD = p, d
					end
				end
				if near then
					m.brain.state, m.brain.target, m.brain.goal, m.brain.lastSense =
						"chase", near.id, near.pos, t
				end
				local intent = Hollowed.step(m.brain, ai, t, m.pos, {}, standing)
				m.goal = intent.moveTo
				if row and near and not Pressure.may(state, m, near.id) and nearD <= Pressure.HOLD_M then
					intent.attack = nil
					m.goal = Pressure.hold(m.pos, near.pos)
				end
				if
					intent.attack
					and m.f.phase == "idle"
					and t - m.last >= m.row.attack_interval_s
					and (row == nil or Pressure.blow(state, row, t, m, intent.attack))
				then
					Combat.startAttack(
						m.f,
						rules,
						(ATTACK :: any)[m.row.id] or "hollowed_swipe",
						now,
						if row then row.windup_mult else 1
					)
					m.last, m.at = t, intent.attack
				end
			end
		end
		for _, m in foes do
			if m.f.dead then
				continue
			end
			left += 1
			Combat.update(m.f, rules, now)
			local striking = m.f.phase == "windup" or m.f.phase == "active"
			if m.goal and m.f.phase ~= "stagger" then
				local v = m.row.move_speed / 100 * (if row and striking then row.strike_speed else 1)
				local x, z = m.goal.x - m.pos.x, m.goal.z - m.pos.z
				local d = math.sqrt(x * x + z * z)
				if d > 1e-3 then
					local s = math.min(d, v * dt)
					m.pos = { x = m.pos.x + x / d * s, y = 0, z = m.pos.z + z / d * s }
				end
			end
			if m.f.phase == "active" and m.at and Hollowed.dist(m.pos, m.at.pos) <= 2.7 * (if row then row.reach_mult else 1) then
				Combat.resolveHit(rules, m.f, m.at.f, {
					weaponDamage = m.row.damage,
					zone = "torso",
					direction = "overhead",
					inFront = true,
					now = now,
				})
			end
		end
		if left == 0 then
			break
		end
		for _, p in players do
			local f = p.f
			if f.dead then
				continue
			end
			Combat.update(f, rules, now)
			local near, nearD = nil, math.huge
			local threat = nil
			for _, m in foes do
				if not m.f.dead then
					local d = Hollowed.dist(m.pos, p.pos)
					if d < nearD then
						near, nearD = m, d
					end
					if m.at == p and d < 3 and (m.f.phase == "windup" or m.f.phase == "active") then
						local since = if m.f.phase == "windup"
							then now - (m.f.phaseEnd - m.f.windupMs)
							else m.f.windupMs
						if p.judged[m] ~= m.last then
							p.judged[m] = m.last
							m.seen = rng:next() < 0.6
						end
						if m.seen and since >= 350 then
							threat = m
						end
					end
				end
			end
			if learner and threat then
				if f.phase == "idle" and not f.blocking then
					Combat.startBlock(f, rules, now)
				elseif f.phase == "windup" and f.stamina > 30 then
					Combat.feint(f, rules, now)
				end
			elseif f.blocking then
				Combat.stopBlock(f, rules, now)
			end
			if kit[5] and nearD < 6 and f.phase ~= "stagger" then
				p.pos = { x = p.pos.x, y = 0, z = p.pos.z - 1.6 * dt } -- backwards, slower than a run, until a wall
				if p.pos.z < -8 then
					p.pos.z = -8
				end
			end
			local reach = (if kit[5] then kit[3] else kit[3] + 3 / 3.5 + 0.3)
			if near and nearD <= reach and not f.blocking then
				if f.phase == "idle" or f.phase == "recovery" then
					-- a bow has to be drawn first
					p.drawn = if f.phase == "idle" then (p.drawn or 0) + dt else 0
					if kit[1] ~= "bow" or p.drawn * 1000 >= rules.p.bow_draw_ms then
						p.drawn = 0
						Combat.startAttack(f, rules, kit[1] .. "_light", now)
					end
				elseif f.phase == "active" then
					local r = Combat.resolveHit(rules, f, near.f, {
						weaponDamage = kit[2],
						zone = "torso",
						direction = "left",
						inFront = false,
						now = now,
					})
					if r.kind == "hit" and not f.hitThisSwing.shot then
						f.hitThisSwing.shot = true
						if kit[5] then
							for _, m in foes do
								f.hitThisSwing[m.f] = true -- one missile, one target
							end
						end
					end
				end
			end
		end
		if #standing == 0 then
			break
		end
	end
	local fell, lost = 0, 0
	for _, p in players do
		fell += if p.f.dead then 1 else 0
		lost += 1 - math.max(0, p.f.health) / p.f.maxHealth
	end
	return fell, lost / people, t
end

local function rooms(row: any)
	local W = G .. "World/"
	local packs = {}
	for _, r in require(W .. "LayoutPacks") :: any do
		if
			string.find(
				"en_hollowed en_bonewright en_lampwraith en_thrall en_werewolf en_vampire",
				r.enemy,
				1,
				true
			)
		then
			table.insert(packs, r)
		end
	end
	local out = {}
	for hops = 1, 3 do
		out[hops] = { rooms = 0, monsters = 0, elites = 0, most = 0, full = 0 }
	end
	for seed = 1, 120 do
		local l = Layout.generate(
			seed,
			{
				width = 8,
				height = 8,
				parties = 4,
				rules = Layout.rules(require(W .. "LayoutRules"), require(W .. "LayoutKinds"), packs),
				stairs = true,
				boss = true,
			} :: any
		)
		local near: { number } = {}
		for _, s in l.spawns do
			for i, h in Layout.hops(l, s) do
				near[i] = math.min(near[i] or 99, h)
			end
		end
		for i, r in l.rooms do
			local o = out[near[i]]
			if o and r.kind ~= "boss" then
				local n = 0
				for _, k in r.packs do
					local count, big = Pressure.pack(row, near[i], k.count, n)
					local elite = enemies[k.enemy].tier == "elite"
					if elite and not big then
						elite, count = false, row.entrance_pack
					end
					n += count
					o.elites += if elite then count else 0
				end
				o.rooms += 1
				o.monsters += n
				o.most = math.max(o.most, n)
				o.full += if n >= 5 then 1 else 0
			end
		end
	end
	return out
end

print("Rooms by how many doors they are from the nearest entrance (120 maps)")
for name, row in { before = false, after = rows[1] } :: any do
	for hops, o in rooms(row or nil) do
		print(
			string.format(
				"%-7s %d door(s): %.1f monsters a room, at most %d, five or more in %d%%, elites in %d per 100 rooms",
				name,
				hops,
				o.monsters / o.rooms,
				o.most,
				math.round(o.full / o.rooms * 100),
				math.round(o.elites / o.rooms * 100)
			)
		)
	end
end

local PACKS: { { any } } = {
	{ "3 thralls", { "en_thrall", "en_thrall", "en_thrall" } },
	{ "4 skeletons", { "en_hollowed", "en_hollowed", "en_hollowed", "en_hollowed" } },
	{ "werewolf", { "en_werewolf" } },
}
local N = 60
for _, people in { 1, 3 } do
	for _, learner in { false, true } do
		print(
			`\n{people} player(s), {if learner then "learner" else "no guard at all"}: deaths % / health lost %, before > after`
		)
		for _, class in ORDER do
			local line = string.format("%-14s", class)
			for _, pack in PACKS do
				local ids = table.clone(pack[2])
				if people > 1 then
					table.move(pack[2], 1, #pack[2], #ids + 1, ids) -- a party meets two packs at once
				end
				local cell = {}
				for _, row in { false, rows[1] } :: { any } do
					local fell, lost = 0, 0
					local met = {} -- the same packs, as large as they come on this floor
					for i, id in ids do
						if not row or (i - 1) % #pack[2] < row.pack_max then
							table.insert(met, id)
						end
					end
					for seed = 1, N do
						local a, b = fight(class, people, met, row or nil, learner, seed)
						fell += a
						lost += b
					end
					table.insert(cell, string.format("%3d/%3d", fell / N / people * 100, lost / N * 100))
				end
				line ..= string.format("  %s %s", pack[1], table.concat(cell, " > "))
			end
			print(line)
		end
	end
end
