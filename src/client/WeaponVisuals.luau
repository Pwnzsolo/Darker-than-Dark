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
local Poses = require(script.Parent:WaitForChild("Poses"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local EmotePoses = require(script.Parent:WaitForChild("EmotePoses"))
local MonsterMotion = require(script.Parent:WaitForChild("MonsterMotion"))

local WeaponVisuals = {}

type Rig = {
	character: Model,
	hand: BasePart,
	grip: Weld?,
	weapon: Model?,
	weaponId: string?,
	trail: Trail?,
	off: Model?,
	offGrip: Weld?,
	offShield: boolean?,
	offLight: string?,
	offId: string?,
	offAt: BasePart?, -- the body part it is on now
	joints: { [string]: Joint }, -- by Poses.JOINTS key
	lastPhase: string,
	flinchAt: number?, -- when this character was last hit, for a short recoil
	slung: boolean?, -- weapon hidden while climbing or during an emote
	emote: { id: string, at: number }?,
	bow: boolean?, -- held in the left hand, always the same way
	fall: number, -- studs the hips drop when the body lies on the floor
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
		for _, j in rig.joints do
			if j.active then
				pcall(function()
					j.inst.Transform = j.current * j.extra
				end)
			end
		end
	end
end
local A = CFrame.Angles
local rad = math.rad

-- Weapon pose relative to the hand (the weapon's +Y is its blade direction). X near 180 lines the
-- blade up with the forearm. These depend on the elbow bends in Poses.luau, so retune them together.
-- The handle runs through the hand, whose part is 0.3 studs thick with the palm downwards.
local IN_PALM = CFrame.new(0, -0.08, -0.05)
local GRIP: { [string]: CFrame } = {
	idle = IN_PALM * A(rad(-60), 0, 0),
	block = IN_PALM * A(rad(-172), rad(3), rad(45)),
	windup_left = IN_PALM * A(rad(178), 0, rad(-23)),
	windup_right = IN_PALM * A(rad(172), rad(-2), rad(32)),
	windup_overhead = IN_PALM * A(rad(-150), 0, 0),
	active_left = IN_PALM * A(rad(-169), rad(-2), rad(-17)),
	active_right = IN_PALM * A(rad(-166), rad(2), rad(16)),
	active_overhead = IN_PALM * A(rad(-160), 0, 0),
	windup_cleave = IN_PALM * A(rad(178), 0, rad(-23)),
	active_cleave = IN_PALM * A(rad(-169), rad(-2), rad(-17)),
	windup_crush = IN_PALM * A(rad(-150), 0, 0),
	active_crush = IN_PALM * A(rad(-150), 0, 0),
	windup_stab = IN_PALM * A(rad(-160), 0, 0),
	active_stab = IN_PALM * A(rad(-172), 0, 0),
	windup_cast = IN_PALM * A(rad(-165), 0, 0),
	active_cast = IN_PALM * A(rad(-160), 0, 0),
	windup_raise = IN_PALM * A(rad(-165), 0, 0),
	active_raise = IN_PALM * A(rad(-172), 0, 0),
	windup_shove = IN_PALM * A(rad(-60), 0, 0),
	active_shove = IN_PALM * A(rad(-60), 0, 0),
	brace = IN_PALM * A(rad(-172), rad(3), rad(45)),
	recovery = IN_PALM * A(rad(-140), 0, 0),
	stagger = IN_PALM * A(rad(-140), 0, 0),
}

-- A bow is held in the left hand, upright once the arm is raised (Poses "draw"), with its string to the archer.
local BOW_GRIP = CFrame.fromMatrix(
	Vector3.new(0, 0.15, 0),
	Vector3.new(0, -1, 0),
	Vector3.new(0, 0, 1),
	Vector3.new(-1, 0, 0)
)
local SHOOTS: { [string]: string } =
	{ bow = "bow", bow_heavy = "bow", crossbow = "cast", staff = "cast", focus = "cast" }

local function shoots(m: Model): string?
	local id = m:GetAttribute("WeaponTemplate") :: string?
	local t = id and Db.items.templates[id]
	return t and SHOOTS[t.family]
end

-- Joints that carry the walk: taken over only by poses that say something about them.
local WALKS = { root = true, rHip = true, rKnee = true, lHip = true, lKnee = true }

-- The emote this character is doing and for how long, if any. It stops on this screen as soon as they walk.
local function emoteOf(rig: Rig, now: number): (string?, number)
	local id = rig.character:GetAttribute("Emote") :: string?
	local hum = rig.character:FindFirstChildOfClass("Humanoid")
	if id == nil or (hum and hum.MoveDirection.Magnitude > 0.1) then
		rig.emote = nil
		return nil, 0
	end
	local on = rig.emote
	if on == nil or on.id ~= id then
		on = { id = id, at = now }
		rig.emote = on
	end
	return id, now - (on :: any).at
end

-- How quickly each pose is reached (higher = snappier). Strikes snap, wind-ups ease in.
local SPEED: { [string]: number } =
	{ windup = 8, active = 30, recovery = 10, stagger = 20, idle = 10, block = 18, down = 16 }

-- What a floor boss's body does (BossService sets Act); its ordinary blows are the big two-handed ones.
local ACTS: { [string]: string } = {
	cast_rush = "boss_ready",
	rush = "boss_dive",
	cast_blink = "boss_ready",
	cast_slam = "windup_crush",
	cast_wave = "windup_crush",
	cast_rain = "windup_raise",
	cast_toss = "windup_cast",
	cast_summon = "active_raise",
	cast_shell = "active_raise",
	cast_mirror = "active_raise",
	cast_ring = "boss_roar",
	cast_beam = "boss_roar",
	beam = "boss_roar",
	mirror = "boss_bow",
	exposed = "boss_slump",
}
local BLOWS: { [string]: string } =
	{ en_countess = "cleave", en_troll_king = "crush", en_archfiend = "crush" }

local function bossPose(m: Model, phase: string): (string?, string)
	local id = (m:GetAttribute("Monster") :: string?) or ""
	if id == "en_mirror" then
		return "boss_bow", "idle"
	end
	local blow = BLOWS[id]
	if blow == nil then
		return nil, phase
	end
	local act = ACTS[(m:GetAttribute("Act") :: string?) or ""]
	if act then
		return act, if act == "windup_crush" or act == "boss_ready" then "windup" else "block"
	elseif phase == "windup" or phase == "active" then
		return phase .. "_" .. blow, phase
	end
	return nil, phase
end

local function poseKey(m: Model): (string, string)
	local phase = (m:GetAttribute("CombatPhase") :: string?) or "idle"
	local dir = (m:GetAttribute("SwingDir") :: string?) or "left"
	local move, moving = Moves.current(m)
	if m:GetAttribute("Monster") then
		local pose, speed = bossPose(m, phase)
		if pose then
			return pose, speed
		end
	end
	if m:GetAttribute("Climbing") then
		return "climb", "idle"
	elseif m:GetAttribute("Downed") then
		return "downed", "down"
	elseif m:GetAttribute("Casting") == "rng_pinning_shot" then
		return "draw", "recovery"
	elseif move and GRIP[move] then
		return move, moving
	elseif m:GetAttribute("Charging") then
		return "charge", "block"
	elseif m:GetAttribute("Bracing") then
		return "brace", "block"
	elseif m:GetAttribute("Rolling") then
		return "roll", "active"
	elseif m:GetAttribute("Blocking") then
		return "block", "block"
	elseif
		(phase == "windup" or phase == "active")
		and (m:GetAttribute("Monster") == "en_bonewright" or m:GetAttribute("Monster") == "en_goblin_archer")
	then
		return "draw", phase
	elseif (phase == "windup" or phase == "active") and m:GetAttribute("Monster") then
		return "idle", phase -- monsters use the slash animation (Feel.luau); don't fight it
	elseif shoots(m) == "bow" and (m:GetAttribute("Drawing") or phase == "windup" or phase == "active") then
		return "draw", "recovery"
	elseif phase == "windup" or phase == "active" then
		local key = phase .. "_" .. (shoots(m) or dir)
		return if GRIP[key] then key else phase, phase
	end
	return if GRIP[phase] then phase else "idle", phase
end

-- Join the parts of an item to its main part, ready to be welded to a body.
local function join(model: Model): BasePart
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
	return main
end

-- What the other hand carries: a shield on the forearm or a book in the hand, or on the back while both hands are needed.
local function equipOffhand(rig: Rig, templateId: string?)
	if rig.off and rig.offId == templateId then
		return
	elseif rig.off then
		rig.off:Destroy()
	end
	rig.off, rig.offGrip, rig.offId = nil, nil, templateId
	local t = templateId and Db.items.templates[templateId]
	local torso = rig.character:FindFirstChild("UpperTorso")
	if not (t and torso) then
		return
	end
	local model = ItemModels.build(t)
	model:ScaleTo(if ItemModels.isShield(t) then 0.7 else 0.8)
	local main = join(model)
	local w = Instance.new("Weld")
	w.Part1, w.C1 = main, main.PivotOffset
	w.Parent = main
	model.Name = "HeldOffhand"
	rig.off, rig.offGrip, rig.offShield = model, w, ItemModels.isShield(t)
	rig.offLight = if t.family == "light" then templateId else nil
	rig.offAt = nil
end

local TWO_HANDS = { sword_2h = true, mace_2h = true, staff = true, bow = true, bow_heavy = true }
local RAISED = { block = true, brace = true, charge = true, windup_shove = true, active_shove = true }

-- Each frame: where the off-hand item is, and how far a shield is turned to the front.
local function carry(rig: Rig, key: string, busy: boolean, alpha: number)
	local model, w = rig.off, rig.offGrip
	if not (model and w) then
		return
	end
	local c = rig.character
	local t = rig.weaponId and Db.items.templates[rig.weaponId]
	local back = busy or (t ~= nil and TWO_HANDS[t.family] == true)
	if back and rig.offLight then -- nobody carries a flame on their back
		model.Parent, rig.offAt = nil, nil
		return
	end
	local part =
		c:FindFirstChild(if back then "UpperTorso" elseif rig.offShield then "LeftLowerArm" else "LeftHand")
	local root = c:FindFirstChild("HumanoidRootPart")
	if not (part and part:IsA("BasePart") and root and root:IsA("BasePart")) then
		return
	end
	local goal: CFrame
	if back then
		goal = CFrame.new(0, 0, part.Size.Z / 2 + 0.2) * A(0, math.pi, rad(12))
	elseif rig.offLight then -- upright, however the arm hangs
		local hand = part.CFrame * Vector3.new(0, -0.1, 0)
		local lean = if rig.offLight == "use_lantern" then CFrame.identity else A(rad(-25), 0, rad(8))
		goal = part.CFrame:ToObjectSpace(root.CFrame.Rotation * lean + hand)
	elseif not rig.offShield then
		goal = CFrame.new(0, -0.1, -0.1) * A(rad(-70), 0, 0)
	elseif RAISED[key] then -- faces where the character faces, however the arm is bent
		local at = part.CFrame * Vector3.new(0, -part.Size.Y / 2, 0) + root.CFrame.LookVector * 0.45
		-- its rim stays under the chin
		local _, size = model:GetBoundingBox()
		at = Vector3.new(at.X, math.min(at.Y, root.Position.Y + 1 - size.Y / 2), at.Z)
		goal = part.CFrame:ToObjectSpace(root.CFrame.Rotation + at)
	else
		goal = CFrame.new(-part.Size.X / 2 - 0.12, -0.1, 0) * A(0, rad(90), 0)
	end
	if rig.offAt ~= part then
		rig.offAt, w.Part0, w.C0 = part, part, goal
		model.Parent = c
	else
		w.C0 = w.C0:Lerp(goal, alpha)
	end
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
	local main = join(model)
	local grip = Instance.new("Weld")
	local left = rig.character:FindFirstChild("LeftHand")
	rig.bow = SHOOTS[t.family] == "bow" and left ~= nil
	grip.Part0, grip.Part1 = if rig.bow then left :: BasePart else rig.hand, main
	grip.C0 = if rig.bow then BOW_GRIP else GRIP.idle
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
	trail.Transparency = NumberSequence.new(0.75, 1)
	trail.LightEmission = 0.4
	trail.Enabled = false
	trail.Parent = main
	model.Name = "HeldWeapon"
	model.Parent = rig.character
	rig.weapon, rig.grip, rig.trail, rig.slung = model, grip, trail, nil
end

local function attach(character: Model)
	local hand = character:WaitForChild("RightHand", 5) or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local joints: { [string]: Joint } = {}
	for _, spec in Poses.JOINTS do
		local part = character:FindFirstChild(spec.part)
		local j = joint(part and part:FindFirstChild(spec.name))
		if j then
			joints[spec.key] = j
		end
	end
	local rig: Rig = {
		character = character,
		hand = hand,
		grip = nil,
		weapon = nil,
		weaponId = nil,
		trail = nil,
		joints = joints,
		lastPhase = "idle",
		fall = 0,
	}
	local root, hips = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("LowerTorso")
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum and root and root:IsA("BasePart") and hips and hips:IsA("BasePart") then
		-- how high the hips stand, less half a body's thickness
		local up = root.CFrame:PointToObjectSpace(hips.Position).Y
		rig.fall = math.max(0, hum.HipHeight + root.Size.Y / 2 + up - hips.Size.Z / 2)
	end
	rigs[character] = rig
	local monster = character:GetAttribute("Monster")
	equipWeapon(
		rig,
		(character:GetAttribute("WeaponTemplate") :: string?) or (if monster then nil else "wpn_arming_sword")
	)
	character:GetAttributeChangedSignal("WeaponTemplate"):Connect(function()
		equipWeapon(rig, character:GetAttribute("WeaponTemplate") :: string?)
	end)
	equipOffhand(rig, ItemModels.offhandOf(character))
	for _, name in { "OffhandTemplate", "TorchTemplate" } do
		character:GetAttributeChangedSignal(name):Connect(function()
			equipOffhand(rig, ItemModels.offhandOf(character))
		end)
	end
	character.Destroying:Connect(function()
		rigs[character] = nil
	end)
	character:GetAttributeChangedSignal("Hidden"):Connect(function()
		if character:GetAttribute("Hidden") and rig.weapon then
			rig.weapon:Destroy()
			rig.weapon, rig.grip, rig.trail = nil, nil, nil
			equipOffhand(rig, nil)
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
		if inst:IsA("Model") and inst:GetAttribute("Monster") and not MonsterMotion.moves(inst) then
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
			local grip = GRIP[key] or GRIP.idle -- some poses (climb, draw) have no weapon grip of their own
			local body: Poses.Pose = Poses.POSE[key] or Poses.POSE.idle
			if key == "climb" then -- hand over hand
				body = Poses.blend(body, Poses.POSE.climb_other, 0.5 + 0.5 * math.sin(now * 4))
			end
			-- the weapon is slung (hidden) while both hands are on the rope
			local emote, since = nil :: string?, 0
			if key == "idle" and not m:GetAttribute("Monster") then
				emote, since = emoteOf(rig, now)
				body = emote and EmotePoses.at(emote, since) or body
				alpha = if emote then math.min(1, dt * 14) else alpha
			end
			local slung = key == "climb" or emote ~= nil
			if rig.weapon and rig.slung ~= slung then
				rig.slung = slung
				for _, d in rig.weapon:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = if slung then 1 else 0
					end
				end
			end
			carry(rig, key, slung or key == "downed", alpha)
			-- the strike plays as a keyframe track (wind-up -> through -> follow-through) over the
			-- active window, instead of snapping to one pose
			local _, _, progress = SwingTiming.progress(m)
			if phase == "active" and not m:GetAttribute("Monster") then
				local move, _, moved = Moves.current(m)
				local t = SwingTiming.easeOut(if move then moved else progress)
				local track = Poses.strike(key, t)
				local from = string.gsub(key, "^active", "windup")
				if track and GRIP[from] then
					grip = GRIP[from]:Lerp(GRIP[key], t)
					body = track
					alpha = 1
				end
			end
			if rig.grip and not rig.bow then
				rig.grip.C0 = rig.grip.C0:Lerp(grip, alpha)
			end
			-- recoil when hit: the torso snaps back and recovers over a quarter second
			local flinch = rig.flinchAt and math.max(0, 1 - (now - rig.flinchAt) / 0.25) or 0
			local overlay = if flinch > 0 then Poses.add({}, Poses.POSE.flinch, flinch) else nil
			for k, j in rig.joints do
				local goal = body[k] or CFrame.identity
				if k == "root" and key == "downed" then
					goal = CFrame.new(0, -rig.fall, 0) * goal
				elseif k == "root" and emote then
					goal = CFrame.new(0, -rig.fall * EmotePoses.lies(emote, since), 0) * goal
				end
				j.current = j.current:Lerp(goal, alpha)
				j.extra = if overlay and overlay[k] then overlay[k] else CFrame.identity
				-- hand the joint back to animations once the pose has eased out to idle
				local _, angle = j.current:ToAxisAngle()
				local settled = math.abs(angle) < 0.02 and j.current.Position.Magnitude < 0.02
				j.active = if WALKS[k]
					then not settled or body[k] ~= nil
					else flinch > 0 or not (key == "idle" and settled)
			end
			if rig.trail then
				rig.trail.Enabled = phase == "active" and shoots(m) == nil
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
