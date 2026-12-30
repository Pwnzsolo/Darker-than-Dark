--!strict
-- The Controls window (T-043, SPEC_R2_PLAYTEST_ADDITIONS section 2): every action with its keyboard and
-- gamepad key. Click a key, press the new one; Backspace while waiting cancels (Esc does too, but Roblox then
-- opens its menu, which closes the window). A key another action has is swapped between the two, and the
-- window says so.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Keybinds = require(Shared.Core.Keybinds)
local Keys = require(script.Parent.Keys)
local Screen = require(script.Parent.Screen)

local ControlsUi = {}

local Style = require(script.Parent:WaitForChild("Style"))
local FONT = Style.FONT
local INK = Style.INK
local DIM = Style.DIM
local PANEL = Style.PANEL
local SLOT_BG = Style.SLOT
local WAIT_BG = Style.ACCENT
local ROW = 30

local function text(parent: Instance, s: string, size: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextSize = size
	l.TextColor3 = color or INK
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = s
	l.Parent = parent
	return l
end

local function button(parent: Instance, s: string): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = SLOT_BG
	b.BorderSizePixel = 0
	b.Font = FONT
	b.TextSize = 15
	b.TextColor3 = INK
	b.Text = s
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	return b
end

local REASONS: { [string]: string } = {
	reserved = "Roblox or walking and jumping use that key.",
	unknown_key = "That key can't be used.",
}

export type Ui = { frame: Frame, open: () -> () }

function ControlsUi.create(gui: ScreenGui, onClose: () -> ()): Ui
	local frame = Instance.new("Frame")
	frame.Name = "Controls"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(480, 560)
	frame.BackgroundColor3 = PANEL
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local border = Instance.new("UIStroke")
	border.Color = Style.LINE
	border.Thickness = 2
	border.Parent = frame
	Screen.fit(frame, 8)

	local title = text(frame, "Controls", 24)
	title.Font = Style.TITLE_FONT
	title.Position = UDim2.fromOffset(16, 8)
	title.Size = UDim2.new(1, -60, 0, 32)
	local close = button(frame, "X")
	close.BackgroundColor3 = Style.CLOSE
	Screen.watch(function()
		local side = Screen.closeSize(32)
		close.Size = UDim2.fromOffset(side, side)
		close.Position = UDim2.new(1, -side - 8, 0, if side > 32 then 4 else 8)
		-- the list scrolls, so on a phone the window is lower instead of small
		frame.Size = UDim2.fromOffset(480, if Screen.phone() then Screen.PHONE.Y else 560)
	end)
	close.Activated:Connect(function()
		onClose()
	end)

	local head = text(frame, "Action", 14, DIM)
	head.Position = UDim2.fromOffset(16, 44)
	head.Size = UDim2.fromOffset(180, 18)
	local headPc = text(frame, "Keyboard", 14, DIM)
	headPc.Position = UDim2.fromOffset(200, 44)
	headPc.Size = UDim2.fromOffset(120, 18)
	local headPad = text(frame, "Gamepad", 14, DIM)
	headPad.Position = UDim2.fromOffset(330, 44)
	headPad.Size = UDim2.fromOffset(120, 18)

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(16, 66)
	list.Size = UDim2.new(1, -24, 1, -150)
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.fromOffset(0, #Keybinds.ACTIONS * ROW)
	list.Parent = frame

	local status = text(frame, "", 14, DIM)
	status.Position = UDim2.new(0, 16, 1, -78)
	status.Size = UDim2.new(1, -32, 0, 30)
	status.TextWrapped = true

	local reset = button(frame, "Reset to defaults")
	reset.Size = UDim2.fromOffset(170, 32)
	reset.Position = UDim2.new(0, 16, 1, -44)

	local buttons: { [string]: TextButton } = {}
	local waiting: { action: string, device: Keybinds.Device }? = nil

	local function refresh(map: Keybinds.Map)
		for id, b in buttons do
			local action, device = string.match(id, "^(.-)/(.+)$")
			b.Text = Keybinds.label(map[device :: string][action :: string])
			b.BackgroundColor3 = SLOT_BG
		end
		if waiting then
			local b = buttons[waiting.action .. "/" .. waiting.device]
			b.Text = "Press a key…"
			b.BackgroundColor3 = WAIT_BG
		end
	end

	for i, action in Keybinds.ACTIONS do
		local y = (i - 1) * ROW
		local name = text(list, action.name, 15)
		name.Position = UDim2.fromOffset(0, y)
		name.Size = UDim2.fromOffset(180, ROW - 4)
		for col, device in { "pc", "gamepad" } :: { Keybinds.Device } do
			local b = button(list, "")
			b.Size = UDim2.fromOffset(120, ROW - 4)
			b.Position = UDim2.fromOffset(if col == 1 then 184 else 314, y)
			buttons[action.id .. "/" .. device] = b
			b.Activated:Connect(function()
				if Screen.touch() and device == "pc" and not UserInputService.KeyboardEnabled then
					status.Text =
						"Connect a keyboard to change keyboard keys. Touch buttons stay where they are."
					return
				end
				waiting = { action = action.id, device = device }
				Keys.capturing = true
				status.Text = if device == "pc"
					then "Press a key or mouse button for " .. action.name .. ". Backspace cancels."
					else "Press a gamepad button for " .. action.name .. ". Backspace cancels."
				refresh(Keys.map())
			end)
		end
	end

	reset.Activated:Connect(function()
		waiting = nil
		Keys.capturing = false
		Keys.set(Keybinds.defaults())
		status.Text = "All keys are back to the defaults."
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		local w = waiting
		if w == nil or not frame.Visible then
			return
		end
		-- a click on a button (another row, X, Reset) is the player using the window, not the new key
		local t = input.UserInputType
		if
			processed
			and (
				t == Enum.UserInputType.MouseButton1
				or t == Enum.UserInputType.MouseButton2
				or t == Enum.UserInputType.Touch
			)
		then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
			waiting = nil
			task.defer(function()
				Keys.capturing = false
			end)
			status.Text = ""
			refresh(Keys.map())
			return
		end
		local isPad = string.match(input.UserInputType.Name, "^Gamepad") ~= nil
		if isPad ~= (w.device == "gamepad") then
			return -- a key for the other column; keep waiting
		end
		local name = Keys.nameOf(input)
		if name == nil or input.UserInputType == Enum.UserInputType.MouseMovement then
			return
		end
		local map = Keys.map()
		local out, problem, other = Keybinds.bind(map, w.device, w.action, name)
		if problem == "in_use" then
			out = Keybinds.bind(map, w.device, w.action, name, true)
			local otherName = other or "?"
			for _, a in Keybinds.ACTIONS do
				if a.id == other then
					otherName = a.name
				end
			end
			status.Text =
				string.format("%s was on %s; the two swapped keys.", Keybinds.label(name), otherName)
		elseif problem then
			status.Text = REASONS[problem] or "That key can't be used."
			return
		else
			status.Text = ""
		end
		waiting = nil
		-- stay "capturing" until this press has passed the other key handlers
		task.defer(function()
			Keys.capturing = false
		end)
		if out then
			Keys.set(out)
		else
			refresh(Keys.map())
		end
	end)

	Keys.watch(refresh)

	local function open()
		waiting = nil
		Keys.capturing = false
		status.Text = Screen.words("Click a key to change it.")
		frame.Visible = true
		refresh(Keys.map())
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if not frame.Visible then
			waiting = nil
			Keys.capturing = false
		end
	end)
	return { frame = frame, open = open }
end

return ControlsUi
