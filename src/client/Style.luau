--!strict
-- The look of every menu and HUD piece in one place (D-037): clean, modern and friendly. Deep indigo panels
-- with rounded corners, white text and bright accents. UI modules take colours, fonts and corners from here.
local Style = {
	FONT = Enum.Font.BuilderSansBold,
	TITLE_FONT = Enum.Font.BuilderSansExtraBold,

	INK = Color3.fromRGB(255, 255, 255),
	DIM = Color3.fromRGB(184, 178, 214),
	PANEL = Color3.fromRGB(38, 33, 64), -- windows
	WELL = Color3.fromRGB(28, 24, 48), -- sunken areas inside a window, and bars' backs
	SLOT = Color3.fromRGB(58, 51, 94), -- slots, rows and plain buttons
	LINE = Color3.fromRGB(104, 92, 160),

	ACCENT = Color3.fromRGB(140, 104, 255),
	GOLD = Color3.fromRGB(255, 200, 80),
	HEALTH = Color3.fromRGB(255, 84, 104),
	STAMINA = Color3.fromRGB(88, 214, 141),
	ACTIVE = Color3.fromRGB(96, 206, 255),
	CLOSE = Color3.fromRGB(240, 82, 98),
}

function Style.round(inst: Instance, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = inst
	return c
end

function Style.outline(inst: Instance, color: Color3?, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or Style.LINE
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

return table.freeze(Style)
