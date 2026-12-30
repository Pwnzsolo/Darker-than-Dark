--!strict
-- On-screen buttons for phones and tablets (D-029: mobile players tap instead of using keys).
-- Attack, block, sprint and roll drive the same Input Action System actions the keyboard does, so the server reads them
-- the same way (shared/Controls). Bag, View and Emote call the client's own toggles. Roblox's thumbstick and jump button
-- stay as they are; everything else sits around the jump button (TouchLayout). Shown only on touch screens.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Hotbar = require(script.Parent:WaitForChild("Hotbar"))
local Look = require(script.Parent:WaitForChild("Look"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))
local TouchLayout = require(script.Parent:WaitForChild("TouchLayout"))
local TouchPrompts = require(script.Parent:WaitForChild("TouchPrompts"))

local TouchControls = {}

local STOP_S = 0.4 -- standing still this long ends a sprint

local function button(parent: Instance, name: string, text: string): (TextButton, UIStroke)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = Style.WELL
	b.BackgroundTransparency = 0.35
	b.AutoButtonColor = true
	b.Font = Style.FONT
	b.TextScaled = true
	b.TextColor3 = Style.INK
	b.Text = text
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Style.outline(b)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.24, 0), UDim.new(0.24, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.14, 0), UDim.new(0.14, 0)
	pad.Parent = b
	b.Parent = parent
	return b, s
end

-- Gives `ready` the named action and how to set it. A binding made here lives only on this client, which is where the
-- Input Action System reads input; the server sees the action's state as usual. The binding is fired by hand: one tied to
-- the button itself (UIButton) can stay pressed when the finger slides off before it lets go.
local function withAction(name: string, ready: (InputAction, (boolean) -> ()) -> ())
	task.spawn(function()
		local ctx = Players.LocalPlayer:WaitForChild("Controls", 30)
		local action = ctx and ctx:WaitForChild(name, 10)
		if not (action and action:IsA("InputAction")) then
			warn("[Lewter] touch: no action", name)
			return
		end
		local binding = Instance.new("InputBinding")
		binding.Name = "Touch"
		binding.Type = Enum.InputBindingType.Scriptable
		binding.Parent = action
		ready(action, function(on)
			binding:Fire(on)
		end)
	end)
end

-- Down as long as the finger that pressed it, wherever that slides.
local function hold(b: GuiButton, name: string)
	withAction(name, function(_, set)
		local finger: InputObject? = nil
		local function release()
			if finger then
				finger = nil
				set(false)
			end
		end
		b.InputBegan:Connect(function(input)
			if Screen.pressed(input) and not finger then
				finger = input
				set(true)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input == finger then
				release()
			end
		end)
		UserInputService.WindowFocusReleased:Connect(release)
	end)
end

-- Sprint is a switch: a thumb that has to hold it can't aim or hit. It goes off when the player stops or is out of breath.
local function switch(b: TextButton, line: UIStroke, name: string)
	withAction(name, function(action, set)
		local on, stillSince = false, os.clock()
		action.StateChanged:Connect(function(state)
			on = state == true
			b.BackgroundColor3 = if on then Style.ACCENT else Style.WELL
			line.Color = if on then Style.INK else Style.LINE
		end)
		b.Activated:Connect(function()
			stillSince = os.clock()
			set(not on)
		end)
		RunService.Heartbeat:Connect(function()
			if not on or not Screen.touch() then
				return
			end
			local character = Players.LocalPlayer.Character
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			local now = os.clock()
			if hum and hum.MoveDirection.Magnitude > 0.1 then
				stillSince = now
			end
			local breath = character and character:GetAttribute("Stamina") :: number?
			if now - stillSince > STOP_S or (breath and breath < 1) then
				set(false)
			end
		end)
	end)
end

-- The middle of Roblox's jump button from the bottom right corner of `gui`: where it is, or where it should be.
local function jumpAt(gui: ScreenGui): (number, number)
	local x, y = TouchLayout.jump(Screen.small())
	local touchGui = gui.Parent and gui.Parent:FindFirstChild("TouchGui")
	local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
	if jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
		local corner = gui.AbsolutePosition + gui.AbsoluteSize
		local d = jump.AbsolutePosition + jump.AbsoluteSize / 2 - corner
		-- a place we don't know would drag our buttons off the screen
		if math.abs(d.X - x) < 60 and math.abs(d.Y - y) < 60 then
			return d.X, d.Y
		end
	end
	return x, y
end

-- `toggles`: client actions the buttons call (open the bag, switch camera).
function TouchControls.start(toggles: { inventory: () -> (), view: () -> (), emote: () -> () })
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterTouch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")
	Look.start()
	TouchPrompts.start()

	local buttons: { [string]: TextButton } = {}
	local function add(name: string, text: string): (TextButton, UIStroke)
		local b, line = button(gui, name, text)
		buttons[name] = b
		return b, line
	end
	for name, text in { Attack = "Attack", Block = "Block", Dodge = "Roll" } :: { [string]: string } do
		local b = add(name, text)
		hold(b, name)
		Look.attach(b)
	end
	local sprint, line = add("Sprint", "Sprint")
	switch(sprint, line, "Sprint")
	Look.attach(sprint)
	add("Bag", "Bag").Activated:Connect(function()
		toggles.inventory()
	end)
	add("View", "View").Activated:Connect(function()
		toggles.view()
	end)
	add("Emote", "Emote").Activated:Connect(function()
		toggles.emote()
	end)

	local function layout()
		local size = Screen.size()
		local x, y = jumpAt(gui)
		local l = TouchLayout.at(size.X, size.Y, Screen.small(), x, y)
		for name, b in buttons do
			local s = l.spots[name]
			b.Position, b.Size = UDim2.new(1, s.x, 1, s.y), UDim2.fromOffset(s.size, s.size)
		end
		Hotbar.arrange(if Screen.touch() then l.spots else nil)
		TouchPrompts.arrange(l)
	end
	-- Roblox makes its buttons only once a touch screen is in use
	task.spawn(function()
		local touchGui = (gui.Parent :: Instance):WaitForChild("TouchGui", 1e6)
		local frame = touchGui and touchGui:WaitForChild("TouchControlFrame", 1e6)
		local jump = frame and frame:WaitForChild("JumpButton", 1e6)
		if jump and jump:IsA("GuiObject") then
			jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(layout)
			jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
			layout()
		end
	end)

	-- Nothing of ours or Roblox's lies over an open window, so taps reach it. Nobody fights in the village.
	local function ui()
		local open = player:GetAttribute("UiOpen") == true
		local town = player:GetAttribute("Place") == "town"
		gui.Enabled = Screen.touch() and not open
		buttons.Attack.Visible, buttons.Block.Visible = not town, not town
		buttons.View.Visible = town -- a raid is first person only
		if UserInputService.TouchEnabled then
			GuiService.TouchControlsEnabled = not open
		end
	end
	player:GetAttributeChangedSignal("UiOpen"):Connect(ui)
	player:GetAttributeChangedSignal("Place"):Connect(ui)
	Screen.watch(function()
		layout()
		ui()
	end)
end

return TouchControls
