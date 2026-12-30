--!strict
-- Moves the bodies of all monsters and servants, each in its own style (GaitStyles, D-110). Reads only what the server already sends: where a monster is, which way it faces and its
-- combat phase. Cosmetic: nothing here changes where it can be hit or when its blow lands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Gait = require(script.Parent:WaitForChild("Gait"))
local Poses = require(script.Parent:WaitForChild("Poses"))

local MonsterMotion = {}

type Mover = {
	model: Model,
	root: BasePart,
	style: Gait.Style,
	body: Gait.Body,
	state: Gait.State,
	joints: { [string]: any }, -- Motor6D or AnimationConstraint, by Gait.KEYS key
	pose: Gait.Pose?,
	fresh: boolean, -- the pose isn't on the joints yet
	waited: number, -- seconds since the last pose
	phase: string,
	since: number,
	hitAt: number,
	fall: number,
	landed: boolean,
	act: string, -- a boss's special move under way
	letGo: string?, -- the pose it ends in, shown for a moment
	letGoAt: number,
	yaw: number, -- the way its root faced in the last frame
	home: CFrame, -- the C0 of its Root joint, and whether that is turned for this one frame
	turned: boolean,
	last: CFrame, -- the Transform its Root joint got last
	young: number, -- seconds since it came in, up to YOUNG
}
local movers: { [Model]: Mover } = {}

local FULL = 60 -- studs: nearer than this it moves every frame, further off 12 times a second
local CLOSE = 14 -- studs: moves even when it is behind you, for its shadow and the moment you turn round
local LOOK = 0.4 -- seconds between looks for bodies that have come in
local YOUNG = 6 -- seconds in which limbs may still follow
local SNAP = math.cos(math.rad(6)) -- a turn of more than this in one frame
local seeds = 0
local sinceLook = LOOK

-- What a floor boss's body does during its special moves (BossService sets Act): poses from Poses.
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
-- and how a move ends when it goes off
local ENDS: { [string]: string } = {
	cast_slam = "active_crush",
	cast_wave = "active_crush",
	cast_rain = "active_raise",
	cast_toss = "active_cast",
}
local END_S = 0.45

-- Did one of its feet come down since this was last asked? nil: it isn't moved from here.
function MonsterMotion.landed(m: Model): boolean?
	local v = movers[m]
	if not v then
		return nil
	end
	local landed = v.landed
	v.landed = false
	return landed
end

local function yawOf(root: BasePart): number
	local look = root.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

-- Roblox's own bodies may come with AnimationConstraints instead of Motor6Ds.
local function ends(j: any): { C0: CFrame, C1: CFrame }
	if j:IsA("Motor6D") then
		return j
	end
	local a, b = j.Attachment0, j.Attachment1
	return {
		C0 = if a then a.CFrame else CFrame.identity,
		C1 = if b then b.CFrame else CFrame.identity,
	}
end

local KEY_OF: { [string]: string } = {}
for key, part in Gait.KEYS do
	KEY_OF[part] = key
end

local function jointsOf(m: Model): { [string]: any }
	local out: { [string]: any } = {}
	for _, j in m:GetDescendants() do
		if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then
			local key = if j.Name == "Root" then "root" else j.Parent and KEY_OF[j.Parent.Name]
			if key then
				out[key] = j
			end
		end
	end
	return out
end

local function complete(joints: { [string]: any }, kind: string): boolean
	for _, key in Gait.NEEDS[kind] do
		if not joints[key] then
			return false
		end
	end
	return true
end

-- Takes a body on, once enough of it is there. The world is sent in pieces: a monster far off is a Model without
-- parts, its parts may come minutes later, go again when you walk away, and come back.
local function add(m: Model)
	local root = m:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local style = Gait.styleOf((m:GetAttribute("Monster") :: string?) or "")
	local joints = jointsOf(m)
	if not complete(joints, style.kind) then
		return -- the rest is still on its way, or it isn't a body this can move
	end
	local where = {}
	for key, j in joints do
		where[key] = ends(j)
	end
	local foot, hips = m:FindFirstChild("LeftFoot") :: BasePart?, joints.root.Parent :: BasePart
	local hum = m:FindFirstChildOfClass("Humanoid")
	local up = (where.root.C0 * where.root.C1:Inverse()).Position.Y
	local height = (if hum then hum.HipHeight else 2) + root.Size.Y / 2
	seeds += 0.381966
	movers[m] = {
		model = m,
		root = root,
		style = style,
		body = Gait.body(where, if foot then foot.Size.Z / 2 else 0, m:GetScale(), height),
		state = Gait.new(yawOf(root), seeds),
		joints = joints,
		pose = nil,
		fresh = false,
		waited = 0,
		phase = "idle",
		since = 0,
		hitAt = -math.huge,
		-- how far the hips are above where they rest when it lies on the floor
		fall = math.max(0, height + up - hips.Size.Z / 2),
		landed = false,
		act = "",
		letGo = nil,
		letGoAt = 0,
		yaw = yawOf(root),
		home = where.root.C0,
		turned = false,
		last = CFrame.identity,
		young = 0,
	}
end

-- Finds bodies that have come in, and limbs that came later than the rest of their body.
local function look()
	for _, m in workspace:GetChildren() do
		if not (m:IsA("Model") and m:GetAttribute("Monster")) then
			continue
		end
		local v = movers[m]
		if not v then
			add(m)
		elseif v.young < YOUNG then
			v.young += LOOK
			v.joints = jointsOf(m)
		end
	end
end

local function settle(v: Mover)
	local hips = v.joints.root
	if v.turned and hips then
		hips.C0 = v.home
	end
	v.turned = false
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	sinceLook += dt
	if sinceLook >= LOOK then
		sinceLook = 0
		look()
	end
	for m, v in movers do
		local hips = v.joints.root
		if not (v.root:IsDescendantOf(workspace) and hips and hips:IsDescendantOf(workspace)) then
			settle(v)
			movers[m] = nil -- gone, or out of range: look() takes it on again when it comes back
			continue
		end
		local phase = (m:GetAttribute("CombatPhase") :: string?) or "idle"
		if m:GetAttribute("Downed") then
			phase = "downed"
		end
		if phase ~= v.phase then
			v.phase, v.since = phase, 0
		else
			v.since += dt
		end
		local blow = m:GetAttribute("Blow") :: string?
		local row = Db.combat.attacks[blow or ""] or Db.combat.attacks[v.style.attack]
		local ms = if phase == "windup"
			then (m:GetAttribute("WindupMs") :: number?) or row.windup_ms
			elseif phase == "active" then row.active_ms
			elseif phase == "recovery" then row.recovery_ms
			else 1000
		local seconds = math.max(ms, 50) / 1000
		local act = (m:GetAttribute("Act") :: string?) or ""
		if m:GetAttribute("Monster") == "en_mirror" then
			act = "mirror" -- bows to the guests, like every other Velmora in the hall
		end
		if act ~= v.act then
			v.letGo, v.letGoAt = ENDS[v.act], now
			v.act = act
		end
		local pose = ACTS[act]
		if not pose and v.letGo and now - v.letGoAt < END_S then
			pose = v.letGo
		end
		if v.turned and not v.fresh then
			settle(v) -- the Transform has caught up. Only here: a C0 can't be written inside the simulation step
		end
		v.waited += dt
		local yaw = yawOf(v.root)
		local snapped = math.cos(yaw - v.yaw) < SNAP -- the server turned it at once
		v.yaw = yaw
		local input: Gait.Input = {
			dt = dt,
			at = v.root.Position,
			yaw = yaw,
			phase = phase,
			through = math.clamp(v.since / seconds, 0, 1),
			seconds = seconds,
			attack = blow,
			act = pose,
			actPose = if pose then Poses.POSE[pose] else nil,
			hurt = math.clamp(1 - (now - v.hitAt) / 0.3, 0, 1),
			fall = v.fall,
		}
		Gait.advance(v.state, v.body, v.style, input)
		v.landed = v.landed or v.state.landed

		local far = (input.at - cam.CFrame.Position).Magnitude
		if far > FULL and v.waited < 1 / 12 and not snapped then
			continue
		elseif far > CLOSE then
			-- the middle of the body, with room for its arms round the edge of the screen
			local at, size = cam:WorldToViewportPoint(input.at), cam.ViewportSize
			local room = 8 * size.Y / math.max(at.Z, 1)
			if at.Z < 0 or at.X < -room or at.X > size.X + room or at.Y < -room or at.Y > size.Y + room then
				continue
			end
		end
		input.dt = math.min(v.waited, 0.25)
		v.waited = 0
		local shown = Gait.pose(v.state, v.body, v.style, input)
		v.pose, v.fresh = shown, true
		local turn = shown.root
		if snapped and turn and hips:IsA("Motor6D") then
			-- The root has turned already, but a Transform shows only after the next simulation step. For this one
			-- frame the joint's C0, which shows at once, makes up the difference.
			hips.C0 = v.home * turn * v.last:Inverse()
			v.turned = true
		end
	end
end

-- Joints hold only when written inside the simulation step, as in WeaponVisuals.
local function applyJoints()
	for _, v in movers do
		if v.pose and v.fresh then
			v.fresh = false
			v.last = v.pose.root or v.last
			for key, j in v.joints do
				local cf = v.pose[key]
				if cf then
					j.Transform = cf
				end
			end
		end
	end
end

function MonsterMotion.start()
	Net.get("CombatFeedback").OnClientEvent:Connect(function(kind: string, _damage: number, target: Instance?)
		local v = target and movers[target :: any]
		if v and (kind == "hit" or kind == "killed" or kind == "guard_broken") then
			v.hitAt = os.clock()
		end
	end)
	RunService:BindToRenderStep("LewterMonsters", Enum.RenderPriority.Camera.Value + 2, step)
	local ok = pcall(function()
		(RunService :: any):BindToSimulation(function()
			applyJoints()
		end)
	end)
	if not ok then
		RunService.PreSimulation:Connect(applyJoints)
	end
end

return MonsterMotion
