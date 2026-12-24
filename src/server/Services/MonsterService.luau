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
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local LootService = require(script.Parent.LootService)
local RaidPlayers = require(script.Parent.RaidPlayers)

type Monster = {
	model: Model,
	row: any,
	kind: string, -- "hollowed" | "lampwraith"
	brain: any,
	combatant: Combatants.Combatant,
	lastAttack: number,
	restUntil: number?, -- Lampwraith: ignores fixtures until then, so the map doesn't go dark too fast
}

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

local function spawnOne(row: any, at: Vector3)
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
		weaponFamily = if row.id == "en_lampwraith" then "lampwraith" else "hollowed",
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
	local kind = if row.id == "en_lampwraith" then "lampwraith" else "hollowed"
	if kind == "lampwraith" then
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
		else Hollowed.new(toMetres(at), seed)
	m = {
		model = model,
		row = row,
		kind = kind,
		brain = brain,
		combatant = c,
		lastAttack = 0,
		restUntil = nil :: number?,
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
		spawnOne(row, inst.Position + offset)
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
function MonsterService.think(now: number)
	local noises = Noise.recentMetres()
	local players = nearbyPlayers()
	for model, m in monsters do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = model:FindFirstChildOfClass("Humanoid")
		if root and hum and not m.combatant.fighter.dead then
			local pos = toMetres(root.Position)
			local intent: any
			if m.kind == "lampwraith" then
				-- what it senses: lights players carry (behind walls or not) and lit fixtures
				local targets = {}
				for _, t in players do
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
			else
				intent = Hollowed.step(m.brain, Db.ai, now, pos, noises, players)
			end
			if intent.moveTo then
				hum:MoveTo(toStuds(intent.moveTo))
			elseif intent.stop then
				hum:MoveTo(root.Position)
			end
			local f = m.combatant.fighter
			hum.WalkSpeed = (m.row.move_speed / 100 * S) * (if intent.state == "wander" then 0.5 else 1)
			if intent.attack and f.phase == "idle" and now - m.lastAttack >= m.row.attack_interval_s then
				turnTo(root, intent.attack :: Model)
				local attackId = intent.attackId or "hollowed_swipe"
				if Combatants.attackWith(m.combatant, attackId, "overhead", now * 1000) then
					m.lastAttack = now
				end
			end
		end
	end
end

function MonsterService.start()
	for _, s in CollectionService:GetTagged("MonsterSpawn") do
		task.spawn(addSpawn, s)
	end
	CollectionService:GetInstanceAddedSignal("MonsterSpawn"):Connect(addSpawn)
end

return MonsterService
