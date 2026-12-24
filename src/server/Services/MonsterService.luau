--!strict
-- Monsters in the raid. R1: Hollowed packs. Map setup: tag a Part "MonsterSpawn" with attributes
--   Enemy (default "en_hollowed"), Count (default 3).
-- Decisions come from Core/Hollowed (pure, tested); this file moves models and starts attacks.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
local Hollowed = require(Shared.Core.Hollowed)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local LootService = require(script.Parent.LootService)

type Monster = {
	model: Model,
	row: any,
	brain: Hollowed.Brain,
	combatant: Combatants.Combatant,
	lastAttack: number,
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
		weaponFamily = "hollowed",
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
	m = { model = model, row = row, brain = Hollowed.new(toMetres(at), seed), combatant = c, lastAttack = 0 }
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

-- Think at a few Hz; movement and attacks then play out in the simulation step.
function MonsterService.think(now: number)
	local noises = Noise.recentMetres()
	local players = nearbyPlayers()
	for model, m in monsters do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = model:FindFirstChildOfClass("Humanoid")
		if root and hum and not m.combatant.fighter.dead then
			local intent = Hollowed.step(m.brain, Db.ai, now, toMetres(root.Position), noises, players)
			if intent.moveTo then
				hum:MoveTo(toStuds(intent.moveTo))
			elseif intent.stop then
				hum:MoveTo(root.Position)
			end
			local f = m.combatant.fighter
			hum.WalkSpeed = (m.row.move_speed / 100 * S) * (if intent.state == "wander" then 0.5 else 1)
			if intent.attack and f.phase == "idle" and now - m.lastAttack >= m.row.attack_interval_s then
				local target = intent.attack :: Model
				local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
				if tRoot then
					local flat = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
					root.CFrame = CFrame.lookAt(root.Position, flat)
				end
				if Combatants.attackWith(m.combatant, "hollowed_swipe", "overhead", now * 1000) then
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
