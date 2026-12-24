--!strict
-- Monsters in the raid. Map setup: tag a Part "MonsterSpawn" with attributes
--   Enemy (default "en_hollowed"), Count (default 3).
-- Decisions come from the pure brains in Core (Hollowed, Lampwraith, Bonewright); this file gathers
-- what they sense, moves models, starts attacks, and carries out side effects (snuffing lights).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
local Hollowed = require(Shared.Core.Hollowed)
local Lampwraith = require(Shared.Core.Lampwraith)
local Bonewright = require(Shared.Core.Bonewright)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local LootService = require(script.Parent.LootService)
local RaidPlayers = require(script.Parent.RaidPlayers)
local ProjectileService = require(script.Parent.ProjectileService)
local AbilityService = require(script.Parent.AbilityService)
local Effects = require(Shared.Core.Effects)

type Monster = {
	model: Model,
	row: any,
	kind: string, -- "hollowed" | "lampwraith" | "bonewright"
	brain: any,
	combatant: Combatants.Combatant,
	lastAttack: number,
	restUntil: number?, -- Lampwraith: ignores fixtures until then, so the map doesn't go dark too fast
	taunt: { by: Model, until_: number }?, -- a War Cry: only this player exists for it until then (seconds)
	aimAt: Model?, -- Bonewright: who the shot being drawn is for
	home: Vector3, -- where it spawned; idle wandering stays in sight of it (its own room)
	roomCentre: Vector3?, -- its room's floor box, when the map says (Greybox); idle wandering stays inside
	roomHalf: Vector3?,
}

local KIND = { en_lampwraith = "lampwraith", en_bonewright = "bonewright" }
local function kindOf(row: any): string
	return (KIND :: { [string]: string })[row.id] or "hollowed"
end

local MonsterService = {}
local monsters: { [Model]: Monster } = {}
local S = Config.StudsPerMetre
local seed = 1

local function toMetres(p: Vector3): Hollowed.Vec
	return { x = p.X / S, y = p.Y / S, z = p.Z / S }
end

local function toStuds(v: Hollowed.Vec): Vector3
	return Vector3.new(v.x * S, v.y * S, v.z * S)
end

-- A curved bow with its string, held across the palm: upright once the arm is raised to shoot
-- (client Poses "draw"). Points are in the hand's space: -Y runs along the fingers, Z along the bow.
local function addBow(model: Model, hand: BasePart)
	local WOOD, STRING = Color3.fromRGB(92, 64, 40), Color3.fromRGB(220, 214, 196)
	local function piece(a: Vector3, b: Vector3, thick: number, color: Color3)
		local p = Instance.new("Part")
		p.Name = "Bow"
		p.Size = Vector3.new(thick, thick, (b - a).Magnitude + 0.05)
		p.Color = color
		p.Material = if color == WOOD then Enum.Material.Wood else Enum.Material.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = hand.CFrame * CFrame.lookAt((a + b) / 2, b, Vector3.xAxis)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hand, p
		weld.Parent = p
		p.Parent = model
	end
	for _, s in { 1, -1 } do
		piece(Vector3.new(0, -0.2, 0), Vector3.new(0, -0.05, 1.1 * s), 0.24, WOOD)
		piece(Vector3.new(0, -0.05, 1.1 * s), Vector3.new(0, 0.55, 2 * s), 0.17, WOOD)
	end
	piece(Vector3.new(0, 0.55, 2), Vector3.new(0, 0.55, -2), 0.05, STRING)
end

-- The Hollowed use the free "Skeletal Warrior" model (assets/ASSETS.md); fallback is a default rig.
local function buildModel(row: any): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild("Hollowed")
	local model: Model
	if source and source:IsA("Model") then
		model = source:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
	else
		local desc = Instance.new("HumanoidDescription")
		local ash = Color3.fromRGB(96, 100, 88)
		desc.HeadColor, desc.TorsoColor = ash, Color3.fromRGB(60, 58, 52)
		desc.LeftArmColor, desc.RightArmColor, desc.LeftLegColor, desc.RightLegColor = ash, ash, ash, ash
		model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false -- saved models may be anchored; monsters must move
		end
	end
	if not model:FindFirstChildOfClass("Humanoid") then
		Instance.new("Humanoid").Parent = model
	end
	local rootPart = model:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then
		model.PrimaryPart = rootPart
	end
	model.Name = row.name
	model:SetAttribute("Monster", row.id)
	if row.id == "en_bonewright" then
		-- bleached, bone-white bones and a plain wooden bow in the left hand
		for _, d in model:GetDescendants() do
			if d:IsA("SurfaceAppearance") then
				d:Destroy()
			elseif d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				d.Color = Color3.fromRGB(120, 110, 90) -- lights wash paler, smooth bones out to flat white
				d.Material = Enum.Material.Limestone
			end
		end
		local hand = model:FindFirstChild("LeftHand") or model:FindFirstChild("Left Arm")
		if hand and hand:IsA("BasePart") then
			addBow(model, hand)
		end
	end
	if row.id == "en_lampwraith" then
		-- a pale, half-seen spirit that hovers and gives off a faint cold glow
		for _, d in model:GetDescendants() do
			if d:IsA("SurfaceAppearance") then
				d:Destroy() -- the skeleton's textures would hide the pale colour
			elseif d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				d.Color = Color3.fromRGB(150, 185, 205)
				d.Material = Enum.Material.Glass
				d.Transparency = math.max(d.Transparency, 0.45)
				d.CastShadow = false
			elseif d:IsA("Decal") or d:IsA("Texture") then
				d.Transparency = 0.6
			end
		end
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(150, 200, 255)
			glow.Range = 9
			glow.Brightness = 0.5
			glow.Shadows = false
			glow.Parent = head
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = hum
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.WalkSpeed = row.move_speed / 100 * S
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	-- they climbed pillars, barrels and players, and got stuck on top
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	if row.id == "en_lampwraith" then
		hum.AutomaticScalingEnabled = false -- scaling resets HipHeight when the model enters the world
		hum.HipHeight += 1.2 -- hovers
	end
	return model
end

local function spawnOne(row: any, at: Vector3, roomCentre: Vector3?, roomHalf: Vector3?)
	local model = buildModel(row)
	model:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)))
	model.Parent = workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil) -- the server moves monsters
	end)
	seed += 1
	local fighter = Combat.newFighter(
		{ base_health = row.health, resource_max = 100, resource_regen = 25 },
		{ armor = row.armor_phys, team = "monsters" }
	)
	if table.find(string.split(row.weakness, "|"), "head") then
		fighter.zoneMult = { head = 2 }
	end
	local m: Monster
	local c: Combatants.Combatant = {
		model = model,
		fighter = fighter,
		weaponFamily = kindOf(row),
		weaponDamage = row.damage,
		reachStuds = Db.ai.lunge_range_m * S + 2,
		player = nil,
		attackHeldSince = nil,
		wantBlock = false,
		swingDir = "overhead",
		checkedWall = true,
		onDeath = function()
			monsters[model] = nil
			local pos = root.Position
			LootService.dropBody(
				row.name,
				pos,
				LootService.rollContainer(row.loot_table, row.source_tier),
				model
			)
			model:Destroy() -- the corpse copy replaces it
		end,
	}
	local kind = kindOf(row)
	if kind == "bonewright" then
		c.ranged = true
		-- the arrow leaves when the draw turns active, aimed at the target as it stands then
		c.onActive = function(self, _now)
			local target = m and m.aimAt
			local tRoot = target and target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not tRoot then
				return
			end
			local from = root.Position + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 1.5
			local skip: { Instance } = {}
			for other in monsters do
				table.insert(skip, other)
			end
			local volley = self.fighter.attack ~= nil and self.fighter.attack.id == "bonewright_volley"
			local rowId = if volley then "volley_arrow" else "arrow"
			local dir = ProjectileService.aim(rowId, from, tRoot.Position)
			local n = if volley then Db.ai.bonewright_volley_arrows else 1
			for i = 1, n do
				local spread = (i - (n + 1) / 2) * math.rad(4)
				ProjectileService.fire(
					self,
					rowId,
					from,
					CFrame.Angles(0, spread, 0):VectorToWorldSpace(dir),
					row.damage,
					skip
				)
			end
			Noise.emit(root.Position, Db.ai.swing_noise_m, model)
		end
	elseif kind == "lampwraith" then
		-- chilling touch: a landed blow slows the target briefly
		c.onHit = function(_self, target, result)
			if result == "hit" and target.player then
				target.model:SetAttribute("ChillUntil", os.clock() + Db.ai.lampwraith_slow_s)
				target.model:SetAttribute("ChillPct", Db.ai.lampwraith_slow_pct)
			end
		end
	end
	local brain: any = if kind == "lampwraith"
		then Lampwraith.new(toMetres(at), seed)
		elseif kind == "bonewright" then Bonewright.new(toMetres(at), seed, row)
		else Hollowed.new(toMetres(at), seed)
	m = {
		model = model,
		row = row,
		kind = kind,
		brain = brain,
		combatant = c,
		lastAttack = 0,
		restUntil = nil :: number?,
		taunt = nil :: { by: Model, until_: number }?,
		aimAt = nil :: Model?,
		home = at,
		roomCentre = roomCentre,
		roomHalf = roomHalf,
	}
	monsters[model] = m
	Combatants.add(c)
end

local function addSpawn(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local row = Db.enemies[(inst:GetAttribute("Enemy") :: string?) or "en_hollowed"]
	if not row then
		return
	end
	for i = 1, (inst:GetAttribute("Count") :: number?) or 3 do
		local offset = Vector3.new(math.cos(i * 2.1) * 4, 0, math.sin(i * 2.1) * 4)
		spawnOne(
			row,
			inst.Position + offset,
			inst:GetAttribute("RoomCentre") :: Vector3?,
			inst:GetAttribute("RoomHalf") :: Vector3?
		)
	end
end

-- Living player characters near a point (metres), for the brain's "sight_close" check.
local function nearbyPlayers(): { Hollowed.Target }
	local out = {}
	for _, c in Combatants.all() do
		if c.player and not c.fighter.dead then
			local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				table.insert(out, { id = c.model, pos = toMetres(root.Position) })
			end
		end
	end
	return out
end

-- How bright a carried torch seems to a Lampwraith. Fixtures reach 3.25 (bloodfire wall light) and the torch's real
-- 1.4 lost to all of them, so it never came for the carrier while anything else in sight was lit.
local CARRIED_LIGHT_PULL = 4

-- Lit fixtures (Shared/Lights) a Lampwraith can sense: within its light range and not behind a wall.
local sightRay = RaycastParams.new()
sightRay.FilterType = Enum.RaycastFilterType.Exclude
local function litFixtures(from: Vector3, rangeStuds: number, exclude: { Instance }): { Lampwraith.Fixture }
	local out: { Lampwraith.Fixture } = {}
	for _, inst in CollectionService:GetTagged("Flicker") do
		if inst:IsA("Light") and inst.Name == "Light" and inst.Enabled then
			local p = inst.Parent
			if p and p:IsA("BasePart") then
				local d = (p.Position - from).Magnitude
				if d <= rangeStuds then
					local fixture = inst:FindFirstAncestorOfClass("Model")
					local filter = table.clone(exclude)
					if fixture then
						table.insert(filter, fixture)
					end
					sightRay.FilterDescendantsInstances = filter
					local hit = workspace:Raycast(from, p.Position - from, sightRay)
					table.insert(out, {
						id = inst,
						pos = toMetres(p.Position),
						brightness = inst.Brightness,
						visible = hit == nil,
					})
				end
			end
		end
	end
	return out
end

-- Put out a fixture for the rest of the raid.
local function snuffFixture(light: Light)
	light.Enabled = false
	light:SetAttribute("CastsShadow", false)
	local fixture = light:FindFirstAncestorOfClass("Model")
	if fixture then
		for _, d in fixture:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Flame" then
				d.Transparency = 1
			elseif d:IsA("ParticleEmitter") then
				d.Enabled = false
			elseif d:IsA("Sound") then
				d:Stop()
			end
		end
	end
end

-- Put out a player's carried torch; it can't be relit for lampwraith_relight_s.
local function snuffPlayer(character: Model)
	local player = game:GetService("Players"):GetPlayerFromCharacter(character)
	local rp = player and RaidPlayers.get(player)
	if not rp then
		return
	end
	character:SetAttribute("SnuffedUntil", os.clock() + Db.ai.lampwraith_relight_s)
	RaidPlayers.refresh(rp)
	task.delay(Db.ai.lampwraith_relight_s + 0.1, function()
		if character.Parent and rp then
			RaidPlayers.refresh(rp)
		end
	end)
end

local function turnTo(root: BasePart, target: Model)
	local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if tRoot then
		local flat = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
end

-- Think at a few Hz; movement and attacks then play out in the simulation step.
-- Walls between a monster and a point: solid world parts only (characters and arrows ignored).
local wallRay = RaycastParams.new()
wallRay.FilterType = Enum.RaycastFilterType.Exclude
wallRay.RespectCanCollide = true

local function walled(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, wallRay) ~= nil
end

-- What this monster can hear: a noise through a wall carries only `wall_muffle` of its radius, so
-- monsters in the next room don't come running at every footstep.
local function heardBy(root: BasePart, noises: { any }): { any }
	local out = {}
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	for _, n in noises do
		local at = toStuds(n.pos) + Vector3.new(0, 1.5, 0)
		local d = (at - eye).Magnitude / S
		if d <= n.radius then
			if walled(eye, at) then
				local r = n.radius * Db.ai.wall_muffle
				if d <= r then
					table.insert(out, { pos = n.pos, radius = r, at = n.at, source = n.source })
				end
			else
				table.insert(out, n)
			end
		end
	end
	return out
end

-- Players this monster could notice up close: only those it can actually see.
local function seenBy(root: BasePart, players: { Hollowed.Target }): { Hollowed.Target }
	local out = {}
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	for _, t in players do
		local tRoot = (t.id :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		local near = tRoot and (tRoot.Position - root.Position).Magnitude <= Db.ai.sight_close_m * S + 2
		if tRoot and (not near or not walled(eye, tRoot.Position)) then
			table.insert(out, t)
		end
	end
	return out
end

-- Players who just came through the raid gate: monsters ignore them and their noise for a moment.
local function arriving(character: any): boolean
	if typeof(character) ~= "Instance" then
		return false
	end
	local at = (character :: Instance):GetAttribute("ArrivedAt") :: number?
	return at ~= nil and time() - at < Db.ai.arrival_grace_s
end

function MonsterService.think(now: number)
	local allNoises = {}
	for _, n in Noise.recentMetres() do
		if not arriving(n.source) then
			table.insert(allNoises, n)
		end
	end
	local allPlayers = {}
	for _, t in nearbyPlayers() do
		if not arriving(t.id) then
			table.insert(allPlayers, t)
		end
	end
	local ignore: { Instance } = {}
	for _, c in Combatants.all() do
		table.insert(ignore, c.model)
	end
	local arrows = workspace:FindFirstChild("Projectiles")
	if arrows then
		table.insert(ignore, arrows)
	end
	wallRay.FilterDescendantsInstances = ignore
	for model, m in monsters do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = model:FindFirstChildOfClass("Humanoid")
		if root and hum and not m.combatant.fighter.dead then
			local pos = toMetres(root.Position)
			local noises = heardBy(root, allNoises)
			local players = seenBy(root, allPlayers)
			local sensed: { Hollowed.Target } = allPlayers
			local taunt = m.taunt
			if taunt and now < taunt.until_ and Combatants.get(taunt.by) then
				local by = taunt.by
				-- it hears the taunter wherever they go, and nobody else
				local function only(list: { Hollowed.Target }): { Hollowed.Target }
					local out = {}
					for _, t in list do
						if t.id == by then
							table.insert(out, t)
						end
					end
					return out
				end
				players = only(players)
				sensed = only(allPlayers)
				local at = sensed[1]
				noises = {}
				if at then
					table.insert(noises, { pos = at.pos, radius = 60, at = now, source = by })
				end
			end
			local intent: any
			if m.kind == "lampwraith" then
				-- what it senses: lights players carry (behind walls or not) and lit fixtures
				local targets = {}
				for _, t in sensed do -- it senses carried light through walls
					local character = t.id :: Model
					local tRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local lit = character:GetAttribute("TorchLit") == true
					local visible = true
					if tRoot then
						sightRay.FilterDescendantsInstances = { model, character }
						visible = workspace:Raycast(root.Position, tRoot.Position - root.Position, sightRay)
							== nil
					end
					table.insert(targets, {
						id = character,
						pos = t.pos,
						light = if lit then CARRIED_LIGHT_PULL else nil,
						visible = visible,
					})
				end
				local fixtures = if now < (m.restUntil or 0)
					then {}
					else litFixtures(root.Position, Db.ai.lampwraith_light_range_m * S, { model })
				intent = Lampwraith.step(m.brain, Db.ai, now, pos, noises, targets, fixtures)
				local snuffed = intent.snuff
				if typeof(snuffed) == "Instance" then
					local inst = snuffed :: Instance
					if inst:IsA("Light") then
						snuffFixture(inst)
						m.restUntil = now + Db.ai.lampwraith_rest_s
					elseif inst:IsA("Model") then
						snuffPlayer(inst)
					end
				end
			elseif m.kind == "bonewright" then
				-- it sees a player in line of sight who is close or carries a lit torch
				-- (arrows pass through other monsters, so those don't block its view either)
				local targets = {}
				local seeThrough: { Instance } = {}
				for other in monsters do
					table.insert(seeThrough, other)
				end
				for _, t in players do
					local character = t.id :: Model
					local tRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local visible = false
					if tRoot then
						local near = (tRoot.Position - root.Position).Magnitude
							<= Db.ai.bonewright_retreat_m * S
						if near or character:GetAttribute("TorchLit") == true then
							local filter = table.clone(seeThrough)
							table.insert(filter, character)
							sightRay.FilterDescendantsInstances = filter
							visible = workspace:Raycast(
								root.Position,
								tRoot.Position - root.Position,
								sightRay
							) == nil
						end
					end
					table.insert(targets, { id = character, pos = t.pos, visible = visible })
				end
				intent = Bonewright.step(m.brain, Db.ai, now, pos, noises, targets)
				if intent.rattle then
					-- the rattle calls Hollowed to the player it spotted, not to the archer
					local spotted = m.brain.goal
					Noise.emit(
						if spotted then toStuds(spotted) else root.Position,
						Db.ai.bonewright_rattle_m,
						model
					)
				end
			else
				intent = Hollowed.step(m.brain, Db.ai, now, pos, noises, players)
			end
			-- idle wandering never leaves the room it spawned in (no drifting into entrance rooms)
			if intent.moveTo and intent.state == "wander" then
				local to = toStuds(intent.moveTo)
				local c, h = m.roomCentre, m.roomHalf
				if c and h then
					-- keep the spot inside its own room's walls
					local x = math.clamp(to.X, c.X - h.X, c.X + h.X)
					local z = math.clamp(to.Z, c.Z - h.Z, c.Z + h.Z)
					intent.moveTo = toMetres(Vector3.new(x, to.Y, z))
				else
					local up = Vector3.new(0, 2, 0)
					if walled(m.home + up, Vector3.new(to.X, m.home.Y, to.Z) + up) then
						intent.moveTo = nil
					end
				end
			end
			if intent.moveTo then
				hum:MoveTo(toStuds(intent.moveTo))
			elseif intent.stop then
				hum:MoveTo(root.Position)
			end
			local f = m.combatant.fighter
			if m.aimAt and f.phase == "windup" and not intent.moveTo then
				turnTo(root, m.aimAt) -- a standing archer keeps facing its target while it draws
			end
			hum.WalkSpeed = (m.row.move_speed / 100 * S)
				* (if intent.state == "wander" then 0.5 else 1)
				* Effects.modifiers(m.combatant.statuses or {}, now * 1000).speed
			-- the archer's brain spaces its own shots
			local rested = m.kind == "bonewright" or now - m.lastAttack >= m.row.attack_interval_s
			if intent.attack and f.phase == "idle" and rested then
				turnTo(root, intent.attack :: Model)
				local attackId = intent.attackId or "hollowed_swipe"
				if Combatants.attackWith(m.combatant, attackId, "overhead", now * 1000) then
					m.lastAttack = now
					m.aimAt = intent.attack :: Model
				end
			end
		end
	end
end

-- War Cry and Standfast: the monster forgets its target and goes for the player who called, if it can see
-- them.
local function taunted(model: Model, by: Model, seconds: number)
	local m = monsters[model]
	local caller = Combatants.get(by)
	if m and caller and Combatants.clear(m.combatant, caller) then
		by:SetAttribute("ArrivedAt", nil) -- whoever calls them has given up the quiet moment after arriving
		m.taunt = { by = by, until_ = time() + seconds }
		if m.kind ~= "lampwraith" and m.brain.target ~= by then
			m.brain.state, m.brain.target = "wander", nil
		end
	end
end

function MonsterService.start()
	AbilityService.onTaunt = taunted
	for _, s in CollectionService:GetTagged("MonsterSpawn") do
		task.spawn(addSpawn, s)
	end
	CollectionService:GetInstanceAddedSignal("MonsterSpawn"):Connect(addSpawn)
end

return MonsterService
