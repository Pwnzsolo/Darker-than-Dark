--!strict
-- First person and over-the-shoulder third person, switchable with V (D-006). Presentation only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Keys = require(script.Parent.Keys)
local CameraView = {}
local firstPerson = false
local watching = false -- an emote is on: seen from outside, or first person would show nothing

local SHOULDER = Vector3.new(1.8, 0.4, 0)

local function apply()
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if firstPerson and not watching then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		if hum then
			hum.CameraOffset = Vector3.zero
		end
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMinZoomDistance = 7
		player.CameraMaxZoomDistance = 7
		if hum then
			hum.CameraOffset = SHOULDER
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

-- V (and the touch View button): first person <-> over the shoulder.
function CameraView.toggle()
	firstPerson = not firstPerson
	apply()
end

-- Back to the player's own character after watching someone else (FallenUi).
function CameraView.own()
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if hum and camera then
		camera.CameraSubject = hum
	end
	apply()
end

function CameraView.start()
	setRotation(Enum.RotationType.CameraRelative)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		character:GetAttributeChangedSignal("Emote"):Connect(function()
			watching = character:GetAttribute("Emote") ~= nil
			apply()
		end)
		watching = false
		apply()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and not Keys.capturing and Keys.actionFor(input) == "camera" then
			CameraView.toggle()
		end
	end)
	-- Runs after Roblox's camera scripts each frame so our mouse mode wins.
	RunService:BindToRenderStep("LewterMouse", Enum.RenderPriority.Camera.Value + 1, function()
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
	end)
	apply()
end

return CameraView
