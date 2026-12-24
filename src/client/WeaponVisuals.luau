--!strict
-- Swing presentation for every character, driven by the server's combat attributes
-- (CombatPhase, SwingDir, Blocking, WeaponTemplate). Cosmetic only: hits are decided on the server.
-- Until real animations exist, the body is posed in code: the torso twists into the wind-up, the
-- right arm raises, and the weapon sweeps through the strike with a trail.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemModels = require(Shared.ItemModels)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local SwingTiming = require(script.Parent:WaitForChild("SwingTiming"))

local WeaponVisuals = {}

type Rig = {
	character: Model,
	hand: BasePart,
	grip: Weld?,
	weapon: Model?,
	weaponId: string?,
	trail: Trail?,
	waist: Joint?,
	shoulder: Joint?,
	lastPhase: string,
	flinchAt: number?, -- when this character was last hit, for a short recoil
}

local rigs: { [Model]: Rig } = {}

-- A joint we pose: Motor6D or AnimationConstraint. The eased pose is computed each frame and written
-- to the joint's Transform inside the simulation step, the only place it sticks on predicted
-- (Server Authority) characters. Idle poses leave the joint to the normal animations.
type Joint = { inst: any, current: CFrame, active: boolean, extra: CFrame }

local function joint(inst: Instance?): Joint?
	if inst and (inst:IsA("Motor6D") or inst:IsA("AnimationConstraint")) then
		return { inst = inst, current = CFrame.new(), active = false, extra = CFrame.identity }
	end
	return nil
end

local function applyJoints()
	for _, rig in rigs do
		for _, j in { rig.waist, rig.shoulder } do
			if j and j.active then
				pcall(function()
					j.inst.Transform = j.current * j.extra
				end)
			end
		end
	end
end
local A = CFrame.Angles
local rad = math.rad

-- Weapon pose relative to the hand (the weapon's +Y is its blade direction).
local GRIP = {
	idle = CFrame.new(0, -0.3, -0.2) * A(rad(-60), 0, 0),
	block = CFrame.new(0, 0, -0.4) * A(rad(-10), 0, rad(80)),
	windup_left = CFrame.new(0, 0, 0) * A(rad(20), 0, rad(-70)),
	windup_right = CFrame.new(0, 0, 0) * A(rad(20), 0, rad(70)),
	windup_overhead = CFrame.new(0, 0, 0) * A(rad(-150), 0, 0),
	active_left = CFrame.new(0, 0, -0.3) * A(rad(-180), 0, 0),
	active_right = CFrame.new(0, 0, -0.3) * A(rad(-180), 0, 0),
	active_overhead = CFrame.new(0, 0, -0.3) * A(rad(-160), 0, 0),
	recovery = CFrame.new(0, -0.2, -0.2) * A(rad(-140), 0, 0),
	stagger = CFrame.new(0, -0.4, 0.2) * A(rad(-140), 0, 0),
}

-- Torso twist (waist) and arm raise (shoulder) per pose.
local BODY = {
	idle = { A(0, 0, 0), A(0, 0, 0) },
	block = { A(0, rad(20), 0), A(rad(70), 0, rad(-30)) },
	windup_left = { A(0, rad(-45), 0), A(rad(100), 0, rad(30)) },
	windup_right = { A(0, rad(40), 0), A(rad(100), 0, rad(-40)) },
	windup_overhead = { A(rad(10), 0, 0), A(rad(170), 0, 0) },
	active_left = { A(0, rad(40), 0), A(rad(80), 0, rad(-50)) },
	active_right = { A(0, rad(-40), 0), A(rad(80), 0, rad(50)) },
	active_overhead = { A(rad(-20), 0, 0), A(rad(60), 0, 0) },
	recovery = { A(0, 0, 0), A(rad(30), 0, 0) },
	stagger = { A(rad(-15), rad(10), 0), A(rad(-20), 0, 0) },
}

-- How quickly each pose is reached (higher = snappier). Strikes snap, wind-ups ease in.
local SPEED = { windup = 8, active = 30, recovery = 10, stagger = 20, idle = 10, block = 18 }

local function poseKey(m: Model): (string, string)
	local phase = m:GetAttribute("CombatPhase") or "idle"
	local dir = m:GetAttribute("SwingDir") or "left"
	if m:GetAttribute("Blocking") then
		return "block", "block"
	elseif (phase == "windup" or phase == "active") and m:GetAttribute("Monster") then
		return "idle", phase -- monsters use the slash animation (Feel.luau); don't fight it
	elseif phase == "windup" or phase == "active" then
		local key = phase .. "_" .. dir
		return if GRIP[key] then key else phase, phase
	end
	return if GRIP[phase] then phase else "idle", phase
end

local function equipWeapon(rig: Rig, templateId: string?)
	if rig.weaponId == templateId and rig.weapon then
		return
	end
	if rig.weapon then
		rig.weapon:Destroy()
	end
	rig.weapon, rig.grip, rig.trail, rig.weaponId = nil, nil, nil, templateId
	local t = templateId and Db.items.templates[templateId]
	if not t then
		return
	end
	local model = ItemModels.build(t)
	local main = model.PrimaryPart :: BasePart
	-- Rigid Welds (not WeldConstraints, which keep stale offsets when the grip moves the handle
	-- before the model is in the world). Remove any constraints the asset brought with it.
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part ~= main then
				local w = Instance.new("Weld")
				w.Part0, w.Part1 = main, part
				w.C0 = main.CFrame:ToObjectSpace(part.CFrame)
				w.Parent = part
			end
			part.Anchored = false
		end
	end
	local grip = Instance.new("Weld")
	grip.Part0, grip.Part1 = rig.hand, main
	grip.C0 = GRIP.idle
	grip.C1 = main.PivotOffset -- asset models orient themselves with the pivot, not the part frame
	grip.Parent = main
	-- trail along the blade, shown only during strikes
	local _, size = model:GetBoundingBox()
	local a0 = Instance.new("Attachment")
	a0.CFrame = main.PivotOffset * CFrame.new(0, size.Y * 0.35, 0)
	a0.Parent = main
	local a1 = Instance.new("Attachment")
	a1.CFrame = main.PivotOffset * CFrame.new(0, size.Y * 0.95, 0)
	a1.Parent = main
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.12
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 240, 220))
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.LightEmission = 0.4
	trail.Enabled = false
	trail.Parent = main
	model.Name = "HeldWeapon"
	model.Parent = rig.character
	rig.weapon, rig.grip, rig.trail = model, grip, trail
end

local function attach(character: Model)
	local hand = character:WaitForChild("RightHand", 5) or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local upper = character:FindFirstChild("UpperTorso")
	local arm = character:FindFirstChild("RightUpperArm")
	local waist = joint(upper and upper:FindFirstChild("Waist"))
	local shoulder = joint(arm and arm:FindFirstChild("RightShoulder"))
	local rig: Rig = {
		character = character,
		hand = hand,
		grip = nil,
		weapon = nil,
		weaponId = nil,
		trail = nil,
		waist = waist,
		shoulder = shoulder,
		lastPhase = "idle",
	}
	rigs[character] = rig
	local monster = character:GetAttribute("Monster")
	equipWeapon(
		rig,
		character:GetAttribute("WeaponTemplate") or (if monster then nil else "wpn_arming_sword")
	)
	character:GetAttributeChangedSignal("WeaponTemplate"):Connect(function()
		equipWeapon(rig, character:GetAttribute("WeaponTemplate"))
	end)
	character.Destroying:Connect(function()
		rigs[character] = nil
	end)
	character:GetAttributeChangedSignal("Hidden"):Connect(function()
		if character:GetAttribute("Hidden") and rig.weapon then
			rig.weapon:Destroy()
			rig.weapon, rig.grip, rig.trail = nil, nil, nil
		end
	end)
end

function WeaponVisuals.start()
	Net.get("CombatFeedback").OnClientEvent:Connect(function(kind: string, _damage: number, target: Instance?)
		local rig = target and rigs[target :: any]
		if rig and (kind == "hit" or kind == "killed" or kind == "guard_broken") then
			rig.flinchAt = os.clock()
		end
	end)
	local function watch(p: Player)
		p.CharacterAdded:Connect(attach)
		if p.Character then
			task.spawn(attach, p.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	local function monster(inst: Instance)
		if inst:IsA("Model") and inst:GetAttribute("Monster") then
			task.spawn(attach, inst)
		end
	end
	workspace.ChildAdded:Connect(monster)
	for _, inst in workspace:GetChildren() do
		monster(inst)
	end
	-- In first person Roblox hides the whole character, held weapon included; ViewModel.luau draws
	-- the arm and weapon in front of the camera instead.
	RunService:BindToRenderStep("LewterWeapon", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local now = os.clock()
		for m, rig in rigs do
			local key, phase = poseKey(m)
			local alpha = math.min(1, dt * (SPEED[phase] or 10))
			local grip, body = GRIP[key], BODY[key] or BODY.idle
			-- the strike sweeps along an arc from the wind-up to the follow-through over the active
			-- window, instead of snapping to one pose
			local _, _, progress = SwingTiming.progress(m)
			if phase == "active" and not m:GetAttribute("Monster") then
				local from = string.gsub(key, "^active", "windup")
				if GRIP[from] then
					local t = SwingTiming.easeOut(progress)
					grip = GRIP[from]:Lerp(GRIP[key], t)
					local b0 = BODY[from]
					body = { b0[1]:Lerp(body[1], t), b0[2]:Lerp(body[2], t) }
					alpha = 1
				end
			end
			if rig.grip then
				rig.grip.C0 = rig.grip.C0:Lerp(grip, alpha)
			end
			-- recoil when hit: the torso snaps back and recovers over a quarter second
			local flinch = rig.flinchAt and math.max(0, 1 - (now - rig.flinchAt) / 0.25) or 0
			for i, j in { rig.waist, rig.shoulder } do
				if j then
					j.current = j.current:Lerp(body[i], alpha)
					-- hand the joint back to animations once the pose has eased out to idle
					local _, angle = j.current:ToAxisAngle()
					j.active = flinch > 0 or not (key == "idle" and math.abs(angle) < 0.02)
				end
			end
			if rig.waist then
				rig.waist.extra = if flinch > 0
					then A(rad(-18) * flinch, rad(8) * flinch, 0)
					else CFrame.identity
			end
			if rig.trail then
				rig.trail.Enabled = phase == "active"
			end
		end
	end)
end

-- Joint poses must be written inside the simulation step (see Joint above).
local function bindJoints()
	local ok = pcall(function()
		(RunService :: any):BindToSimulation(function()
			applyJoints()
		end)
	end)
	if not ok then
		RunService.PreSimulation:Connect(applyJoints)
	end
end

local startVisuals = WeaponVisuals.start
function WeaponVisuals.start()
	startVisuals()
	bindJoints()
end

WeaponVisuals.attach = attach

return WeaponVisuals
