--!strict
-- Animations and sounds for every character, driven by the server's combat attributes. Cosmetic.
--   Light attacks play Roblox's R15 sword slash; heavies, blocks and staggers are posed in code
--   (WeaponVisuals). Hollowed use Roblox's zombie idle/walk. Footsteps, swings, hits, blocks, parries.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Art = require(Shared.Art)
local Audio = require(Shared.Audio)
local Cues = require(Shared.Cues)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Hollowed = require(Shared.Core.Hollowed)
local MonsterMotion = require(script.Parent:WaitForChild("MonsterMotion"))

local Feel = {}

local ANIM = {
	slash = "rbxassetid://522635514",
	zombieIdle = "rbxassetid://616158929",
	zombieWalk = "rbxassetid://616168032",
}

type Actor = {
	model: Model,
	animator: Animator?,
	tracks: { [string]: AnimationTrack },
	lastPhase: string,
	nextStep: number,
	monster: boolean,
	posed: boolean, -- moved by MonsterMotion: no Roblox animations, and its steps sound when its feet land
	voice: string?, -- whose sounds it makes (shared/Cues)
	nextIdle: number,
	nextHurt: number,
	warning: Highlight?, -- it glows while it winds up
}

local actors: { [Model]: Actor } = {}

local IDLE_STUDS = 60 -- monsters further off than this don't mutter

-- What somebody's feet are on, by the floor under them.
local GROUND: { [Enum.Material]: string } = {
	[Enum.Material.WoodPlanks] = "step_wood",
	[Enum.Material.Wood] = "step_wood",
	[Enum.Material.Fabric] = "step_carpet",
	[Enum.Material.Carpet] = "step_carpet",
	[Enum.Material.Grass] = "step_grass",
	[Enum.Material.LeafyGrass] = "step_grass",
	[Enum.Material.Ground] = "step_grass",
}
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

-- Our floors are painted: plain parts with a pattern on top.
local PAINTED: { [string]: string } = {
	[Art.parquet] = "step_wood",
	[Art.meadow] = "step_grass",
	[Art.lane] = "step_grass",
}

local function ground(m: Model, root: BasePart): string
	ray.FilterDescendantsInstances = { m }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), ray)
	if not hit then
		return "step_stone"
	end
	for _, rug in CollectionService:GetTagged("Rug") do -- rays pass through rugs
		if rug:IsA("BasePart") then
			local p, half = rug.CFrame:PointToObjectSpace(hit.Position), rug.Size / 2
			if math.abs(p.X) < half.X and math.abs(p.Z) < half.Z and math.abs(p.Y) < 1 then
				return "step_carpet"
			end
		end
	end
	local paint = hit.Instance:FindFirstChildOfClass("Texture")
	return paint and PAINTED[paint.Texture] or GROUND[hit.Material] or "step_stone"
end

local function bodyOf(m: Instance): string
	local row = Cues.monsters[(m:GetAttribute("Monster") :: string?) or ""]
	return "hit_" .. (if row then row.body else "flesh")
end

local function track(a: Actor, name: string): AnimationTrack?
	local existing = a.tracks[name]
	if existing then
		return existing
	end
	if not a.animator then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = ANIM[name]
	local ok, t = pcall(function()
		return (a.animator :: Animator):LoadAnimation(anim)
	end)
	if ok and t then
		a.tracks[name] = t
		return t
	end
	return nil
end

local function add(model: Model)
	if actors[model] then
		return
	end
	local hum = model:WaitForChild("Humanoid", 5) :: Humanoid?
	if not hum then
		return
	end
	local animator = hum:WaitForChild("Animator", 5) :: Animator?
	local row = Cues.monsters[(model:GetAttribute("Monster") :: string?) or ""]
	local a: Actor = {
		model = model,
		animator = animator,
		tracks = {},
		lastPhase = "idle",
		nextStep = 0,
		monster = model:GetAttribute("Monster") ~= nil,
		posed = MonsterMotion.moves(model),
		voice = if row then "voice_" .. row.voice else nil,
		nextIdle = os.clock() + math.random() * 10,
		nextHurt = 0,
	}
	actors[model] = a
	if not a.monster then
		-- Roblox plays a running sound of its own on every player; ours follow the floor and the armour
		task.spawn(function()
			local root = model:WaitForChild("HumanoidRootPart", 5)
			local own = root and root:WaitForChild("Running", 5)
			if own and own:IsA("Sound") then
				own.Volume = 0
			end
		end)
	end
	if a.monster and not a.posed then
		local idle = track(a, "zombieIdle")
		if idle then
			idle.Looped = true
			idle:Play()
		end
	end
	model.Destroying:Connect(function()
		actors[model] = nil
	end)
end

-- A monster about to strike glows, brighter until the blow falls: when to roll, step back or raise the guard. Bosses
-- have warnings of their own, and a Necromancer's servants (not in enemies.csv) don't glow.
local WARN_STUDS = 70
local WARN = Color3.fromRGB(255, 120, 60)
local function warn(a: Actor, seconds: number?)
	local h = a.warning
	if not seconds then
		if h then
			h.Enabled = false
		end
		return
	end
	local row = Db.enemies[(a.model:GetAttribute("Monster") :: string?) or ""]
	local cam = workspace.CurrentCamera
	if not row or row.tier == "boss" or not cam then
		return
	elseif (a.model:GetPivot().Position - cam.CFrame.Position).Magnitude > WARN_STUDS then
		return
	end
	if not h then
		local new = Instance.new("Highlight")
		new.Name = "Warning"
		new.FillColor, new.OutlineColor = WARN, WARN
		new.DepthMode = Enum.HighlightDepthMode.Occluded
		new.Parent = a.model
		a.warning, h = new, new
	end
	local glow = h :: Highlight
	glow.FillTransparency, glow.OutlineTransparency, glow.Enabled = 1, 0.8, true
	TweenService:Create(
		glow,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ FillTransparency = 0.45, OutlineTransparency = 0 }
	):Play()
end

local function onPhase(a: Actor, phase: string)
	local m = a.model
	local kind = m:GetAttribute("AttackKind")
	local root = m:FindFirstChild("HumanoidRootPart")
	local windup = ((m:GetAttribute("WindupMs") :: number?) or 500) / 1000
	if a.monster then
		warn(a, if phase == "windup" then windup else nil)
	end
	if phase == "windup" and a.voice and root then
		Audio.play(a.voice .. "_attack", root) -- the warning you can hear
		a.nextIdle = os.clock() + 6 + math.random() * 8
	end
	-- Player characters are predicted under Server Authority, where tracks played outside the
	-- simulation don't run, so players' swings are posed in code (WeaponVisuals) instead.
	if
		phase == "windup"
		and (m:GetAttribute("Monster") == "en_bonewright" or m:GetAttribute("Monster") == "en_goblin_archer")
	then
		return -- draws its bow (WeaponVisuals), no slash
	elseif phase == "windup" and m:GetAttribute("Boss") then
		return -- strikes with its whole body (WeaponVisuals)
	elseif phase == "windup" and a.monster and not a.posed then
		local slash = track(a, "slash")
		if slash then
			-- fit the 0.5 s slash to this blow's wind-up, so the arm lands when the hit does: a troll's takes twice as
			-- long as a goblin's
			slash.Priority = Enum.AnimationPriority.Action
			slash:Play(0.05, 1, 0.5 / math.max(0.2, windup * 0.9))
		end
	elseif phase == "active" and root then
		local weapon = (m:GetAttribute("WeaponTemplate") :: string?) or ""
		local archer = m:GetAttribute("Monster") == "en_bonewright"
			or m:GetAttribute("Monster") == "en_goblin_archer"
		if archer or string.find(weapon, "bow", 1, true) then
			Audio.play("bow_shot", root)
		else
			Audio.play(if kind == "heavy" and not a.monster then "swing_heavy" else "swing_light", root)
		end
	end
end

function Feel.start()
	local function watch(p: Player)
		p.CharacterAdded:Connect(add)
		if p.Character then
			task.spawn(add, p.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	local function maybeMonster(inst: Instance)
		if inst:IsA("Model") and inst:GetAttribute("Monster") then
			task.spawn(add, inst)
		end
	end
	workspace.ChildAdded:Connect(maybeMonster)
	for _, inst in workspace:GetChildren() do
		maybeMonster(inst)
	end

	local lastContact: { [Instance]: number } = {}
	Net.get("CombatFeedback").OnClientEvent:Connect(function(kind: string, _damage: number, target: Instance?)
		local root = target and target:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local a = actors[target :: Model]
		if a and a.voice then
			local now = os.clock()
			if kind == "killed" then
				Audio.at(a.voice .. "_death", (root :: BasePart).Position) -- the body may be gone before it ends
				a.nextIdle = math.huge
			elseif kind == "hit" and now >= a.nextHurt then
				a.nextHurt = now + 0.6
				Audio.play(a.voice .. "_hurt", root)
			end
		end
		if kind == "contact" then
			-- the blade met a player; the result is judged a moment later (lag comp hold)
			lastContact[target :: Instance] = os.clock()
			Audio.play(bodyOf(target :: Instance), root)
		elseif kind == "hit" or kind == "killed" then
			local t = lastContact[target :: Instance]
			lastContact[target :: Instance] = nil
			if not (t and os.clock() - t < 0.4) then
				Audio.play(bodyOf(target :: Instance), root)
			end
		elseif kind == "blocked" or kind == "guard_broken" then
			Audio.play("block", root)
		elseif kind == "parried" then
			-- a perfect block rings: the parry clang plus a low, slowed block for weight
			Audio.play("perfect_block", root)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for m, a in actors do
			local phase = (m:GetAttribute("CombatPhase") :: string?) or "idle"
			if phase ~= a.lastPhase then
				a.lastPhase = phase
				onPhase(a, phase)
			end
			local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local v = root.AssemblyLinearVelocity
				local speed = Vector3.new(v.X, 0, v.Z).Magnitude
				if a.monster and not a.posed then
					local walk = track(a, "zombieWalk")
					if walk then
						if speed > 1 and not walk.IsPlaying then
							walk.Looped = true
							walk:Play(0.2)
						elseif speed <= 1 and walk.IsPlaying then
							walk:Stop(0.3)
						end
						if walk.IsPlaying then
							walk:AdjustSpeed(math.clamp(speed / 6, 0.5, 1.6))
						end
					end
				end
				if a.voice and now >= a.nextIdle then
					a.nextIdle = now + 7 + math.random() * 9
					local cam = (workspace.CurrentCamera :: Camera).CFrame.Position
					if phase == "idle" and (root.Position - cam).Magnitude < IDLE_STUDS then
						Audio.play(a.voice .. "_idle", root)
					end
				end
				-- footsteps: heavier armour is louder; faster is more frequent
				local due = if a.posed then MonsterMotion.landed(m) else now >= a.nextStep
				if speed > 2 and due then
					a.nextStep = now + math.clamp(5 / speed, 0.28, 0.6)
					local noise = (m:GetAttribute("ArmorNoise") :: number?) or 0
					-- heard as far as the same noise rule the monsters use, times player hearing
					local radius = Hollowed.footstepRadius(Db.ai, noise, speed > 20)
						* (Db.ai.player_hearing_mult or 2)
						* Config.StudsPerMetre
					local cam = (workspace.CurrentCamera :: Camera).CFrame.Position
					if (root.Position - cam).Magnitude <= radius then
						Audio.play(ground(m, root), root, 1 + noise * 0.16)
						if noise > 0 then
							Audio.play("step_armour", root, math.min(noise * 0.3, 1.5))
						end
					end
				end
			end
		end
	end)
end

return Feel
