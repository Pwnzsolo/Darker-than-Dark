--!strict
-- First-person view model: a forearm, hand and the equipped weapon drawn in front of the camera,
-- posed in camera space from the same combat attributes as the third-person swing
-- (CombatPhase, SwingDir, Blocking). The real arm and held weapon stay hidden in first person, as
-- Roblox hides the whole character there. Cosmetic only; never parented under the character, so
-- it can't touch hits or physics.
--
-- "left" swings wind up on the right and sweep leftwards; "right" swings the opposite.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemModels = require(Shared.ItemModels)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local SwingTiming = require(script.Parent:WaitForChild("SwingTiming"))
local Moves = require(script.Parent:WaitForChild("Moves"))

local ViewModel = {}

local A = CFrame.Angles
local rad = math.rad

-- Weapon scale in view (the view model sits about 2 studs from the eye).
local SCALE = 0.55
-- Where the forearm ends, below and right of the screen, in camera space.
local ELBOW = Vector3.new(1.9, -2.5, -1.1)

-- Grip pose in camera space: X right, Y up, -Z forward. The weapon's +Y is its blade direction.
local POSE: { [string]: CFrame } = {
	idle = CFrame.new(1.05, -1.05, -2.2) * A(rad(-35), 0, rad(15)),
	block = CFrame.new(0.55, -0.45, -2.1) * A(rad(-10), 0, rad(80)),
	windup_left = CFrame.new(1.7, -0.25, -1.5) * A(rad(-20), 0, rad(-60)),
	active_left = CFrame.new(-1.3, -0.95, -2.0) * A(rad(-70), 0, rad(70)),
	windup_right = CFrame.new(-1.5, -0.25, -1.5) * A(rad(-20), 0, rad(60)),
	active_right = CFrame.new(1.3, -0.95, -2.0) * A(rad(-70), 0, rad(-70)),
	windup_overhead = CFrame.new(0.95, 0.05, -2.3) * A(rad(14), 0, rad(12)),
	active_overhead = CFrame.new(0.4, -0.8, -2) * A(rad(-72), 0, rad(12)),
	windup_cleave = CFrame.new(2.1, 0.05, -1.2) * A(rad(-10), 0, rad(-80)),
	active_cleave = CFrame.new(-1.9, -0.9, -1.8) * A(rad(-80), 0, rad(85)),
	windup_crush = CFrame.new(0.7, 0.55, -2.0) * A(rad(40), 0, rad(6)),
	active_crush = CFrame.new(0.15, -1.35, -2.1) * A(rad(-100), 0, rad(4)),
	windup_stab = CFrame.new(1.5, -0.95, -1.3) * A(rad(-80), 0, rad(4)),
	active_stab = CFrame.new(0.25, -0.55, -3.0) * A(rad(-86), 0, rad(2)),
	windup_cast = CFrame.new(1.2, -0.2, -1.6) * A(rad(10), 0, rad(-14)),
	active_cast = CFrame.new(0.5, -0.65, -2.7) * A(rad(-62), 0, rad(6)),
	windup_raise = CFrame.new(0.9, -1.5, -1.9) * A(rad(-15), 0, rad(10)),
	active_raise = CFrame.new(0.7, 0.1, -2.3) * A(rad(6), 0, rad(6)),
	windup_shove = CFrame.new(0.9, -1.2, -1.4) * A(rad(-10), 0, rad(35)),
	active_shove = CFrame.new(0.35, -0.7, -2.8) * A(rad(-20), 0, rad(55)),
	-- bows: in the left hand, the string towards the eye
	bow_idle = CFrame.new(-0.95, -1.15, -2.2) * A(0, 0, rad(24)) * A(0, rad(90), 0),
	bow_draw = CFrame.new(-0.3, -0.4, -2.0) * A(0, 0, rad(-8)) * A(0, rad(90), 0),
	brace = CFrame.new(0.1, -0.75, -1.8) * A(rad(-5), 0, rad(72)),
	charge = CFrame.new(0.35, -0.65, -1.9) * A(rad(-15), 0, rad(65)),
	recovery = CFrame.new(0.9, -1.3, -2.0) * A(rad(-60), 0, rad(20)),
	stagger = CFrame.new(1.25, -1, -2.1) * A(rad(-25), 0, rad(-50)),
}
local SPEED: { [string]: number } =
	{ windup = 9, active = 28, recovery = 9, stagger = 18, idle = 9, block = 16 }

local SHOOTS: { [string]: string } =
	{ bow = "bow", bow_heavy = "bow", crossbow = "cast", staff = "cast", focus = "cast" }

local function shoots(m: Model): string?
	local id = m:GetAttribute("WeaponTemplate") :: string?
	local t = id and Db.items.templates[id]
	return t and SHOOTS[t.family]
end

local function poseKey(m: Model): (string, string)
	local move, moving = Moves.current(m)
	local how = shoots(m)
	if how == "bow" then
		local drawn = m:GetAttribute("Drawing")
			or m:GetAttribute("Casting") ~= nil
			or m:GetAttribute("CombatPhase") == "windup"
			or m:GetAttribute("CombatPhase") == "active"
		return if drawn then "bow_draw" else "bow_idle", "idle"
	end
	if move and POSE[move] then
		return move, moving
	elseif m:GetAttribute("Charging") then
		return "charge", "block"
	elseif m:GetAttribute("Bracing") then
		return "brace", "block"
	end
	local phase = (m:GetAttribute("CombatPhase") :: string?) or "idle"
	local dir = (m:GetAttribute("SwingDir") :: string?) or "left"
	if m:GetAttribute("Blocking") then
		return "block", "block"
	elseif phase == "windup" or phase == "active" then
		local key = phase .. "_" .. (how or dir)
		return if POSE[key] then key else "idle", phase
	end
	return if POSE[phase] then phase else "idle", phase
end

type State = {
	root: Model,
	weapon: Model?,
	weaponId: string?,
	arm: Part,
	hand: Part,
	trail: Trail?,
	pose: CFrame,
}

local state: State? = nil
-- Hit-stop: on contact the blade pauses part-way through its arc, then catches up so the sweep
-- still ends with the active window. The server often reports a hit on the first frame of the
-- strike, so the pause waits until the blade has swept into view.
local HIT_STOP = 0.06 -- seconds
local HIT_STOP_AT = 0.25 -- share of the active window swept before the pause can start
local SHAKE = 0.03 -- radians at full strength; noise brings the peak to roughly one degree
local hitAt = 0 -- when a blow landed that hasn't paused the blade yet (0 = none)
local stopUntil = 0
local sweep = 0 -- progress of the drawn sweep
local lastProgress = 0 -- progress of the real active window last frame
local wasActive = false
local stopped = false -- one pause per swing
local shake = 0

local function bare(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
end

local function destroy()
	if state then
		state.root:Destroy()
		state = nil
	end
end

local function build(character: Model, templateId: string?): State
	local root = Instance.new("Model")
	root.Name = "LewterViewModel"
	local function limbColor(name: string, fallback: Color3): Color3
		local p = character:FindFirstChild(name)
		return if p and p:IsA("BasePart") then p.Color else fallback
	end
	local arm = Instance.new("Part")
	arm.Name = "Forearm"
	arm.Size = Vector3.new(0.36, 0.36, 1)
	arm.Color = limbColor("RightLowerArm", Color3.fromRGB(60, 52, 46))
	arm.Material = Enum.Material.Fabric
	bare(arm)
	arm.Parent = root
	local hand = Instance.new("Part")
	hand.Name = "Hand"
	hand.Shape = Enum.PartType.Ball
	hand.Size = Vector3.new(0.42, 0.42, 0.42)
	hand.Color = limbColor("RightHand", Color3.fromRGB(204, 160, 130))
	hand.Material = Enum.Material.SmoothPlastic
	bare(hand)
	hand.Parent = root
	local s: State = { root = root, arm = arm, hand = hand, pose = POSE.idle }
	local t = templateId and Db.items.templates[templateId]
	if t then
		local weapon = ItemModels.build(t)
		for _, d in weapon:GetDescendants() do
			if d:IsA("BasePart") then
				bare(d)
			elseif d:IsA("WeldConstraint") or d:IsA("Weld") then
				d:Destroy()
			end
		end
		weapon:ScaleTo(SCALE)
		local main = weapon.PrimaryPart
		if main then
			local _, size = weapon:GetBoundingBox()
			local a0 = Instance.new("Attachment")
			a0.CFrame = main.PivotOffset * CFrame.new(0, size.Y * 0.35, 0)
			a0.Parent = main
			local a1 = Instance.new("Attachment")
			a1.CFrame = main.PivotOffset * CFrame.new(0, size.Y * 0.95, 0)
			a1.Parent = main
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Lifetime = 0.1
			trail.Color = ColorSequence.new(Color3.fromRGB(255, 240, 220))
			trail.Transparency = NumberSequence.new(0.75, 1)
			trail.LightEmission = 0.4
			trail.Enabled = false
			trail.Parent = main
			s.trail = trail
		end
		weapon.Parent = root
		s.weapon = weapon
	end
	s.weaponId = templateId
	root.Parent = workspace.CurrentCamera
	return s
end

-- Shake the view: 0.4 is a landed blow, 1 a blow taken, 2 and up the floor breaking (client/Impact).
function ViewModel.kick(amount: number)
	shake = math.max(shake, amount)
end

function ViewModel.start()
	local player = Players.LocalPlayer
	-- impact feel: a short shake when you land a blow or take one, and a hit-stop on your swing
	Net.get("CombatFeedback").OnClientEvent
		:Connect(function(kind: string, _damage: number, target: Instance?, attacker: Instance?)
			local me = player.Character
			if not me then
				return
			end
			local now = os.clock()
			if
				attacker == me
				and (kind == "contact" or kind == "hit" or kind == "killed" or kind == "blocked")
			then
				hitAt = now
				shake = math.max(shake, 0.4)
			elseif
				(target == me and (kind == "hit" or kind == "killed" or kind == "guard_broken"))
				or (attacker == me and kind == "parried")
			then
				shake = 1
			elseif target == me and kind == "parried" then
				hitAt = now -- hit-stop on the perfect block too
				shake = math.max(shake, 0.9)
			elseif target == me and kind == "blocked" then
				shake = math.max(shake, 0.5)
			end
		end)
	-- camera shake runs in every view, after the camera has updated
	RunService:BindToRenderStep("LewterShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if shake > 0.01 then
			local t = os.clock() * 40
			local a = shake * SHAKE
			local cam = workspace.CurrentCamera :: Camera
			cam.CFrame = cam.CFrame
				* CFrame.Angles(math.noise(t, 1) * a, math.noise(t, 2) * a, math.noise(t, 3) * a)
			shake = math.max(0, shake - dt * 5)
		end
	end)
	local bobTime = 0
	RunService:BindToRenderStep("LewterViewModel", Enum.RenderPriority.Camera.Value + 3, function(dt)
		local character = player.Character
		local head = character and character:FindFirstChild("Head") :: BasePart?
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		local firstPerson = head ~= nil and head.LocalTransparencyModifier > 0.9
		if
			not (
				character
				and hum
				and firstPerson
				and hum.Health > 0
				and not character:GetAttribute("Hidden")
			)
		then
			destroy()
			return
		end
		local templateId = character:GetAttribute("WeaponTemplate") :: string?
		if not state or state.weaponId ~= templateId then
			destroy()
			state = build(character, templateId)
		end
		local s = state :: State
		local key, phase = poseKey(character)
		local now = os.clock()
		local _, _, progress = SwingTiming.progress(character)
		local move, _, moved = Moves.current(character)
		if phase == "active" and move then
			local from = string.gsub(key, "^active", "windup")
			s.pose = POSE[from]:Lerp(POSE[key], SwingTiming.easeOut(moved)) -- hit-stop is in Moves
		elseif phase == "active" then
			-- sweep along the arc from the wind-up; freeze briefly on contact (hit-stop)
			local from = string.gsub(key, "^active", "windup")
			if POSE[from] then
				if not wasActive then
					sweep, lastProgress, stopUntil, stopped = 0, 0, 0, false
				end
				if now >= stopUntil then
					if progress >= 1 or lastProgress >= 1 then
						sweep = 1
					else
						sweep += (progress - lastProgress) * (1 - sweep) / (1 - lastProgress)
					end
					if not stopped and now - hitAt < 0.25 and sweep >= HIT_STOP_AT and sweep < 1 then
						stopUntil, stopped, hitAt = now + HIT_STOP, true, 0
					end
				end
				lastProgress = progress
				s.pose = POSE[from]:Lerp(POSE[key], SwingTiming.easeOut(sweep))
			else
				s.pose = s.pose:Lerp(POSE[key], math.min(1, dt * (SPEED[phase] or 9)))
			end
		else
			s.pose = s.pose:Lerp(POSE[key], math.min(1, dt * (SPEED[phase] or 9)))
		end
		wasActive = phase == "active" and move == nil
		-- walk bob, stronger when moving fast
		local speed = (hum.MoveDirection.Magnitude > 0.1 and hum.FloorMaterial ~= Enum.Material.Air) and 1
			or 0
		bobTime += dt * (6 + 4 * speed)
		local bob =
			CFrame.new(math.sin(bobTime) * 0.04 * speed, math.abs(math.cos(bobTime)) * 0.05 * speed, 0)
		local cam = (workspace.CurrentCamera :: Camera).CFrame
		local grip = cam * bob * s.pose
		if s.weapon then
			s.weapon:PivotTo(grip)
		end
		s.hand.CFrame = grip
		local left = shoots(character) == "bow"
		local elbow = (cam * bob) * (if left then ELBOW * Vector3.new(-1, 1, 1) else ELBOW)
		local mid = (grip.Position + elbow) / 2
		local len = (grip.Position - elbow).Magnitude
		s.arm.Size = Vector3.new(0.36, 0.36, len)
		s.arm.CFrame = CFrame.lookAt(mid, grip.Position)
		if s.trail then
			s.trail.Enabled = phase == "active" and shoots(character) == nil
		end
	end)
end

return ViewModel
