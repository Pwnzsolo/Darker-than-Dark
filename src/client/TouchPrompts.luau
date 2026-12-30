--!strict
-- What can be used nearby, as big buttons beside the right thumb: open and lock a door, search a chest, light a lamp,
-- climb a rope. Roblox's own prompts float over the thing itself, where they are small, cover each other and end up
-- behind the fight buttons. Only on touch screens; with keys or a gamepad Roblox's prompts stay.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))
local TouchLayout = require(script.Parent:WaitForChild("TouchLayout"))

local TouchPrompts = {}

local WIDE, TALL = 190, 46

type Pill = { frame: TextButton, scale: UIScale, draw: () -> (), drop: () -> () }
local pills: { [ProximityPrompt]: Pill } = {}
local gui: ScreenGui
local spot: TouchLayout.Layout? = nil

-- Interact at the bottom, the second choice (lock, rope) above it.
local function place()
	local l = spot
	if not l then
		return
	end
	local list = {}
	for prompt in pills do
		table.insert(list, prompt)
	end
	local function rank(p: ProximityPrompt): number
		return if p:GetAttribute("KeyAction") == "extract" then 1 else 0
	end
	table.sort(list, function(a, b)
		return rank(a) < rank(b)
	end)
	for i, prompt in list do
		local pill = pills[prompt]
		pill.scale.Scale = l.promptScale
		-- on the narrowest phones the quest list is close by
		pill.frame.Size = UDim2.fromOffset(if Screen.size().X < 660 then 162 else WIDE, TALL)
		pill.frame.Position =
			UDim2.new(1, l.promptRight, 1, l.promptBottom - (i - 1) * (TALL + 6) * l.promptScale)
	end
end

function TouchPrompts.arrange(layout: TouchLayout.Layout)
	spot = layout
	place()
end

local function make(prompt: ProximityPrompt): Pill
	local b = Instance.new("TextButton")
	b.Name = "Prompt"
	b.Text = ""
	b.AutoButtonColor = false
	b.AnchorPoint = Vector2.new(1, 1)
	b.Size = UDim2.fromOffset(WIDE, TALL)
	b.BackgroundColor3 = Style.PANEL
	b.BackgroundTransparency = 0.12
	b.BorderSizePixel = 0
	Style.round(b, TALL / 2)
	Style.outline(b, Style.ACCENT, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	local fill = Instance.new("Frame")
	fill.BackgroundColor3, fill.BorderSizePixel = Style.ACCENT, 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = b
	Style.round(fill, TALL / 2)
	local function line(size: number, color: Color3, y: number, tall: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font, l.TextSize, l.TextColor3 = Style.FONT, size, color
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.Position, l.Size = UDim2.fromOffset(12, y), UDim2.new(1, -24, 0, tall)
		l.ZIndex = 2
		l.Parent = b
		return l
	end
	local action, object = line(17, Style.INK, 5, 20), line(13, Style.DIM, 25, 15)
	local function draw()
		action.Text = (if prompt.HoldDuration > 0 then "Hold: " else "") .. prompt.ActionText
		object.Text = prompt.ObjectText
	end

	local finger: InputObject? = nil
	local filling: Tween? = nil
	local function release()
		if filling then
			filling:Cancel()
			filling = nil
		end
		fill.Size = UDim2.fromScale(0, 1)
		if finger then
			finger = nil
			prompt:InputHoldEnd()
		end
	end
	b.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or finger then
			return
		end
		finger = input
		prompt:InputHoldBegin()
		if prompt.HoldDuration > 0 then
			local t = TweenService:Create(
				fill,
				TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear),
				{ Size = UDim2.fromScale(1, 1) }
			)
			filling = t
			t:Play()
		end
	end)
	local wires = {
		UserInputService.InputEnded:Connect(function(input)
			if input == finger then
				release()
			end
		end),
		prompt.Triggered:Connect(release),
		prompt:GetPropertyChangedSignal("ActionText"):Connect(draw),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(draw),
		prompt:GetPropertyChangedSignal("HoldDuration"):Connect(draw),
	}
	draw()
	b.Parent = gui
	return {
		frame = b,
		scale = scale,
		draw = draw,
		drop = function()
			release()
			for _, w in wires do
				w:Disconnect()
			end
			b:Destroy()
		end,
	}
end

function TouchPrompts.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "LewterPrompts"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if not UserInputService.TouchEnabled then
		return -- a computer without a touch screen: Roblox's prompts stay as they are
	end

	-- Roblox decides whether to draw a prompt when it comes into reach, so its style is set before that
	local known: { [ProximityPrompt]: boolean } = {}
	local function dress(prompt: ProximityPrompt)
		prompt.Style = if Screen.touch()
			then Enum.ProximityPromptStyle.Custom
			else Enum.ProximityPromptStyle.Default
	end
	local function meet(inst: Instance)
		if inst:IsA("ProximityPrompt") and not known[inst] then
			known[inst] = true
			inst.Destroying:Connect(function()
				known[inst] = nil
			end)
			dress(inst)
		end
	end
	workspace.DescendantAdded:Connect(meet)
	for _, inst in workspace:GetDescendants() do
		meet(inst)
	end
	local was = Screen.touch()
	Screen.watch(function()
		if Screen.touch() ~= was then -- a mouse or gamepad was picked up, or put down
			was = Screen.touch()
			for prompt in known do
				dress(prompt)
			end
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Style == Enum.ProximityPromptStyle.Custom and not pills[prompt] then
			pills[prompt] = make(prompt)
			place()
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local pill = pills[prompt]
		if pill then
			pills[prompt] = nil
			pill.drop()
			place()
		end
	end)
	local player = Players.LocalPlayer
	local function ui()
		gui.Enabled = not player:GetAttribute("UiOpen")
	end
	player:GetAttributeChangedSignal("UiOpen"):Connect(ui)
	ui()
end

return TouchPrompts
