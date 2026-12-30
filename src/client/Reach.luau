--!strict
-- Reaching for things in the world. A lamp's prompt shows only while the player looks at that lamp, so the lamps in a
-- room don't crowd out chests and doors. On touch screens a tap on a lamp or a door uses it directly.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Screen = require(script.Parent:WaitForChild("Screen"))

local Reach = {}

local AIM = math.cos(math.rad(7)) -- this close to the middle of the view counts as looking at it
local TAP = math.cos(math.rad(5)) -- fingers are less exact than they feel
local LOOK_S = 0.1

local player = Players.LocalPlayer
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

local function rootOf(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The light prompt nearest to a ray from the camera, within `cone` and the player's reach, not behind a wall.
local function lampOn(from: Vector3, way: Vector3, cone: number): ProximityPrompt?
	local root = rootOf()
	if not root then
		return nil
	end
	local best: ProximityPrompt?, bestDot = nil, cone
	for _, pp in CollectionService:GetTagged("LightPrompt") do
		local spot = pp.Parent
		if pp:IsA("ProximityPrompt") and spot and spot:IsA("BasePart") then
			if (spot.Position - root.Position).Magnitude <= Config.LightReach then
				local dot = (spot.Position - from).Unit:Dot(way)
				if dot > bestDot then
					best, bestDot = pp, dot
				end
			end
		end
	end
	if best then
		local spot = best.Parent :: BasePart
		ray.FilterDescendantsInstances = { player.Character :: Instance, spot.Parent :: Instance }
		local eye = root.Position + Vector3.new(0, 1.5, 0)
		local hit = workspace:Raycast(eye, spot.Position - eye, ray)
		if hit and (hit.Position - spot.Position).Magnitude > 3 then
			return nil
		end
	end
	return best
end

-- The way out has its prompt in the middle of a platform. For a player who stands on it, it stays where they look.
local HIGH, AHEAD, LOW = 4.5, 5, 2 -- studs: above the platform for the others; from the eyes, clear of the crosshair
local function wayOut(camera: Camera)
	local root = rootOf()
	for _, part in CollectionService:GetTagged("Extraction") do
		local spot = part:FindFirstChild("PromptSpot")
		if root and part:IsA("BasePart") and spot and spot:IsA("Attachment") then
			local p, half = part.CFrame:PointToObjectSpace(root.Position), part.Size / 2
			local on = math.abs(p.X) <= half.X and math.abs(p.Z) <= half.Z and p.Y > 0 and p.Y < half.Y + 10
			spot.Position = if on
				then part.CFrame:PointToObjectSpace(
					camera.CFrame.Position + camera.CFrame.LookVector * AHEAD - camera.CFrame.UpVector * LOW
				)
				else Vector3.new(0, half.Y + HIGH, 0)
		end
	end
end

function Reach.start()
	-- the server keeps every light prompt on; each client shows only the one in view
	local function hide(pp: Instance)
		if pp:IsA("ProximityPrompt") then
			pp.Enabled = false
		end
	end
	for _, pp in CollectionService:GetTagged("LightPrompt") do
		hide(pp)
	end
	CollectionService:GetInstanceAddedSignal("LightPrompt"):Connect(hide)

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera and player:GetAttribute("Place") == "raid" then
			wayOut(camera)
		end
	end)

	local shown: ProximityPrompt? = nil
	local nextLook = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextLook then
			return
		end
		nextLook = now + LOOK_S
		local want: ProximityPrompt? = nil
		local camera = workspace.CurrentCamera
		if camera and player:GetAttribute("Place") == "raid" and not player:GetAttribute("UiOpen") then
			want = lampOn(camera.CFrame.Position, camera.CFrame.LookVector, AIM)
		end
		if want ~= shown then
			if shown and shown.Parent then
				shown.Enabled = false
			end
			if want then
				want.Enabled = true
			end
			shown = want
		end
	end)

	UserInputService.TouchTapInWorld:Connect(function(at: Vector2, processed: boolean)
		local camera = workspace.CurrentCamera
		local root = rootOf()
		if processed or not Screen.touch() or not camera or not root then
			return
		end
		local line = camera:ViewportPointToRay(at.X, at.Y)
		local lamp = lampOn(line.Origin, line.Direction, TAP)
		if lamp then
			Net.get("Tapped"):FireServer((lamp.Parent :: Instance).Parent)
			return
		end
		-- a door: the doorway the tap goes through, open or closed
		for _, spot in CollectionService:GetTagged("Doorway") do
			if spot:IsA("BasePart") and (spot.Position - root.Position).Magnitude <= Config.DoorReach + 1 then
				local o = spot.CFrame:PointToObjectSpace(line.Origin)
				local d = spot.CFrame:VectorToObjectSpace(line.Direction)
				local t = if math.abs(d.Z) > 1e-3 then -o.Z / d.Z else -1
				local hit = o + d * t
				local wide, tall = spot:GetAttribute("Width") :: number, spot:GetAttribute("Height") :: number
				if t > 0 and math.abs(hit.X) <= wide / 2 and hit.Y >= -0.5 and hit.Y <= tall then
					Net.get("Tapped"):FireServer(spot)
					return
				end
			end
		end
	end)
end

return Reach
