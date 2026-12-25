--!strict
-- Class abilities in play (T-043). Core/Abilities decides what may be used and when; this carries out what
-- comes back in the world: dashes, blows, throws, taunts, help for allies (what a blow does to a body is in
-- Core/Impact). Presses arrive by remote, wait here,
-- and are handled inside the simulation step like the rest of the rules. Moving characters and firing
-- remotes happens after it (AbilityService.post).
--
-- Only the Warrior's abilities are carried out so far. The other classes need K-25 (Core/AbilityRunner) for
-- lights, projectiles, zones and decoys.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Core.Abilities)
local Dodge = require(Shared.Core.Dodge)
local Effects = require(Shared.Core.Effects)
local Impact = require(Shared.Core.Impact)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)

local AbilityService = {}
local rules = Db.abilities
local S = Config.StudsPerMetre

local DASH_MS = 450 -- how long the full length of a dash takes
local THROW_MS, THROW_MS_PER_M = 180, 35 -- how long a throw takes, plus this for every metre
local BOWL_REACH = 3.4 -- studs around a thrown body in which it knocks into others
local BOWL_SHOVE_M = 1
local DASH_REACH = 5 -- studs in front of the caster that a charge connects at

-- Set by MonsterService: turn a monster on a player for some seconds. False if it can't see them.
AbilityService.onTaunt = nil :: ((Model, Model, number) -> ())?
-- Set by RaidPlayers: tell a player something.
AbilityService.notify = nil :: ((Player, string) -> ())?

type Unit = {
	c: Combatants.Combatant,
	caster: Abilities.Caster,
	slots: { string }, -- ability ids on Q E R Z X
	pressed: number?,
	shoved: { [Combatants.Combatant]: number }, -- Hold the Line: when each enemy was last thrown back
}

type Move = {
	c: Combatants.Combatant,
	dir: Vector3,
	speed: number, -- studs a second
	left: number, -- studs still to go
	by: Unit?, -- a dash: whose, and what happens to the first enemy it meets
	effects: { Abilities.Effect },
	-- a throw: who threw them, how far, when it began and how long it lasts (ms); it can end against a wall
	thrower: Unit?,
	total: number,
	startAt: number,
	ms: number,
	hard: boolean, -- a wall hurts, and others in the way are knocked aside
	bowled: { [Combatants.Combatant]: boolean },
}

local units: { [Combatants.Combatant]: Unit } = {}
local moves: { Move } = {}
local fx: { { any } } = {}
local said: { { player: Player, text: string } } = {}

local WHY: { [string]: string } = {
	["not charged"] = "Your ultimate isn't charged yet.",
	["no stamina"] = "Not enough stamina.",
}

local function rootOf(c: Combatants.Combatant): BasePart?
	return c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else nil
end

local function enemies(a: Combatants.Combatant, b: Combatants.Combatant): boolean
	return a ~= b and (a.fighter.team == nil or a.fighter.team ~= b.fighter.team)
end

-- Give a fresh combatant its class's level 1 abilities (saved loadouts come with profiles).
function AbilityService.attach(c: Combatants.Combatant, classId: string)
	local start = Db.starters[classId]
	local caster, problem =
		Abilities.new(rules, Db.classes[classId], c.fighter, start.abilities, start.perks, start.ultimate)
	if not caster then
		warn("[Lewter] no abilities for", classId, problem)
		return
	end
	local slots = table.clone(start.abilities)
	slots[5] = start.ultimate :: string
	c.caster = caster
	c.statuses = caster.statuses
	units[c] = { c = c, caster = caster, slots = slots, pressed = nil, shoved = {} }
	for i, id in slots do
		c.model:SetAttribute("Ability" .. i, id)
	end
end

-- Whatever was moving them stops: the newest push wins.
local function halt(c: Combatants.Combatant)
	for i = #moves, 1, -1 do
		if moves[i].c == c then
			table.remove(moves, i)
		end
	end
end

local function dash(u: Unit, dir: Vector3, metres: number, onHit: { Abilities.Effect }, now: number)
	local studs = metres * S
	halt(u.c)
	table.insert(moves, {
		c = u.c,
		dir = dir,
		speed = studs / (DASH_MS / 1000),
		left = studs,
		by = u,
		effects = onHit,
		thrower = nil,
		total = studs,
		startAt = now,
		ms = DASH_MS,
		hard = false,
		bowled = {},
	})
end

local function throw(
	from: Unit,
	c: Combatants.Combatant,
	dir: Vector3,
	metres: number,
	hard: boolean,
	now: number
)
	if metres <= 0 then
		return
	end
	halt(c)
	table.insert(moves, {
		c = c,
		dir = dir,
		speed = 0,
		left = metres * S,
		by = nil,
		effects = {},
		thrower = from,
		total = metres * S,
		startAt = now,
		ms = THROW_MS + THROW_MS_PER_M * metres,
		hard = hard,
		bowled = {},
	})
end

local function hold(
	target: Combatants.Combatant,
	what: "stagger" | "knockdown",
	seconds: number,
	now: number,
	same: boolean?
): string?
	return Impact.hold(
		target.fighter,
		rules.combat,
		rules.p,
		what,
		seconds,
		target.weight or 1,
		target.player ~= nil,
		now,
		same
	)
end

-- Everything one ability does to one enemy at once: the blow first, then the throw and the stagger, which a
-- guard mostly stops.
local function affect(from: Unit, target: Combatants.Combatant, list: { Abilities.Effect }, now: number)
	local root, tRoot = rootOf(from.c), rootOf(target)
	if target.fighter.dead or not (root and tRoot) then
		return
	end
	local damage, blow, breaks = 0, false, false
	for _, e in list do
		if e.stat == "weapon_pct" then
			damage += from.c.weaponDamage * e.value / 100
			blow = true
		elseif e.kind == "damage" then
			damage += e.value
		elseif e.stat == "guard_break" then
			breaks = true
		end
	end
	local guarded = false
	if damage > 0 then
		-- a perfect block turns a weapon's blow, not a shaking floor
		local kind = Combatants.strike(from.c, target, damage, { breaksGuard = breaks, parry = blow }, now)
		if kind == "dodged" or kind == "parried" or kind == "ignored" or kind == "killed" then
			return
		end
		guarded = kind == "blocked"
	elseif target.dodge and Dodge.invulnerable(target.dodge, rules.combat, now) then
		Combatants.tell("dodged", target, from.c)
		return
	end
	local weight = target.weight or 1
	for _, e in list do
		if e.stat == "knockback" then
			local away = flat(tRoot.Position - root.Position) or flat(root.CFrame.LookVector) or Vector3.zAxis
			throw(from, target, away, Impact.throw(e.value, weight, guarded, rules.p), not guarded, now)
		elseif (e.stat == "stagger" or e.stat == "knockdown") and not guarded then
			local happened = hold(target, e.stat :: any, e.duration, now)
			if happened then
				if target.dodge then
					Dodge.stop(target.dodge, now)
				end
				Combatants.tell(if happened == "knockdown" then "downed" else "staggered", target, from.c)
			end
		elseif (e.kind == "debuff" or e.stat == "root") and target.statuses then
			Effects.give(target.statuses, e.ability, e.stat, e.value, e.duration, now)
		end
	end
end

local function inRange(from: Unit, metres: number): { Combatants.Combatant }
	local out = {}
	local root = rootOf(from.c)
	if root then
		for _, other in Combatants.all() do
			local oRoot = rootOf(other)
			if
				other ~= from.c
				and not other.fighter.dead
				and oRoot
				and (oRoot.Position - root.Position).Magnitude <= metres * S
			then
				table.insert(out, other)
			end
		end
	end
	return out
end

-- Is this enemy inside the ability's arc? Bodies are about a metre wide, so someone standing right against
-- the caster is always hit.
local function ahead(u: Unit, target: Combatants.Combatant, degrees: number): boolean
	local root, tRoot = rootOf(u.c), rootOf(target)
	if not (root and tRoot) then
		return false
	end
	local look, to = root.CFrame.LookVector, tRoot.Position - root.Position
	return Impact.inArc(look.X, look.Z, to.X, to.Z, degrees)
end

local function release(u: Unit, ev: Abilities.Event, now: number)
	local root = rootOf(u.c)
	if not root then
		return
	end
	local onHit: { Abilities.Effect } = {}
	local onEnemies: { Abilities.Effect } = {}
	local reach = 0
	for _, e in ev.effects do
		if e.when == "hit" then
			table.insert(onHit, e)
		elseif e.target == "monsters" and e.stat == "taunt" then
			local taunt = AbilityService.onTaunt
			for _, other in inRange(u, e.radius) do
				if other.player == nil and taunt then
					taunt(other.model, u.c.model, e.duration)
				end
			end
		elseif e.target == "allies" then
			for _, other in inRange(u, e.radius) do
				if other.caster and not enemies(u.c, other) then
					Abilities.receive(other.caster, rules, e, now)
				end
			end
		elseif e.target == "enemies" then
			table.insert(onEnemies, e)
			reach = math.max(reach, e.radius)
		end
	end
	if reach > 0 then
		local arc = rules.p[ev.ability .. "_arc_deg"] or 360
		for _, other in inRange(u, reach) do
			if enemies(u.c, other) and ahead(u, other, arc) and Combatants.clear(u.c, other) then
				affect(u, other, onEnemies, now)
			end
		end
	end
	if rules.abilities[ev.ability].kind == "dash" then
		dash(u, flat(root.CFrame.LookVector) or Vector3.zAxis, ev.range, onHit, now)
	end
end

-- Carry out what Core/Abilities says happened to this combatant.
function AbilityService.handle(c: Combatants.Combatant, events: { Abilities.Event }, now: number)
	local u = units[c]
	if not u then
		return
	end
	for _, ev in events do
		if ev.kind == "release" then
			release(u, ev, now)
		end
		if ev.kind == "release" or ev.kind == "stance_start" then
			local root = rootOf(c)
			if root and ev.noise > 0 then
				Noise.emit(root.Position, ev.noise * Db.ai.swing_noise_m, c.model) -- 1 is as loud as a swing
			end
		end
		if ev.kind ~= "trap_removed" then
			table.insert(fx, { c.model, ev.ability, ev.kind })
		end
	end
end

local function press(u: Unit, slot: number, now: number)
	local id = u.slots[slot]
	local cast = u.caster.cast
	if id == nil then
		return
	elseif cast then
		if cast.id == id then
			Abilities.cancel(u.caster) -- pressed again before it went off: it costs nothing
		end
		return
	elseif u.c.dodge and now < u.c.dodge.endsAt or AbilityService.dashing(u.c) then
		return
	end
	local ok, why = Abilities.start(u.caster, rules, id, now)
	if ok and not u.caster.stances[id] then
		AbilityService.handle(u.c, Abilities.unbrace(u.caster, rules, now, "another ability"), now)
		if rules.abilities[id].kind == "strike" then
			table.insert(fx, { u.c.model, id, "cast" }) -- everyone sees and hears the wind-up
		end
	end
	local text = if ok then nil else WHY[why or ""]
	if text and u.c.player then
		table.insert(said, { player = u.c.player, text = text })
	end
end

-- Mid-charge: no attacking, blocking or rolling.
function AbilityService.dashing(c: Combatants.Combatant): boolean
	for _, m in moves do
		if m.c == c and m.by then
			return true
		end
	end
	return false
end

-- Hold the Line: throw one enemy back from the front, unless that just happened.
local function shove(u: Unit, other: Combatants.Combatant, now: number)
	local last = u.shoved[other]
	if last and now - last < rules.p.contact_every_ms then
		return
	end
	local list: { Abilities.Effect } = {}
	for _, id in Abilities.activeStances(u.caster) do
		for _, e in rules.effects[id] do
			if e.when == "contact" then
				table.insert(list, {
					ability = id,
					when = e.when,
					target = e.target,
					kind = e.kind,
					stat = e.stat,
					value = e.value,
					duration = e.duration_s,
					radius = e.radius_m,
				})
			end
		end
	end
	if #list > 0 then
		u.shoved[other] = now
		Combatants.tell("shoved", other, u.c)
		affect(u, other, list, now)
	end
end

-- Whoever pushes against a planted Warrior's front is thrown back.
local function holdLine(u: Unit, now: number)
	local root = rootOf(u.c)
	if not u.c.fighter.braced then
		if next(u.shoved) then
			table.clear(u.shoved)
		end
		return
	end
	if u.c.dodge and Dodge.rolling(u.c.dodge, now) then
		AbilityService.handle(u.c, Abilities.unbrace(u.caster, rules, now, "rolled"), now)
		return
	end
	local reach = 0
	for _, id in Abilities.activeStances(u.caster) do
		for _, e in rules.effects[id] do
			reach = if e.when == "contact" then math.max(reach, e.radius_m) else reach
		end
	end
	for _, other in inRange(u, reach) do
		local oRoot = rootOf(other)
		if root and oRoot and enemies(u.c, other) and Combatants.inFront(root, oRoot) then
			shove(u, other, now)
		end
	end
end

-- Every simulation step, before Combatants.step. `now` in ms.
function AbilityService.step(now: number)
	for c, u in units do
		if not c.model.Parent then
			units[c] = nil
			continue
		end
		local slot = u.pressed
		u.pressed = nil
		if slot and not c.fighter.dead then
			press(u, slot, now)
		end
		AbilityService.handle(c, Abilities.update(u.caster, rules, now), now)
		holdLine(u, now)
	end
end

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

-- Heights from the root to look for obstacles at: the chest, and just off the floor for chests and barrels.
local function rayHeights(c: Combatants.Combatant, root: BasePart): { number }
	local hum = c.model:FindFirstChildOfClass("Humanoid")
	return { 0, 0.4 - ((if hum then hum.HipHeight else 2) + root.Size.Y / 2) }
end

-- The first enemy a charge runs into.
local function met(u: Unit, dir: Vector3): Combatants.Combatant?
	local root = rootOf(u.c)
	local best, bestD = nil, math.huge
	if root then
		for _, other in inRange(u, (DASH_REACH + 1) / S) do
			local to = (rootOf(other) :: BasePart).Position - root.Position
			local d = to.Magnitude
			if enemies(u.c, other) and d < bestD and (flat(to) or dir):Dot(dir) > 0.5 then
				best, bestD = other, d
			end
		end
	end
	return best
end

-- The end of a throw against something solid.
local function slam(m: Move, now: number)
	local by = m.thrower
	if not by or not m.hard or m.left < 1 or (m.c.weight or 1) <= 0 then
		return -- it had almost stopped anyway
	end
	Combatants.tell("slammed", m.c, by.c)
	Combatants.hurt(by.c, m.c, rules.p.slam_damage, now)
	hold(m.c, "stagger", rules.p.slam_stagger_s, now, true)
end

-- A thrown body knocks others of its side out of the way.
local function bowl(m: Move, at: Vector3, now: number)
	local by = m.thrower
	if not by or not m.hard then
		return
	end
	for _, other in Combatants.all() do
		local oRoot = rootOf(other)
		if
			other ~= m.c
			and not m.bowled[other]
			and not other.fighter.dead
			and enemies(by.c, other)
			and oRoot
			and (oRoot.Position - at).Magnitude < BOWL_REACH
			and (oRoot.Position - at):Dot(m.dir) > 0
		then
			m.bowled[other] = true
			local moving = false
			for _, o in moves do
				moving = moving or o.c == other
			end
			if not moving and hold(other, "stagger", rules.p.bowl_stagger_s, now) then
				Combatants.tell("staggered", other, by.c)
				throw(
					by,
					other,
					m.dir,
					Impact.throw(BOWL_SHOVE_M, other.weight or 1, false, rules.p),
					false,
					now
				)
			end
		end
	end
end

local function stepMoves(now: number, dt: number)
	local bodies: { Instance } = {}
	for model in Combatants.all() do
		table.insert(bodies, model)
	end
	ray.FilterDescendantsInstances = bodies
	for _, m in table.clone(moves) do
		if not table.find(moves, m) then
			continue -- a newer push took its place just now
		end
		local root = rootOf(m.c)
		local over = root == nil or not m.c.model.Parent or m.c.fighter.dead
		if root and not over then
			local target = if m.by then met(m.by, m.dir) else nil
			if m.by and target then
				affect(m.by, target, m.effects, now)
				over = true
			else
				local studs = if m.thrower
					then m.total * Impact.slide((now - m.startAt) / m.ms) - (m.total - m.left)
					else m.speed * dt
				local step = m.dir * math.clamp(studs, 0, m.left)
				for _, y in rayHeights(m.c, root) do
					if
						not over
						and workspace:Raycast(root.Position + Vector3.new(0, y, 0), step + m.dir * 1.5, ray)
					then
						over = true
					end
				end
				if over then
					slam(m, now)
				else
					root.CFrame += step
					m.left -= step.Magnitude
					over = m.left <= 1e-3 or (m.thrower ~= nil and now - m.startAt >= m.ms)
					bowl(m, root.Position, now)
				end
			end
			if over then
				root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			end
		end
		local at = table.find(moves, m)
		if over and at then
			table.remove(moves, at)
		end
	end
end

-- What the owner's hotbar shows: when each ability is ready again, what is active, the ultimate's charge.
-- Times are on workspace:GetServerTimeNow(), which clients share.
local function mirror(u: Unit, now: number)
	local model, clock = u.c.model, workspace:GetServerTimeNow()
	for i, id in u.slots do
		local left = Abilities.cooldownLeft(u.caster, id, now)
		local name = "AbilityReady" .. i
		local shown = (model:GetAttribute(name) :: number?) or 0
		if left <= 0 then
			if shown ~= 0 then
				model:SetAttribute(name, 0)
			end
		elseif math.abs(shown - (clock + left / 1000)) > 0.1 then
			model:SetAttribute(name, clock + left / 1000)
		end
		local on = u.caster.stances[id] == true
		for _, s in u.caster.statuses do
			on = on or (s.ability == id and now < s.until_)
		end
		if id == "war_standfast" then
			on = u.c.fighter.shield > 0 and now < u.c.fighter.shieldUntil
		end
		model:SetAttribute("AbilityOn" .. i, on)
	end
	model:SetAttribute("UltCharge", math.floor(Abilities.charge(u.caster) * 100))
	local cast = u.caster.cast
	model:SetAttribute("Casting", if cast then cast.id else nil)
	model:SetAttribute("Charging", if AbilityService.dashing(u.c) then true else nil)
end

-- After the simulation step.
function AbilityService.post(now: number, dt: number)
	stepMoves(now, dt)
	for _, u in units do
		if u.c.model.Parent then
			mirror(u, now)
		end
	end
	local remote = Net.get("AbilityFx")
	for _, f in fx do
		remote:FireAllClients(f[1], f[2], f[3])
	end
	table.clear(fx)
	for _, s in said do
		if AbilityService.notify then
			AbilityService.notify(s.player, s.text)
		end
	end
	table.clear(said)
end

function AbilityService.start()
	Combatants.onAbilityEvents = AbilityService.handle
	Combatants.onBraced = function(attacker, holder, now)
		local u = units[holder]
		if u and enemies(holder, attacker) then
			shove(u, attacker, now)
		end
	end
	Net.get("AbilityUse").OnServerEvent:Connect(function(player, slot)
		if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > 5 then
			return
		end
		for c, u in units do
			if c.player == player and c.model.Parent then
				u.pressed = slot
			end
		end
	end)
end

return AbilityService
