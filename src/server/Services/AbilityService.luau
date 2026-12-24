--!strict
-- Class abilities in play (T-043). Core/Abilities decides what may be used and when; this carries out what
-- comes back in the world: dashes, knockback, taunts, help for allies. Presses arrive by remote, wait here,
-- and are handled inside the simulation step like the rest of the rules. Moving characters and firing
-- remotes happens after it (AbilityService.post).
--
-- Only the Warrior's abilities are carried out so far. The other classes need K-25 (Core/AbilityRunner) for
-- lights, projectiles, zones and decoys.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Core.Abilities)
local Combat = require(Shared.Core.Combat)
local Effects = require(Shared.Core.Effects)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)

local AbilityService = {}
local rules = Db.abilities
local S = Config.StudsPerMetre

local DASH_MS = 450 -- how long the full length of a dash takes
local KNOCKBACK_MS = 220
local DASH_REACH = 5 -- studs in front of the caster that a charge connects at
local AURA_S = 0.3 -- a stance's help for allies lasts this long after they leave it

-- Set by MonsterService: turn a monster on a player for some seconds. False if it can't see them.
AbilityService.onTaunt = nil :: ((Model, Model, number) -> ())?
-- Set by RaidPlayers: tell a player something.
AbilityService.notify = nil :: ((Player, string) -> ())?

type Unit = {
	c: Combatants.Combatant,
	caster: Abilities.Caster,
	slots: { string }, -- ability ids on Q E R Z X
	pressed: number?,
}

type Move = {
	c: Combatants.Combatant,
	dir: Vector3,
	speed: number, -- studs a second
	left: number, -- studs still to go
	by: Unit?, -- a dash: whose, and what happens to the first enemy it meets
	effects: { Abilities.Effect },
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
	units[c] = { c = c, caster = caster, slots = slots, pressed = nil }
	for i, id in slots do
		c.model:SetAttribute("Ability" .. i, id)
	end
end

local function push(c: Combatants.Combatant, dir: Vector3, metres: number, ms: number, by: Unit?, list: any)
	local studs = metres * S
	table.insert(
		moves,
		{ c = c, dir = dir, speed = studs / (ms / 1000), left = studs, by = by, effects = list or {} }
	)
end

-- Stagger, knock back or otherwise affect one enemy.
local function affect(from: Unit, target: Combatants.Combatant, e: Abilities.Effect, now: number)
	local root, tRoot = rootOf(from.c), rootOf(target)
	if target.fighter.dead or not (root and tRoot) then
		return
	end
	if e.stat == "knockback" then
		push(target, flat(tRoot.Position - root.Position) or root.CFrame.LookVector, e.value, KNOCKBACK_MS)
	elseif e.kind == "damage" then
		Combatants.hurt(from.c, target, e.value, now)
	elseif target.caster then
		AbilityService.handle(target, Abilities.receive(target.caster, rules, e, now), now)
	elseif e.stat == "stagger" then
		Combat.stagger(target.fighter, rules.combat, e.duration * 1000, now)
	elseif target.statuses and (e.kind == "debuff" or e.stat == "root") then
		Effects.give(target.statuses, e.ability, e.stat, e.value, e.duration, now)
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

local function release(u: Unit, ev: Abilities.Event, now: number)
	local root = rootOf(u.c)
	if not root then
		return
	end
	local onHit = {}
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
			for _, other in inRange(u, e.radius) do
				if enemies(u.c, other) and Combatants.clear(u.c, other) then
					affect(u, other, e, now)
				end
			end
		end
	end
	if rules.abilities[ev.ability].kind == "dash" then
		push(u.c, flat(root.CFrame.LookVector) or Vector3.zAxis, ev.range, DASH_MS, u, onHit)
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

-- Hold the Line shelters allies standing behind the Warrior.
local function shelter(u: Unit, now: number)
	local root = rootOf(u.c)
	for _, id in Abilities.activeStances(u.caster) do
		for _, e in rules.effects[id] do
			if root and e.target == "allies_behind" then
				for _, other in inRange(u, e.radius_m) do
					local oRoot = rootOf(other)
					local behind = oRoot and (oRoot.Position - root.Position):Dot(root.CFrame.LookVector) < 0
					if other.caster and other.statuses and behind and not enemies(u.c, other) then
						Effects.give(other.statuses, id .. "_ally", e.stat, e.value, AURA_S, now)
					end
				end
			end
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
		shelter(u, now)
	end
end

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true
local MOVE_RAYS = { 0, -2.6 } -- chest height, and knee height for chests and barrels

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

local function stepMoves(now: number, dt: number)
	local bodies: { Instance } = {}
	for model in Combatants.all() do
		table.insert(bodies, model)
	end
	ray.FilterDescendantsInstances = bodies
	for i = #moves, 1, -1 do
		local m = moves[i]
		local root = rootOf(m.c)
		local over = root == nil or not m.c.model.Parent or m.c.fighter.dead
		if root and not over then
			local target = if m.by then met(m.by, m.dir) else nil
			if m.by and target then
				for _, e in m.effects do
					affect(m.by, target, e, now)
				end
				over = true
			else
				local step = m.dir * math.min(m.speed * dt, m.left)
				for _, y in MOVE_RAYS do
					if workspace:Raycast(root.Position + Vector3.new(0, y, 0), step + m.dir * 1.5, ray) then
						over = true
					end
				end
				if not over then
					root.CFrame += step
					m.left -= step.Magnitude
					over = m.left <= 1e-3
				end
			end
			if over then
				root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			end
		end
		if over then
			table.remove(moves, table.find(moves, m) :: number)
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
