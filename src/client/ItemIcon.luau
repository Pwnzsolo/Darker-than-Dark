--!strict
-- Item icons: the item's procedural 3D model rendered in a ViewportFrame, framed by rarity colour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemModels = require(Shared.ItemModels)
local Db = require(Shared.Data.Db)

local ItemIcon = {}

function ItemIcon.rarityColor(r: number): Color3
	local row = Db.rarities[r]
	return if row then Color3.fromHex(row.color_hex) else Color3.fromRGB(200, 200, 200)
end

function ItemIcon.displayName(it: any): string
	local t = Db.items.templates[it.templateId]
	local name = if t then t.name else it.templateId
	local r = Db.rarities[it.rarity]
	return (if r and it.rarity ~= 1 then r.name .. " " else "") .. name
end

-- A square-ish icon filling `parent`. Returns the frame.
function ItemIcon.create(parent: GuiObject, it: any, rotated: boolean?): Frame
	local t = Db.items.templates[it.templateId]
	local frame = Instance.new("Frame")
	frame.Name = "Icon"
	frame.Size = UDim2.new(1, -4, 1, -4)
	frame.Position = UDim2.fromOffset(2, 2)
	frame.BackgroundColor3 = Color3.fromRGB(72, 64, 112)
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = ItemIcon.rarityColor(it.rarity)
	stroke.Thickness = 2
	stroke.Transparency = if it.rarity <= 1 then 0.6 else 0
	stroke.Parent = frame
	local glow = Instance.new("UIGradient")
	glow.Color = ColorSequence.new(
		Color3.fromRGB(255, 255, 255),
		ItemIcon.rarityColor(it.rarity):Lerp(Color3.new(), 0.6)
	)
	glow.Rotation = 90
	glow.Parent = frame

	if t then
		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.Ambient = Color3.fromRGB(190, 186, 200)
		vp.LightColor = Color3.fromRGB(255, 240, 220)
		vp.LightDirection = Vector3.new(-1, -1, -1)
		vp.Parent = frame
		local model = ItemModels.build(t)
		local cf, size = model:GetBoundingBox()
		-- show the item laid along the icon's long side
		local wide = (t.grid_w > t.grid_h) ~= (rotated == true)
		local tilt = if wide then CFrame.Angles(0, 0, math.rad(-90)) else CFrame.new()
		model:PivotTo(
			CFrame.new()
				* tilt
				* CFrame.Angles(0, math.rad(25), math.rad(-10))
				* cf:Inverse()
				* model:GetPivot()
		)
		model.Parent = vp
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		local radius = size.Magnitude / 2
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, radius / math.tan(math.rad(15)) + 0.2), Vector3.zero)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end
	if it.quantity and it.quantity > 1 then
		local q = Instance.new("TextLabel")
		q.BackgroundTransparency = 1
		q.Size = UDim2.new(1, -4, 0, 16)
		q.Position = UDim2.new(0, 0, 1, -17)
		q.TextXAlignment = Enum.TextXAlignment.Right
		q.Font = Enum.Font.BuilderSansBold
		q.TextSize = 13
		q.TextColor3 = Color3.new(1, 1, 1)
		q.TextStrokeTransparency = 0.3
		q.Text = "×" .. it.quantity
		q.Parent = frame
	end
	frame.Parent = parent
	return frame
end

return ItemIcon
