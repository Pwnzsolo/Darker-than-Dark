--!strict
-- First-person view model: both arms, in the gloves and sleeves the player wears, and the equipped weapon in front of the camera,
-- posed in camera space from the same combat attributes as the third-person swing
-- (CombatPhase, SwingDir, Blocking). The real arm and held weapon stay hidden in first person, as
-- Roblox hides the whole character there. Cosmetic only; never parented under the character, so
-- it can't touch hits or physics.
--
-- "left" swings wind up on the right and sweep leftwards; "right" swings the opposite.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemModels = require(Shared.ItemModels)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local SwingTiming = require(script.Parent:WaitForChild("SwingTiming"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local ArmPose = require(script.Parent:WaitForChild("ArmPose"))

local ViewModel = {}

local A = CFrame.Angles
local rad = math.rad

-- Weapon scale in view (the view model sits about 2 studs from the eye).
local SCALE = 0.55
local REACH = 9 -- studs a second, of a hand on its way to the bow's string
local WITH_SHIELD: { [string]: boolean } =
	{ block = true, brace = true, charge = true, windup_shove = true, active_shove = true, roll = true }
local SHIELD_SCALE = 0.42 -- a full-size one would fill the screen
local BUCKLER_SCALE = 0.55

-- Grip pose in camera space: X right, Y up, -Z forward. The weapon's +Y is its blade direction.
local POSE: { [string]: CFrame } = {
	guard = CFrame.new(1.15, -0.95, -2.1) * A(rad(-22), 0, rad(24)), -- while a shield does the blocking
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
	bow_draw = ArmPose.BOW_DRAWN,
	-- a crossbow: level, pointing ahead
	aim_idle = CFrame.new(0.85, -0.95, -1.8) * A(rad(-62), 0, rad(14)),
	windup_aim = CFrame.new(0.4, -0.66, -1.75) * A(rad(-78), 0, rad(6)),
	active_aim = CFrame.new(0.42, -0.6, -1.6) * A(rad(-60), 0, rad(6)), -- kicks back
	brace = CFrame.new(0.1, -0.75, -1.8) * A(rad(-5), 0, rad(72)),
	charge = CFrame.new(0.35, -0.65, -1.9) * A(rad(-15), 0, rad(65)),
	recovery = CFrame.new(0.9, -1.3, -2.0) * A(rad(-60), 0, rad(20)),
	stagger = CFrame.new(1.25, -1, -2.1) * A(rad(-25), 0, rad(-50)),
	roll = CFrame.new(0.6, -1.25, -1.6) * A(rad(-20), 0, rad(70)),
	downed = CFrame.new(1.3, -1.5, -1.9) * A(rad(-70), 0, rad(-50)),
	item = CFrame.new(1.35, -1.75, -2.0) * A(rad(-50), 0, rad(20)), -- out of the way of the other hand
}
local SPEED: { [string]: number } =
	{ windup = 9, active = 28, recovery = 9, stagger = 18, idle = 9, block = 16 }

local SHOOTS: { [string]: string } =
	{ bow = "bow", bow_heavy = "bow", crossbow = "aim", staff = "cast", focus = "cast" }

local function shoots(m: Model): string?
	local id = m:GetAttribute("WeaponTemplate") :: string?
	local t = id and Db.items.templates[id]
	return t and SHOOTS[t.family]
end

local function poseKey(m: Model): (string, string)
	local move, moving = Moves.current(m)
	local how = shoots(m)
	if m:GetAttribute("Climbing") then
		return "climb", "idle"
	elseif m:GetAttribute("Downed") then
		return "downed", "stagger"
	elseif m:GetAttribute("Rolling") then
		return "roll", "stagger"
	elseif m:GetAttribute("UsingItem") then
		return "item", "idle"
	end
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
	if how == "aim" and phase ~= "stagger" then
		return "aim_idle", phase
	end
	return if POSE[phase] then phase else "idle", phase
end

type Arm = { fist: Limb, open: Limb, sleeves: { Limb } }
type Limb = { part: BasePart, mid: Vector3, size: Vector3 }
ViewModel.POSE, ViewModel.SCALE, ViewModel.SHIELD_SCALE = POSE, SCALE, SHIELD_SCALE -- for tools/models/arms_view

type State = {
	root: Model,
	look: string, -- what the arms and the weapon were built from
	weapon: Model?,
	family: string?,
	right: Arm,
	left: Arm,
	off: Model?, -- a shield or a book on the other arm
	shield: boolean,
	light: string?, -- the torch or lantern it is instead
	guard: CFrame, -- where the shield is
	item: Model?,
	itemId: string?,
	itemAt: number,
	string: { [number]: BasePart }, -- a bow's, the upper half (1) and the lower (-1)
	arrow: BasePart?,
	drawn: boolean, -- the hand has the string
	warm: { BasePart },
	trail: Trail?,
	pose: CFrame,
	free: CFrame, -- the other hand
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

-- What is worn on the hands and the chest, as sets and sleeves in assets/models/arms (tools/models/arms.py).
local HANDS: { [string]: string } =
	{ cloth = "wraps", leather = "leather", mail = "leather", plate = "plate" }
local SLEEVES: { [string]: { string } } =
	{ cloth = { "Gambeson" }, leather = { "Leather" }, mail = { "Mail" }, plate = { "Plate" } }

local function familyOf(id: string?): string?
	local t = id and Db.items.templates[id]
	return t and t.family
end

local function skinOf(character: Model): Color3
	local p = character:FindFirstChild("RightHand")
	return if p and p:IsA("BasePart") then p.Color else Color3.fromRGB(204, 160, 130)
end

-- The steel was painted too pale for torchlight; and each set's plain colour.
local TINT: { [string]: Color3 } = { plate = Color3.fromRGB(190, 180, 164) }
local PLAIN: { [string]: Color3 } = {
	wraps = Color3.fromRGB(196, 186, 160),
	leather = Color3.fromRGB(112, 66, 36),
	plate = Color3.fromRGB(96, 102, 112),
	sleeves = Color3.fromRGB(110, 96, 78),
}

-- A part of the arm's models, or a plain stand-in while they are missing.
local function limb(root: Model, set: string, name: string, skin: Color3?, plain: Vector3): Limb
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local arms = assets and assets:FindFirstChild("Arms")
	local folder = arms and arms:FindFirstChild(set)
	local found = folder and folder:FindFirstChild(name)
	local p: BasePart
	local mid = Vector3.zero
	if found and found:IsA("BasePart") then
		p = found:Clone()
		mid = (found:GetAttribute("Mid") :: Vector3?) or mid
		local surface = p:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			surface.Color = skin or TINT[set] or surface.Color
		end
		p.Color = skin or PLAIN[set] or p.Color -- until the pictures are there
	else
		p = Instance.new("Part")
		p.Size = plain
		p.Color = skin or Color3.fromRGB(84, 70, 60)
		p.Material = if skin then Enum.Material.SmoothPlastic else Enum.Material.Fabric
		mid = if plain.Z > 2 then Vector3.new(0, 0, plain.Z / 2) else mid
	end
	p.Name = name
	bare(p)
	p.Parent = root
	return { part = p, mid = mid * ArmPose.SCALE, size = p.Size * ArmPose.SCALE }
end

local function buildArm(root: Model, character: Model, side: string): Arm
	local gloves = familyOf(character:GetAttribute("WornHands") :: string?)
	local set = gloves and HANDS[gloves] or "bare"
	local chest = character:GetAttribute("WornChest") :: string?
	local cloth = familyOf(chest)
	local skin = skinOf(character)
	local names = if chest == "arm_robe" then { "Robe" } else cloth and SLEEVES[cloth] or { "Bare", "Rolled" }
	local tint = if set == "bare" then skin else nil
	local sleeves = {}
	for _, name in names do
		table.insert(
			sleeves,
			limb(root, "sleeves", name, if name == "Bare" then skin else nil, Vector3.new(0.8, 0.8, 2.9))
		)
	end
	return {
		fist = limb(root, set, side .. "Fist", tint, Vector3.new(0.8, 1, 1)),
		open = limb(root, set, side .. "Open", tint, Vector3.new(0.4, 1, 1.4)),
		sleeves = sleeves,
	}
end

local AWAY = CFrame.new(0, -5000, 0)

-- Put an arm at a grip in the world; `cam` turns camera space into the world.
-- Returns a place inside the wrist.
local function place(arm: Arm, cam: CFrame, grip: CFrame, side: number, fist: boolean): CFrame
	local p = ArmPose.solve(grip, ArmPose.elbow(side), side)
	for shown, l in { [true] = arm.fist, [false] = arm.open } do
		l.part.Size = l.size
		l.part.CFrame = if shown == fist then cam * p.hand * CFrame.new(l.mid) else AWAY
	end
	for _, l in arm.sleeves do
		l.part.Size = l.size * Vector3.new(1, 1, p.stretch)
		l.part.CFrame = cam * p.sleeve * CFrame.new(l.mid * Vector3.new(1, 1, p.stretch))
	end
	return cam * p.sleeve * CFrame.new(0, 0, 0.06)
end

local function keepWarm(s: State, wrist: CFrame)
	for _, p in s.warm do
		p.CFrame = wrist
	end
end

-- A copy of an item to hold in view.
local function held(t: any, scale: number?): Model
	local m = ItemModels.build(t)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			bare(d)
		elseif d:IsA("WeldConstraint") or d:IsA("Weld") then
			d:Destroy()
		end
	end
	m:ScaleTo(scale or SCALE)
	return m
end

local function lookOf(character: Model): string
	local parts = {}
	for i, name in { "WeaponTemplate", "OffhandTemplate", "TorchTemplate", "WornHands", "WornChest" } do
		parts[i] = (character:GetAttribute(name) :: string?) or "-"
	end
	return table.concat(parts, " ") .. skinOf(character):ToHex()
end

-- Roblox loads a SurfaceAppearance only once it is drawn, whatever PreloadAsync was given, and gloves would be white
-- for a second when first put on. So a speck of every piece is always drawn, inside the wrist.
local function warmUp(root: Model): { BasePart }
	local out = {}
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local arms = assets and assets:FindFirstChild("Arms")
	for _, found in if arms then arms:GetDescendants() else {} do
		if found:IsA("BasePart") then
			local p = found:Clone()
			p.Name, p.Size = "Warm", Vector3.one * 0.04
			bare(p)
			p.Parent = root
			table.insert(out, p)
		end
	end
	return out
end

local function build(character: Model): State
	local templateId = character:GetAttribute("WeaponTemplate") :: string?
	local root = Instance.new("Model")
	root.Name = "LewterViewModel"
	local s: State = {
		root = root,
		look = lookOf(character),
		right = buildArm(root, character, "Right"),
		left = buildArm(root, character, "Left"),
		shield = false,
		guard = ArmPose.shield("idle"),
		itemAt = 0,
		string = {},
		drawn = false,
		warm = warmUp(root),
		pose = POSE.idle,
		free = ArmPose.free("idle"),
	}
	local t = templateId and Db.items.templates[templateId]
	if t then
		local weapon = held(t)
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
		s.weapon, s.family = weapon, t.family
		local up, down = weapon:FindFirstChild("StringUp"), weapon:FindFirstChild("StringDown")
		if up and down and up:IsA("BasePart") and down:IsA("BasePart") then
			s.string = { [1] = up, [-1] = down }
			local arrow = Instance.new("Part")
			arrow.Name, arrow.Color, arrow.Material =
				"Arrow", Color3.fromRGB(150, 112, 70), Enum.Material.Wood
			arrow.Size = Vector3.new(0.035, 0.035, 1.3)
			bare(arrow)
			arrow.Parent = root
			s.arrow = arrow
		end
	end
	-- with a weapon that takes both hands it stays on the back
	local offId = ItemModels.offhandOf(character)
	local o = offId and Db.items.templates[offId]
	if o and not (t and (SHOOTS[t.family] == "bow" or ArmPose.second(t.family))) then
		s.shield = ItemModels.isShield(o)
		s.light = if o.family == "light" then offId else nil
		local off = held(
			o,
			if o.family == "shield_light" then BUCKLER_SCALE elseif s.shield then SHIELD_SCALE else nil
		)
		local strap = off:FindFirstChild("Torus") -- the heater's own, beside the fist
		if strap then
			strap:Destroy()
		end
		off.Parent = root
		s.off = off
	end
	root.Parent = workspace.CurrentCamera
	return s
end

-- Shake the view: 0.4 is a landed blow, 1 a blow taken, 2 and up the floor breaking (client/Impact).
function ViewModel.kick(amount: number)
	shake = math.max(shake, amount)
end

local wallRay = RaycastParams.new()
wallRay.FilterType = Enum.RaycastFilterType.Exclude
wallRay.RespectCanCollide = true

local HANDS = { Vector3.new(1.9, -0.9, -2.2), Vector3.new(-2.05, -0.9, -2.2) } -- their outsides, seen from the eyes

-- The wall or door in this direction, as far as it reaches; players and monsters don't count.
local function wall(from: Vector3, way: Vector3): RaycastResult?
	local hit = workspace:Raycast(from, way, wallRay)
	local body = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	return if body and body:FindFirstChildOfClass("Humanoid") then nil else hit
end

-- How far the hands make way for a wall ahead (ArmPose.lower), and studs to the side for one beside them.
local function room(eyes: CFrame, character: Model): (number, number)
	wallRay.FilterDescendantsInstances = { character, workspace.CurrentCamera :: Instance }
	local crowd, aside = 0, 0
	for _, x in { -0.25, 0.25 } do -- either side of the middle, or the gap between two doors would look open
		local ahead = wall(eyes * Vector3.new(x, 0, 0), eyes.LookVector * ArmPose.CROWD)
		crowd = math.max(crowd, if ahead then ArmPose.crowd(ahead.Distance) else 0)
	end
	for _, hand in HANDS do
		local hit = wall(eyes.Position, eyes:VectorToWorldSpace(hand))
		if hit then
			aside += ArmPose.aside(
				hand,
				eyes:PointToObjectSpace(hit.Position),
				eyes:VectorToObjectSpace(hit.Normal)
			)
		end
	end
	local over, sink = ArmPose.share(aside)
	return math.max(crowd, sink), over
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
	-- the shapes; warmUp sees to the pictures
	task.spawn(function()
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local arms = assets and assets:FindFirstChild("Arms")
		if assets and arms then
			local list: { Instance } = { arms }
			for _, name in { "ShieldHeater", "ShieldRound", "Sword" } do
				local item = assets:FindFirstChild(name)
				if item then
					table.insert(list, item)
				end
			end
			ContentProvider:PreloadAsync(list)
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
	local bobTime, crowd, aside = 0, 0, 0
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
		if not state or state.look ~= lookOf(character) then
			destroy()
			state = build(character)
		end
		local s = state :: State
		local key, phase = poseKey(character)
		local stance = key -- the shield's
		if s.shield and WITH_SHIELD[key] then
			key = "guard" -- the shield blocks, the weapon waits beside it
		end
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
			s.pose = s.pose:Lerp(POSE[key] or POSE.idle, math.min(1, dt * (SPEED[phase] or 9)))
		end
		wasActive = phase == "active" and move == nil
		-- walk bob, stronger when moving fast
		local speed = (hum.MoveDirection.Magnitude > 0.1 and hum.FloorMaterial ~= Enum.Material.Air) and 1
			or 0
		bobTime += dt * (6 + 4 * speed)
		local bob =
			CFrame.new(math.sin(bobTime) * 0.04 * speed, math.abs(math.cos(bobTime)) * 0.05 * speed, 0)
		local eyes = (workspace.CurrentCamera :: Camera).CFrame
		-- only hands with nothing to do make way; a blow, a block or a drawn bow stays where it is
		local free = key == "idle" or key == "bow_idle" or key == "aim_idle"
		local toCrowd, toAside = room(eyes, character)
		-- out of the way of a blow or a block quickly, for a wall more calmly
		crowd = ArmPose.ease(crowd, if free then toCrowd else 0, dt, if free then 3 else 8)
		aside = ArmPose.ease(aside, if free then toAside else 0, dt, 6)
		local cam = eyes * bob * CFrame.new(aside, 0, 0) * ArmPose.lower(crowd)
		local bow = shoots(character) == "bow"
		-- the hand without the weapon: on the handle too, on a bow's string, with an item, or free
		local using = character:GetAttribute("UsingItem") :: string?
		if using ~= s.itemId then
			if s.item then
				s.item:Destroy()
			end
			local t = using and Db.items.templates[using]
			s.item, s.itemId, s.itemAt = nil, using, now
			if t then
				local item = held(t)
				item.Parent = s.root
				s.item = item
			end
		end
		local second = if key == "item" or key == "downed" then nil else ArmPose.second(s.family)
		local other, fist
		if key == "climb" then
			-- on the rope, wherever the player looks
			local body = character:FindFirstChild("HumanoidRootPart")
			local from = if body and body:IsA("BasePart") then body.CFrame.Rotation + cam.Position else cam
			local right, left = ArmPose.climb(now)
			keepWarm(s, place(s.right, from, right, 1, true))
			place(s.left, from, left, -1, true)
			if s.arrow then
				s.arrow.CFrame = AWAY
			end
			if s.weapon then
				s.weapon:PivotTo(AWAY)
			end
			if s.off then
				s.off:PivotTo(AWAY)
			end
			if s.trail then
				s.trail.Enabled = false
			end
			return
		elseif using then
			other, fist = ArmPose.item(now - s.itemAt), true
		elseif second then
			other, fist = s.pose * CFrame.new(0, second, 0), true
		elseif bow then
			other = if key == "bow_draw" then ArmPose.STRING_DRAWN else ArmPose.STRING_REST
			fist = key == "bow_draw"
		elseif s.off and key ~= "downed" then
			other, fist = ArmPose.free(key), true
			if s.shield then
				s.guard = s.guard:Lerp(ArmPose.shield(stance), math.min(1, dt * (SPEED[phase] or 9)))
				other = s.guard * ArmPose.BAR
			elseif s.light then
				other = if s.light == "use_lantern" then ArmPose.lantern(key) else ArmPose.torch(key)
			end
		else
			other, fist = ArmPose.free(key), false
		end
		local toward: number = math.min(1, dt * (SPEED[phase] or 9))
		if key ~= "bow_draw" then
			s.drawn = false
		elseif not s.drawn then -- first to the string, then back with it
			local string = s.pose * CFrame.new(ItemModels.BOW_TIP.X * SCALE, 0, 0) * A(0, rad(-90), 0)
			local far: number = (s.free.Position - string.Position).Magnitude
			if far < 0.12 then
				s.drawn = true
			else
				other = string
				toward = math.min(1, dt * REACH / far) -- a steady speed, or it would seem to jump
			end
		end
		-- a second hand on the weapon stays on it; the rest moves there
		s.free = if second and not using then other else s.free:Lerp(other, toward)
		if s.weapon then
			s.weapon:PivotTo(cam * s.pose)
		end
		for half, p in s.string do
			local tip = ItemModels.BOW_TIP * Vector3.new(1, half, 1) * SCALE
			local nock = if s.drawn then s.free.Position else s.pose * Vector3.new(tip.X, 0, 0)
			local mid, long = ArmPose.string(s.pose, tip, nock)
			p.Size = Vector3.new(p.Size.X, long, p.Size.Z)
			p.CFrame = cam * mid
		end
		if s.arrow then
			local to = s.pose.Position
			local way = to - s.free.Position
			s.arrow.CFrame = if s.drawn and way.Magnitude > 0.05
				then cam * CFrame.lookAt(to, to + way) * CFrame.new(0, 0, s.arrow.Size.Z / 2 - 0.4)
				else AWAY
		end
		if s.off then
			local at = s.free * ArmPose.BOOK
			if s.shield then
				at = s.free * ArmPose.BAR:Inverse()
			elseif s.light == "use_lantern" then
				local sway = A(math.sin(bobTime) * 0.06 * (0.3 + speed), 0, math.cos(bobTime * 0.7) * 0.05)
				at = CFrame.new(s.free.Position) * sway
			elseif s.light then
				at = s.free
			end
			s.off:PivotTo(if using or key == "downed" then AWAY else cam * at)
		end
		if s.item then
			s.item:PivotTo(cam * s.free)
		end
		local main, spare = if bow then s.left else s.right, if bow then s.right else s.left
		local side = if bow then -1 else 1
		keepWarm(s, place(main, cam, s.pose, side, s.weapon ~= nil))
		place(spare, cam, s.free, -side, fist)
		if s.trail then
			s.trail.Enabled = phase == "active" and shoots(character) == nil
		end
	end)
end

return ViewModel
