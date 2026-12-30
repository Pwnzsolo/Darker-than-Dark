--!strict
-- What the closing darkness looks like (D-049). The server says where the light still is on each floor (attributes of
-- the floor's folder, DarknessService); here it becomes a wall of shadow, a clock at the top of the screen and, for
-- whoever is caught in it, a dim view with an arrow back to the light. Cosmetic: the server decides who is hurt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rules = require(Shared.Core.Darkness)
local Screen = require(script.Parent.Screen)
local Style = require(script.Parent.Style)

local Darkness = {}
local player = Players.LocalPlayer

local WALL_H = 14 -- floor to ceiling (Greybox)
local SEGMENTS = 48
local NEAR = 180 -- studs from the edge at which the wall is drawn at all
local LAYERS = { -- one behind the other, so the edge is soft and it is black further in
	{ out = 0, clear = 0.62 },
	{ out = 3, clear = 0.45 },
	{ out = 7, clear = 0.15 },
}
local SHADOW, EDGE = Color3.fromRGB(16, 8, 30), Color3.fromRGB(128, 70, 220)

local folder: Folder
local walls: { { BasePart } } = {}
local edge: { BasePart } = {}
local shown = false
local drawn = Vector3.new(0, -1, 0) -- the circle on screen: x, radius, z

local function panel(color: Color3, clear: number, material: Enum.Material): BasePart
	local p = Instance.new("Part")
	p.Name = "Dark"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Color, p.Transparency, p.Material = color, clear, material
	return p
end

local function build()
	folder = Instance.new("Folder")
	folder.Name = "ClosingDark"
	for i, l in LAYERS do
		walls[i] = {}
		for s = 1, SEGMENTS do
			walls[i][s] = panel(SHADOW, l.clear, Enum.Material.SmoothPlastic)
			walls[i][s].Parent = folder
		end
	end
	for s = 1, SEGMENTS do
		edge[s] = panel(EDGE, 0.25, Enum.Material.Neon)
		edge[s].Parent = folder
	end
end

local function draw(x: number, z: number, r: number)
	drawn = Vector3.new(x, r, z)
	local middle = CFrame.new(x, 0, z)
	for s = 1, SEGMENTS do
		local turn = middle * CFrame.Angles(0, s / SEGMENTS * 2 * math.pi, 0)
		for i, l in LAYERS do
			local out = r + l.out
			local wide = 2 * out * math.tan(math.pi / SEGMENTS) + 0.1
			local p = walls[i][s]
			p.Size = Vector3.new(wide, WALL_H, 0.2)
			p.CFrame = turn * CFrame.new(0, WALL_H / 2, -out)
		end
		edge[s].Size = Vector3.new(2 * r * math.tan(math.pi / SEGMENTS) + 0.1, 0.12, 0.35)
		edge[s].CFrame = turn * CFrame.new(0, 0.12, -r)
	end
end

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

function Darkness.start()
	build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Darkness"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- under the HUD
	gui.Parent = player:WaitForChild("PlayerGui")

	-- shadow creeping in from the sides of the screen
	local creep: { Frame } = {}
	for i = 0, 3 do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = SHADOW
		f.BorderSizePixel = 0
		f.BackgroundTransparency = 1
		local flat = i < 2 -- left and right, then top and bottom
		f.Size = if flat then UDim2.fromScale(0.3, 1) else UDim2.fromScale(1, 0.3)
		f.Position = UDim2.fromScale(if i == 1 then 0.7 else 0, if i == 3 then 0.7 else 0)
		local g = Instance.new("UIGradient")
		g.Rotation = if flat then 0 else 90
		local solid, clear = NumberSequenceKeypoint.new, NumberSequence.new
		g.Transparency = if i % 2 == 0
			then clear({ solid(0, 0), solid(1, 1) })
			else clear({ solid(0, 1), solid(1, 0) })
		g.Parent = f
		f.Parent = gui
		creep[i + 1] = f
	end

	local pill = Instance.new("TextLabel")
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Size = UDim2.fromOffset(250, 28)
	pill.BackgroundColor3 = Style.PANEL
	pill.BackgroundTransparency = 0.15
	pill.Font = Style.FONT
	pill.TextSize = 17
	pill.TextColor3 = Style.INK
	pill.Visible = false
	pill.Parent = gui
	Style.round(pill, 14)
	local rim = Style.outline(pill, EDGE, 2)

	local help = Instance.new("Frame")
	help.AnchorPoint = Vector2.new(0.5, 0.5)
	help.Position = UDim2.fromScale(0.5, 0.68)
	help.Size = UDim2.fromOffset(300, 90)
	help.BackgroundTransparency = 1
	help.Visible = false
	help.Parent = gui
	local arrow = Instance.new("TextLabel")
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.new(0.5, 0, 0, 26)
	arrow.Size = UDim2.fromOffset(52, 52)
	arrow.BackgroundTransparency = 1
	arrow.Font = Enum.Font.GothamBold
	arrow.TextSize = 48
	arrow.TextColor3 = Style.GOLD
	arrow.TextStrokeTransparency = 0.3
	arrow.Text = "↑"
	arrow.Parent = help
	local words = Instance.new("TextLabel")
	words.Position = UDim2.fromOffset(0, 58)
	words.Size = UDim2.new(1, 0, 0, 28)
	words.BackgroundTransparency = 1
	words.Font = Style.TITLE_FONT
	words.TextSize = 22
	words.TextColor3 = Style.INK
	words.TextStrokeTransparency = 0.3
	words.Parent = help

	Screen.watch(function()
		-- on touch the health bars are at the top
		local phone = Screen.phone()
		pill.Size = if phone then UDim2.fromOffset(200, 20) else UDim2.fromOffset(250, 28)
		pill.TextSize = if phone then 13 else 17
		pill.Position = UDim2.new(0.5, 0, 0, if phone then 54 elseif Screen.touch() then 112 else 12)
		help.Position = UDim2.fromScale(0.5, if phone then 0.62 else 0.68)
	end)

	-- on the camera, not in Lighting: Ambience takes the first grade it finds there for its own
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "DarkGrade"
	grade.Enabled = false

	local inDark = false
	local function setDark(on: boolean)
		if on == inDark then
			return
		end
		inDark = on
		help.Visible = on
		local info = TweenInfo.new(if on then 0.5 else 0.9, Enum.EasingStyle.Sine)
		if on then
			grade.Enabled = true
		end
		TweenService:Create(grade, info, {
			TintColor = if on then Color3.fromRGB(176, 146, 226) else Color3.new(1, 1, 1),
			Saturation = if on then -0.45 else 0,
			Brightness = if on then -0.06 else 0,
		}):Play()
		for _, f in creep do
			TweenService:Create(f, info, { BackgroundTransparency = if on then 0.1 else 1 }):Play()
		end
	end

	local function look()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		grade.Parent = camera
		local map = workspace:FindFirstChild("Map")
		local name = "Floor" .. ((player:GetAttribute("Floor") :: number?) or 1)
		local floor = nil :: any
		for _, dungeon in if map then map:GetChildren() else {} do
			floor = floor or dungeon:FindFirstChild(name)
		end
		local character = player.Character
		local inRaid = player:GetAttribute("Place") == "raid" and character ~= nil
		local state = inRaid and floor and floor:GetAttribute("DarkState") :: string?
		if not (state and floor and character) then
			pill.Visible = false
			setDark(false)
			if shown then
				shown = false
				folder.Parent = nil
			end
			return
		end

		local left = (floor:GetAttribute("DarkLeft") :: number?) or 0
		pill.Visible = true
		local soon = state == "closing" or state == "gone" or left <= 30
		pill.Text = if state == "gone"
			then "This floor is lost to the darkness"
			elseif state == "closing" then `The darkness is closing  {clock(left)}`
			else `Darkness closes in  {clock(left)}`
		pill.TextColor3 = if soon then Style.GOLD else Style.INK
		rim.Transparency = if soon then 0 else 0.5

		local at, radius = floor:GetAttribute("DarkAt"), floor:GetAttribute("DarkRadius")
		local root = character:FindFirstChild("HumanoidRootPart")
		if typeof(at) ~= "Vector3" or type(radius) ~= "number" then
			setDark(false)
			if shown then
				shown = false
				folder.Parent = nil
			end
			return
		end
		local eye = camera.CFrame.Position
		local toEdge = math.abs(Vector3.new(eye.X - at.X, 0, eye.Z - at.Z).Magnitude - radius)
		local draws = radius > 0.5 and toEdge < NEAR
		if draws ~= shown then
			shown = draws
			folder.Parent = if draws then camera else nil
		end
		if draws and (drawn - Vector3.new(at.X, radius, at.Z)).Magnitude > 0.05 then
			draw(at.X, at.Z, radius)
		end

		setDark(character:GetAttribute("InDark") == true)
		if inDark and root and root:IsA("BasePart") then
			local d, x, z = Rules.back({ x = at.X, z = at.Z, r = radius }, root.Position.X, root.Position.Z)
			if radius > 0.5 then
				-- turned the way the camera looks
				local way = camera.CFrame:VectorToObjectSpace(Vector3.new(x, 0, z))
				arrow.Visible = true
				arrow.Rotation = math.deg(math.atan2(way.X, -way.Z))
				words.Text = `Back to the light: {math.ceil(d / Config.StudsPerMetre)} m`
			else
				arrow.Visible = false
				words.Text = "No light is left on this floor"
			end
		end
	end

	local last = 0
	RunService.RenderStepped:Connect(function()
		-- the wall creeps: ten looks a second are enough, but the arrow has to follow the camera
		local now = os.clock()
		if inDark or now - last >= 0.1 then
			last = now
			look()
		end
	end)
end

return Darkness
