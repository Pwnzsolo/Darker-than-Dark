--!strict
-- Animations and sounds for every character, driven by the server's combat attributes. Cosmetic.
--   Light attacks play Roblox's R15 sword slash; heavies, blocks and staggers are posed in code
--   (WeaponVisuals). Hollowed use Roblox's zombie idle/walk. Footsteps, swings, hits, blocks, parries.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Sounds = require(Shared.Sounds)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Hollowed = require(Shared.Core.Hollowed)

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
}

local actors: { [Model]: Actor } = {}

local function play(sound: any, at: Instance, speed: number?)
	local s = Instance.new("Sound")
	s.SoundId = sound.id
	s.Volume = sound.volume or 0.6
	s.PlaybackSpeed = speed or (0.95 + math.random() * 0.1)
	s.RollOffMaxDistance = 80
	s.RollOffMinDistance = 6
	s.Parent = at
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
	task.delay(8, function()
		if s.Parent then
			s:Destroy()
		end
	end)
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
	local a: Actor = {
		model = model,
		animator = animator,
		tracks = {},
		lastPhase = "idle",
		nextStep = 0,
		monster = model:GetAttribute("Monster") ~= nil,
	}
	actors[model] = a
	if a.monster then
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

local function onPhase(a: Actor, phase: string)
	local m = a.model
	local kind = m:GetAttribute("AttackKind")
	local root = m:FindFirstChild("HumanoidRootPart")
	-- Player characters are predicted under Server Authority, where tracks played outside the
	-- simulation don't run, so players' swings are posed in code (WeaponVisuals) instead.
	if
		phase == "windup"
		and (m:GetAttribute("Monster") == "en_bonewright" or m:GetAttribute("Monster") == "en_goblin_archer")
	then
		return -- draws its bow (WeaponVisuals), no slash
	elseif phase == "windup" and a.monster then
		local slash = track(a, "slash")
		if slash then
			-- fit the 0.5 s slash into wind-up + strike so the blade lands when the hit does
			slash.Priority = Enum.AnimationPriority.Action
			slash:Play(0.05, 1, 0.5 / 0.45)
		end
	elseif phase == "active" and root then
		play(if kind == "heavy" and not a.monster then Sounds.swingHeavy else Sounds.swingLight, root)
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
		if kind == "contact" then
			-- the blade met a player; the result is judged a moment later (lag comp hold)
			lastContact[target :: Instance] = os.clock()
			play(Sounds.hit, root)
		elseif kind == "hit" or kind == "killed" then
			local t = lastContact[target :: Instance]
			lastContact[target :: Instance] = nil
			if not (t and os.clock() - t < 0.4) then
				play(Sounds.hit, root)
			end
		elseif kind == "blocked" or kind == "guard_broken" then
			play(Sounds.block, root)
		elseif kind == "parried" then
			-- a perfect block rings: the parry clang plus a low, slowed block for weight
			play({ id = Sounds.parry.id, volume = 1 }, root, 1.1)
			play({ id = Sounds.block.id, volume = 0.8 }, root, 0.7)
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
				if a.monster then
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
				-- footsteps: heavier armour is louder; faster is more frequent
				if speed > 2 and now >= a.nextStep then
					a.nextStep = now + math.clamp(5 / speed, 0.28, 0.6)
					local list = Sounds.footsteps
					local noise = (m:GetAttribute("ArmorNoise") :: number?) or 0
					-- heard as far as the same noise rule the monsters use, times player hearing
					local radius = Hollowed.footstepRadius(Db.ai, noise, speed > 20)
						* (Db.ai.player_hearing_mult or 2)
						* Config.StudsPerMetre
					local cam = (workspace.CurrentCamera :: Camera).CFrame.Position
					if (root.Position - cam).Magnitude <= radius then
						play({ id = list[math.random(1, #list)], volume = 0.25 + noise * 0.04 }, root)
					end
				end
			end
		end
	end)
end

return Feel
