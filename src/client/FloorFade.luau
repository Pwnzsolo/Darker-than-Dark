--!strict
-- The screen goes dark while a player is taken to another floor, and the new floor's name shows as it clears.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SeasonFloors = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SeasonFloors"))

local FloorFade = {}

local DARK_S = 1.4 -- long enough for the jump and the new light

function FloorFade.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "FloorFade"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Parent = player:WaitForChild("PlayerGui")
	local dark = Instance.new("Frame")
	dark.Size = UDim2.fromScale(1, 1)
	dark.BackgroundColor3 = Color3.fromRGB(14, 10, 22)
	dark.BackgroundTransparency = 1
	dark.BorderSizePixel = 0
	dark.Parent = gui
	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.42)
	title.Size = UDim2.fromScale(0.8, 0.1)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 240, 214)
	title.TextTransparency = 1
	title.Parent = gui

	local last = player:GetAttribute("Floor")
	local turn = 0
	local function tween(what: Instance, seconds: number, goal: { [string]: any })
		TweenService:Create(what, TweenInfo.new(seconds, Enum.EasingStyle.Sine), goal):Play()
	end
	player:GetAttributeChangedSignal("Floor"):Connect(function()
		local floor = player:GetAttribute("Floor") :: number?
		local from = last
		last = floor
		local info = floor and SeasonFloors.now(floor)
		if not info or from == nil or player:GetAttribute("Place") == "town" then
			return
		end
		turn += 1
		local mine = turn
		title.Text = info.name
		tween(dark, 0.25, { BackgroundTransparency = 0 })
		tween(title, 0.4, { TextTransparency = 0 })
		task.wait(DARK_S)
		if mine ~= turn then
			return
		end
		tween(dark, 0.8, { BackgroundTransparency = 1 })
		task.wait(1.6)
		if mine == turn then
			tween(title, 0.8, { TextTransparency = 1 })
		end
	end)
end

return FloorFade
