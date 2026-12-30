--!strict
-- Item tooltip in a small window next to the cursor, kept on screen. A finger has no hover: there it shows while a button
-- is held, above the finger, and that press then does nothing else (Tooltip.tap). Tooltip.card adds buttons to it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Screen = require(script.Parent:WaitForChild("Screen"))

local Tooltip = {}

local Style = require(script.Parent:WaitForChild("Style"))
local FONT = Style.FONT
local WIDTH = 300
local OFFSET = Vector2.new(18, 18)

local frame: Frame? = nil
local title: TextLabel? = nil
local body: TextLabel? = nil
local owner: GuiObject? = nil
local touchAt: Vector2? = nil
local actions: Frame? = nil
local HOLD_S = 0.35 -- a press this long on a touch screen is a look, not a tap
local SLIP = 12 -- pixels; further, and the finger is scrolling
local press = 0
local looked: GuiObject? = nil -- the button whose last press was a look

export type Action = { label: string, color: Color3, run: () -> () }

local function build(): (Frame, TextLabel, TextLabel)
	if frame and title and body then
		return frame, title, body
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterTooltip"
	gui.DisplayOrder = 50 -- above every window
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Style.PANEL
	f.BackgroundTransparency = 0.04
	f.BorderSizePixel = 0
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.Size = UDim2.fromOffset(WIDTH, 0)
	f.Visible = false
	f.Active = false
	f.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = Style.LINE
	stroke.Thickness = 1.5
	stroke.Parent = f
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(pad :: any)[side] = UDim.new(0, 8)
	end
	pad.Parent = f
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	local function line(size: number, order: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font = FONT
		l.TextSize = size
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.Size = UDim2.fromScale(1, 0)
		l.LayoutOrder = order
		l.Parent = f
		return l
	end
	local t, b = line(17, 1), line(14, 2)
	b.TextColor3 = Style.DIM
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 44)
	row.LayoutOrder = 3
	row.Visible = false
	row.Parent = f
	frame, title, body, actions = f, t, b, row
	-- a card stays until the next touch somewhere else
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or not (f.Visible and row.Visible) then
			return
		end
		local at, from, size = input.Position, f.AbsolutePosition, f.AbsoluteSize
		if at.X < from.X or at.Y < from.Y or at.X > from.X + size.X or at.Y > from.Y + size.Y then
			Tooltip.hide()
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not f.Visible then
			return
		end
		if owner and not (owner.Parent and owner.Visible) then
			f.Visible, owner = false, nil
			return
		end
		local at = touchAt or UserInputService:GetMouseLocation()
		local view = Screen.size()
		local size = f.AbsoluteSize
		local x, y = at.X + OFFSET.X, at.Y + OFFSET.Y
		if touchAt then
			x, y = at.X - size.X / 2, at.Y - size.Y - 40 -- above the finger
			if y < 4 then
				-- no room there: beside it, on the side with more of it
				y = at.Y - size.Y / 2
				x = if at.X > view.X / 2 then at.X - size.X - 40 else at.X + 40
			end
		end
		if x + size.X > view.X - 4 then
			x = at.X - size.X - OFFSET.X -- flip to the left of the cursor
		end
		if y + size.Y > view.Y - 4 then
			y = view.Y - size.Y - 4
		end
		f.Position = UDim2.fromOffset(math.max(4, x), math.max(4, y))
	end)
	return f, t, b
end

-- Show `text` for `button` (first line is the title). Hides itself when the button goes away.
function Tooltip.show(button: GuiObject, text: string, color: Color3?)
	local f, t, b = build()
	if actions then
		actions.Visible = false
	end
	f.Active = false
	text = Screen.words(text)
	local first, rest = string.match(text, "^([^\n]*)\n?(.*)$")
	t.Text = first or text
	t.TextColor3 = color or Style.INK
	b.Text = rest or ""
	b.Visible = b.Text ~= ""
	owner = button
	touchAt = nil
	if Screen.touch() then
		-- in our own layer's terms, which start beside a phone's notch
		local layer = f.Parent :: ScreenGui
		touchAt = button.AbsolutePosition + button.AbsoluteSize / 2 - layer.AbsolutePosition
	end
	f.Visible = true
end

function Tooltip.hide(button: GuiObject?)
	if frame and (button == nil or button == owner) then
		frame.Visible = false
		owner = nil
	end
end

-- The tooltip with buttons under it, for a touch screen: what a player can do with this item.
function Tooltip.card(button: GuiObject, text: string, color: Color3?, list: { Action })
	Tooltip.show(button, text, color)
	local row = actions
	if not row then
		return
	end
	row:ClearAllChildren()
	row.Visible = #list > 0
	if frame then
		frame.Active = true -- a tap on the card must not reach what is behind it
	end
	for i, a in list do
		local b = Instance.new("TextButton")
		b.BackgroundColor3, b.BorderSizePixel = a.color, 0
		b.Font, b.TextSize, b.TextColor3, b.Text = FONT, 17, Style.INK, a.label
		b.Position = UDim2.new((i - 1) / #list, if i == 1 then 0 else 4, 0, 2)
		b.Size = UDim2.new(1 / #list, if #list == 1 then 0 else -4, 1, -2)
		b.Parent = row
		Style.round(b, 8)
		b.Activated:Connect(function()
			Tooltip.hide()
			a.run()
		end)
	end
end

-- Wire a button: tooltip while the pointer is over it, or while a finger holds it.
function Tooltip.attach(button: GuiButton, text: () -> string, color: Color3?)
	button.MouseEnter:Connect(function()
		if not Screen.touch() then
			Tooltip.show(button, text(), color)
		end
	end)
	button.MouseLeave:Connect(function()
		if not Screen.touch() then
			Tooltip.hide(button)
		end
	end)
	button.InputBegan:Connect(function(input)
		if not Screen.pressed(input) then
			return
		end
		press += 1
		looked = nil
		local mine, from = press, input.Position
		task.delay(HOLD_S, function()
			if press == mine and button.Parent and (input.Position - from).Magnitude < SLIP then
				looked = button
				Tooltip.show(button, text(), color)
			end
		end)
	end)
	button.SelectionGained:Connect(function()
		Tooltip.show(button, text(), color)
	end)
	button.SelectionLost:Connect(function()
		Tooltip.hide(button)
	end)
end

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		press += 1
		if looked then
			Tooltip.hide(looked)
		end
	end
end)

-- `fn` when the button is clicked or tapped, but not when it was held to read about it.
function Tooltip.tap(button: GuiButton, fn: () -> ())
	button.Activated:Connect(function()
		if looked == button then
			looked = nil
			Tooltip.hide(button) -- the tap can come before the finger's own end
			return
		end
		fn()
	end)
end

return Tooltip
