--!strict
-- The few pieces the quest and trade windows are made of, in the look of client/Style.
local Players = game:GetService("Players")

local Hud = require(script.Parent:WaitForChild("Hud"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))

local Widgets = { GREEN = Color3.fromRGB(64, 160, 104) }

function Widgets.place(o: GuiObject, x: number, y: number, w: number, h: number)
	o.Position, o.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
end

function Widgets.text(parent: Instance, s: string, size: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Style.FONT
	l.TextSize = size
	l.TextColor3 = color or Style.INK
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = s
	l.Parent = parent
	return l
end

function Widgets.wrapped(parent: Instance, s: string, size: number, color: Color3?): TextLabel
	local l = Widgets.text(parent, s, size, color)
	l.TextWrapped = true
	l.TextYAlignment = Enum.TextYAlignment.Top
	return l
end

-- Without `onClick` it is grey and does nothing.
function Widgets.button(parent: Instance, s: string, color: Color3?, onClick: (() -> ())?): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = if onClick then color or Style.SLOT else Style.SLOT
	b.BorderSizePixel = 0
	b.Font = Style.FONT
	b.TextSize = 16
	b.TextColor3 = if onClick then Style.INK else Style.DIM
	b.Text = s
	b.AutoButtonColor = onClick ~= nil
	b.Parent = parent
	Style.round(b, 8)
	if onClick then
		b.Activated:Connect(function()
			onClick()
		end)
	end
	return b
end

function Widgets.well(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Style.WELL
	f.BorderSizePixel = 0
	Widgets.place(f, x, y, w, h)
	f.Parent = parent
	Style.round(f, 12)
	return f
end

-- A thin progress bar, `share` of it full.
function Widgets.bar(parent: Instance, x: number, y: number, w: number, share: number, color: Color3)
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Style.SLOT
	back.BorderSizePixel = 0
	Widgets.place(back, x, y, w, 8)
	back.Parent = parent
	Style.round(back, 4)
	if share > 0 then
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = color
		fill.BorderSizePixel = 0
		Widgets.place(fill, 0, 0, math.max(8, w * math.min(share, 1)), 8)
		fill.Parent = back
		Style.round(fill, 4)
	end
end

function Widgets.scroll(parent: Instance, x: number, y: number, w: number, h: number): ScrollingFrame
	local f = Instance.new("ScrollingFrame")
	Widgets.place(f, x, y, w, h)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ScrollBarThickness = 5
	f.AutomaticCanvasSize = Enum.AutomaticSize.Y
	f.CanvasSize = UDim2.new()
	f.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = f
	return f
end

function Widgets.clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

function Widgets.gui(name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 11
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- A window's X in its top right corner, bigger for a finger. `w`: the window's width now.
function Widgets.close(parent: Instance, w: () -> number, onClick: () -> ()): TextButton
	local b = Widgets.button(parent, "X", Style.CLOSE, onClick)
	Screen.watch(function()
		local side = Screen.closeSize(32)
		Widgets.place(b, w() - side - (if side > 32 then 14 else 18), if side > 32 then 8 else 12, side, side)
	end)
	return b
end

-- A window in the middle of the screen that shrinks to fit it. Returns it and how to show or hide it.
function Widgets.window(gui: ScreenGui, name: string, w: number, h: number): (Frame, (boolean) -> ())
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = Style.PANEL
	f.BackgroundTransparency = 0.04
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = gui
	Style.round(f, 16)
	Style.outline(f)
	Screen.fit(f, 8)
	table.insert(Hud.windows, f)
	return f,
		function(on: boolean)
			if f.Visible ~= on then
				f.Visible = on
				Hud.windowsChanged()
			end
		end
end

return Widgets
