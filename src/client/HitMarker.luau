--!strict
-- Where a blow came from: a short arc round the crosshair, on the side of whoever struck. In first person nobody sees
-- what is behind them (D-100). It stays on the spot the blow came from as the player turns; it doesn't follow the attacker.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
local Screen = require(script.Parent:WaitForChild("Screen"))

local HitMarker = {}
local player = Players.LocalPlayer

local LASTS, FADES = 1.3, 0.5 -- seconds
local BLOW, STOPPED = Color3.fromRGB(255, 62, 58), Color3.fromRGB(150, 190, 255)
local COLORS: { [string]: Color3 } =
	{ hit = BLOW, killed = BLOW, guard_broken = BLOW, blocked = STOPPED, parried = STOPPED }
local BARS = { -13, 0, 13 } -- degrees; three straight bars make the arc

type Mark = { frame: Frame, bars: { Frame }, from: Vector3, till: number }
local WARNING = Color3.fromRGB(255, 196, 70)
local IN_VIEW = 45 -- degrees from straight ahead; nearer than this a warning needs no pointer
local CLOSE = 10 -- studs
local marks: { [Instance]: Mark } = {}

-- Degrees clockwise from straight ahead, for something at `offset` from the player: 90 is right, 180 behind.
function HitMarker.angle(look: Vector3, offset: Vector3): number
	local ahead = look.X * offset.X + look.Z * offset.Z
	local right = look.X * offset.Z - look.Z * offset.X
	return math.deg(math.atan2(right, ahead))
end

-- The level direction `from` on its way round to `to`: quick at first, then slower, at most two and a half turns a second.
function HitMarker.turn(from: Vector3, to: Vector3, dt: number): Vector3
	local off = HitMarker.angle(from, to)
	local most = 900 * dt
	local by = math.rad(math.clamp(off * (1 - math.exp(-12 * dt)), -most, most))
	local x, z = math.cos(by), math.sin(by)
	return Vector3.new(from.X * x - from.Z * z, 0, from.X * z + from.Z * x).Unit
end

local function build(gui: ScreenGui): (Frame, { Frame })
	local size = Screen.size()
	local across = math.clamp(math.min(size.X, size.Y) * 0.42, 130, 300)
	local function pivot(parent: Instance): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position, f.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
		f.BackgroundTransparency = 1
		f.Parent = parent
		return f
	end
	local frame = pivot(gui)
	frame.Name = "Hit"
	frame.Size = UDim2.fromOffset(across, across)
	local bars = {}
	for i, turn in BARS do
		local arm = pivot(frame)
		arm.Rotation = turn
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.fromScale(0.5, 0)
		b.Size = UDim2.new(0.12, 0, 0, if turn == 0 then 9 else 6)
		b.BorderSizePixel = 0
		b.Parent = arm
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = b
		bars[i] = b
	end
	return frame, bars
end

local gui: ScreenGui

local function show(who: Instance, from: Vector3, color: Color3, seconds: number)
	local mark = marks[who]
	if not mark then
		local frame, bars = build(gui)
		mark = { frame = frame, bars = bars, from = from, till = 0 }
		marks[who] = mark
	end
	mark.from, mark.till = from, os.clock() + seconds
	for _, b in mark.bars do
		b.BackgroundColor3 = color
	end
end

-- Something is about to happen over there (a boss begins a move): point to it, unless the player is looking at it. So close
-- to something big that its arms are out of sight, point to it all the same.
function HitMarker.warn(who: Instance, from: Vector3, seconds: number, big: boolean?)
	local character, camera = player.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (gui and camera and root and root:IsA("BasePart")) then
		return
	end
	local way = (from - root.Position) * Vector3.new(1, 0, 1)
	if
		(big and way.Magnitude < CLOSE)
		or math.abs(HitMarker.angle(camera.CFrame.LookVector, way)) > IN_VIEW
	then
		show(who, from, WARNING, seconds)
	end
end

function HitMarker.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "LewterHits"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	Net.get("CombatFeedback").OnClientEvent
		:Connect(function(kind: string, _damage: number, target: Instance?, attacker: Instance?)
			local color = COLORS[kind]
			if
				not color
				or not target
				or target ~= player.Character
				or not attacker
				or attacker == target
			then
				return -- one's own trap or fire has no direction, nor has someone too far off to be streamed in
			end
			local root = attacker:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				return
			end
			show(attacker, root.Position, color, LASTS)
		end)

	RunService:BindToRenderStep("LewterHits", Enum.RenderPriority.Camera.Value + 4, function()
		local now, camera = os.clock(), workspace.CurrentCamera
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		for attacker, mark in marks do
			local left = mark.till - now
			if left <= 0 or not camera or not (root and root:IsA("BasePart")) then
				mark.frame:Destroy()
				marks[attacker] = nil
				continue
			end
			mark.frame.Rotation = HitMarker.angle(camera.CFrame.LookVector, mark.from - root.Position)
			for _, b in mark.bars do
				b.BackgroundTransparency = 1 - 0.9 * math.min(1, left / FADES)
			end
		end
	end)
end

return HitMarker
