--!strict
-- Item tooltip in a small window next to the cursor (above the finger on touch), kept on screen.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Screen = require(script.Parent:WaitForChild("Screen"))

local Tooltip = {}

local FONT = Enum.Font.Merriweather
local WIDTH = 300
local OFFSET = Vector2.new(18, 18)

local frame: Frame? = nil
local title: TextLabel? = nil
local body: TextLabel? = nil
local owner: GuiObject? = nil
local touchAt: Vector2? = nil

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
	f.BackgroundColor3 = Color3.fromRGB(14, 12, 11)
	f.BackgroundTransparency = 0.04
	f.BorderSizePixel = 0
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.Size = UDim2.fromOffset(WIDTH, 0)
	f.Visible = false
	f.Active = false
	f.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(90, 74, 54)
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
	b.TextColor3 = Color3.fromRGB(200, 190, 170)
	frame, title, body = f, t, b
	RunService.RenderStepped:Connect(function()
		if not f.Visible then
			return
		end
		if owner and not (owner.Parent and owner.Visible) then
			f.Visible, owner = false, nil
			return
		end
		local at = touchAt or UserInputService:GetMouseLocation()
		local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
			or Vector2.new(1280, 720)
		local size = f.AbsoluteSize
		local x, y = at.X + OFFSET.X, at.Y + OFFSET.Y
		if touchAt then
			x, y = at.X - size.X / 2, at.Y - size.Y - 40 -- above the finger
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
	local first, rest = string.match(text, "^([^\n]*)\n?(.*)$")
	t.Text = first or text
	t.TextColor3 = color or Color3.fromRGB(235, 225, 205)
	b.Text = rest or ""
	b.Visible = b.Text ~= ""
	owner = button
	touchAt = nil
	if Screen.touch() then
		touchAt = button.AbsolutePosition + button.AbsoluteSize / 2 + GuiService:GetGuiInset()
	end
	f.Visible = true
end

function Tooltip.hide(button: GuiObject?)
	if frame and (button == nil or button == owner) then
		frame.Visible = false
		owner = nil
	end
end

-- Wire a button: tooltip while the pointer is over it.
function Tooltip.attach(button: GuiButton, text: () -> string, color: Color3?)
	button.MouseEnter:Connect(function()
		Tooltip.show(button, text(), color)
	end)
	button.MouseLeave:Connect(function()
		Tooltip.hide(button)
	end)
	button.SelectionGained:Connect(function()
		Tooltip.show(button, text(), color)
	end)
	button.SelectionLost:Connect(function()
		Tooltip.hide(button)
	end)
end

return Tooltip
