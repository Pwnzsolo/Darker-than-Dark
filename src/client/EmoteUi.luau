--!strict
-- The emote wheel (B, or the touch button): a ring of round buttons, one tap plays one. The server decides whether it
-- may (EmoteService); everyone sees it through the character attribute Emote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Emotes = require(Shared.Emotes)
local Net = require(Shared.Net)
local Hud = require(script.Parent:WaitForChild("Hud"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))

local EmoteUi = {}

local SIDE, RING, BUTTON = 400, 146, 88
local wheel: Frame? = nil

local function show(on: boolean)
	local w = wheel
	if w and w.Visible ~= on then
		w.Visible = on
		Hud.windowsChanged()
	end
end

function EmoteUi.toggle()
	local w = wheel
	if w and w.Visible then
		show(false)
	elseif not Players.LocalPlayer:GetAttribute("UiOpen") then
		show(true)
	end
end

function EmoteUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterEmotes"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 12
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local w = Instance.new("Frame")
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.5)
	w.Size = UDim2.fromOffset(SIDE, SIDE)
	w.BackgroundColor3 = Style.PANEL
	w.BackgroundTransparency = 0.35
	w.BorderSizePixel = 0
	w.Visible = false
	w.Parent = gui
	Style.round(w, SIDE / 2)
	Style.outline(w)
	Screen.fit(w, 8)
	wheel = w
	table.insert(Hud.windows, w)

	local function label(parent: Instance, text: string, size: number, y: number, tall: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font, l.TextSize, l.TextColor3, l.Text = Style.FONT, size, Style.INK, text
		l.Position, l.Size = UDim2.fromOffset(2, y), UDim2.new(1, -4, 0, tall)
		l.TextWrapped = true
		l.Parent = parent
		return l
	end
	for i, e in Emotes.list do
		local a = (i - 1) / #Emotes.list * 2 * math.pi
		local b = Instance.new("TextButton")
		b.Name = e.id
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(0.5, math.sin(a) * RING, 0.5, -math.cos(a) * RING)
		b.Size = UDim2.fromOffset(BUTTON, BUTTON)
		b.BackgroundColor3 = Style.SLOT
		b.BorderSizePixel = 0
		b.Text = ""
		b.Parent = w
		Style.round(b, BUTTON / 2)
		label(b, e.icon, 32, 12, 34)
		label(b, e.name, 12, 46, 28)
		b.Activated:Connect(function()
			show(false)
			Net.get("Emote"):FireServer(e.id)
		end)
	end
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position, close.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(72, 72)
	close.BackgroundColor3, close.BorderSizePixel = Style.WELL, 0
	close.Font, close.TextSize, close.TextColor3, close.Text = Style.FONT, 15, Style.DIM, "Close"
	close.Parent = w
	Style.round(close, 36)
	close.Activated:Connect(function()
		show(false)
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and not Keys.capturing and Keys.actionFor(input) == "emote" then
			EmoteUi.toggle()
		end
	end)
end

return EmoteUi
