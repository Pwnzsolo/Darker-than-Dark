--!strict
-- First person everywhere, and in the village also over-the-shoulder third person (D-100). Presentation only.
-- In the village V, the touch View button or scrolling back steps out of first person, scrolling in goes back.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Keys = require(script.Parent.Keys)
local CameraView = {}
local outside = false -- third person, chosen in the village; a raid only sets it aside
local emoting = false -- in the village an emote is seen from outside, or first person would show nothing
local shown: Model? = nil -- the teammate whose eyes we look through (FallenUi)
local hidden: { BasePart } = {}

local SHOULDER = Vector3.new(1.8, 0.4, 0)
local NEAREST, FURTHEST = 5, 14 -- studs behind the character
local HEAD = 1.6 -- studs round the middle of a teammate's head that would be in the way of their eyes
local TURN = 12 -- how fast the view follows a teammate's

local function inTown(): boolean
	return player:GetAttribute("Place") == "town"
end

local function humanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function apply()
	local hum = humanoid()
	if inTown() and (outside or emoting) then
		player.CameraMode = Enum.CameraMode.Classic
		-- the greater one first, or Roblox refuses a least distance above the greatest
		player.CameraMaxZoomDistance = FURTHEST
		player.CameraMinZoomDistance = NEAREST
		if hum then
			hum.CameraOffset = SHOULDER
		end
	else
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		if hum then
			hum.CameraOffset = Vector3.zero
		end
	end
end

local currentRotation: Enum.RotationType? = nil
local function setRotation(r: Enum.RotationType)
	if currentRotation ~= r then
		currentRotation = r
		pcall(function()
			UserSettings():GetService("UserGameSettings").RotationType = r
		end)
	end
end

-- V (and the touch View button): first person <-> over the shoulder, in the village only.
function CameraView.toggle()
	if inTown() then
		outside = not outside
		apply()
	end
end

-- Scrolling out of first person, and into it from as near as third person comes.
local function scroll(away: boolean)
	if not inTown() or emoting or player:GetAttribute("UiOpen") or away == outside then
		return
	end
	local camera = workspace.CurrentCamera
	if not away and camera and (camera.CFrame.Position - camera.Focus.Position).Magnitude > NEAREST + 0.5 then
		return
	end
	outside = away
	apply()
end

local function unhide()
	for _, p in hidden do
		p.LocalTransparencyModifier = 0
	end
	table.clear(hidden)
end

-- Look through a teammate's eyes. Their head, hair and helmet are left out of the picture.
function CameraView.through(mate: Model)
	if shown ~= mate then
		unhide()
		shown = mate
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local head = mate:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	-- each time, because they may have put on another helmet
	unhide()
	for _, d in mate:GetDescendants() do
		if d:IsA("BasePart") and (d == head or (d.Position - head.Position).Magnitude < HEAD) then
			d.LocalTransparencyModifier = 1
			table.insert(hidden, d)
		end
	end
end

-- Back to the player's own character after watching someone else (FallenUi).
function CameraView.own()
	shown = nil
	unhide()
	local hum = humanoid()
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		if hum then
			camera.CameraSubject = hum
		end
	end
	apply()
end

function CameraView.start()
	setRotation(Enum.RotationType.CameraRelative)
	player:GetAttributeChangedSignal("Place"):Connect(apply)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		character:GetAttributeChangedSignal("Emote"):Connect(function()
			emoting = character:GetAttribute("Emote") ~= nil
			apply()
		end)
		emoting = false
		apply()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and not Keys.capturing and Keys.actionFor(input) == "camera" then
			CameraView.toggle()
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
			scroll(input.Position.Z < 0)
		end
	end)
	-- Runs after Roblox's camera scripts each frame so our mouse mode wins.
	RunService:BindToRenderStep("LewterMouse", Enum.RenderPriority.Camera.Value + 1, function(dt)
		-- Mouse stays centred while playing; the loot window frees it.
		if player:GetAttribute("UiOpen") then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			setRotation(Enum.RotationType.MovementRelative)
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
			setRotation(Enum.RotationType.CameraRelative)
		end
		local mate, camera = shown, workspace.CurrentCamera
		local head = mate and mate:FindFirstChild("Head")
		local root = mate and mate:FindFirstChild("HumanoidRootPart")
		if camera and head and root and head:IsA("BasePart") and root:IsA("BasePart") then
			-- which way they face; how far up or down they look only they know
			local goal = root.CFrame.Rotation
			local turned = camera.CFrame.Rotation:Lerp(goal, math.min(1, dt * TURN))
			camera.CFrame = turned + head.Position
			camera.Focus = camera.CFrame * CFrame.new(0, 0, -2)
		end
	end)
	apply()
end

return CameraView
