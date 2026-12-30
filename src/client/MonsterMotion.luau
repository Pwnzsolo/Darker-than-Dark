--!strict
-- Moves the bodies of the monsters that have a style of their own (Gait.STYLES), in place of Roblox's zombie walk and
-- sword slash (D-110). Reads only what the server already sends: where a monster is, which way it faces and its
-- combat phase. Cosmetic: nothing here changes where it can be hit or when its blow lands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Gait = require(script.Parent:WaitForChild("Gait"))

local MonsterMotion = {}

type Mover = {
	model: Model,
	root: BasePart,
	style: Gait.Style,
	body: Gait.Body,
	state: Gait.State,
	joints: { [string]: Motor6D }, -- by Gait.KEYS key
	pose: Gait.Pose?,
	fresh: boolean, -- the pose isn't on the joints yet
	waited: number, -- seconds since the last pose
	phase: string,
	since: number,
	hitAt: number,
	fall: number,
	landed: boolean,
}
local movers: { [Model]: Mover } = {}

local FULL = 60 -- studs: nearer than this it moves every frame, further off 12 times a second
local CLOSE = 14 -- studs: moves even when it is behind you, for its shadow and the moment you turn round
local seeds = 0

-- Does this monster move by its own style?
function MonsterMotion.moves(m: Model): boolean
	return Gait.STYLES[(m:GetAttribute("Monster") :: string?) or ""] ~= nil
end

-- Did one of its feet come down since this was last asked?
function MonsterMotion.landed(m: Model): boolean
	local v = movers[m]
	if v and v.landed then
		v.landed = false
		return true
	end
	return false
end

local function yawOf(root: BasePart): number
	local look = root.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function add(m: Model)
	local style = Gait.STYLES[(m:GetAttribute("Monster") :: string?) or ""]
	if not style or movers[m] then
		return
	end
	local root = m:WaitForChild("HumanoidRootPart", 10)
	local joints: { [string]: Motor6D } = {}
	for key, name in Gait.KEYS do
		local part = m:WaitForChild(name, 10)
		local j = part and part:FindFirstChildOfClass("Motor6D")
		if not j then
			return -- not one of our bodies: it stays as it is
		end
		joints[key] = j
	end
	if not (root and root:IsA("BasePart") and m.Parent) then
		return
	end
	local foot, hips = m:FindFirstChild("LeftFoot") :: BasePart, m:FindFirstChild("LowerTorso") :: BasePart
	local hum = m:FindFirstChildOfClass("Humanoid")
	local up = root.CFrame:PointToObjectSpace(hips.Position).Y
	seeds += 0.381966
	movers[m] = {
		model = m,
		root = root,
		style = style,
		body = Gait.body(joints :: any, foot.Size.Z / 2, m:GetScale()),
		state = Gait.new(yawOf(root), seeds),
		joints = joints,
		pose = nil,
		fresh = false,
		waited = 0,
		phase = "idle",
		since = 0,
		hitAt = -math.huge,
		-- how far the hips are above where they rest when it lies on the floor
		fall = math.max(0, (if hum then hum.HipHeight else 2) + root.Size.Y / 2 + up - hips.Size.Z / 2),
		landed = false,
	}
	m.Destroying:Connect(function()
		movers[m] = nil
	end)
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	for m, v in movers do
		if not v.root:IsDescendantOf(workspace) then
			continue -- streamed out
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
		local row = Db.combat.attacks[v.style.attack]
		local ms = if phase == "windup"
			then (m:GetAttribute("WindupMs") :: number?) or row.windup_ms
			elseif phase == "active" then row.active_ms
			elseif phase == "recovery" then row.recovery_ms
			else 1000
		local seconds = math.max(ms, 50) / 1000
		v.waited += dt
		local input: Gait.Input = {
			dt = dt,
			at = v.root.Position,
			yaw = yawOf(v.root),
			phase = phase,
			through = math.clamp(v.since / seconds, 0, 1),
			seconds = seconds,
			hurt = math.clamp(1 - (now - v.hitAt) / 0.3, 0, 1),
			fall = v.fall,
		}
		Gait.advance(v.state, v.body, v.style, input)
		v.landed = v.landed or v.state.landed

		local far = (input.at - cam.CFrame.Position).Magnitude
		if far > FULL and v.waited < 1 / 12 then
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
		v.pose, v.fresh = Gait.pose(v.state, v.body, v.style, input), true
	end
end

-- Joints hold only when written inside the simulation step, as in WeaponVisuals.
local function applyJoints()
	for _, v in movers do
		if v.pose and v.fresh then
			v.fresh = false
			for key, j in v.joints do
				j.Transform = v.pose[key]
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
	local function maybe(inst: Instance)
		if inst:IsA("Model") and MonsterMotion.moves(inst) then
			task.spawn(add, inst)
		end
	end
	workspace.ChildAdded:Connect(maybe)
	for _, inst in workspace:GetChildren() do
		maybe(inst)
	end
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
