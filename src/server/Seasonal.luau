--!strict
-- Decorations for the seasons: our own sculpted pieces (tools/models/halloween.py), or plain shapes until those are
-- uploaded. Every piece stands on the floor at `at` and faces -Z.
local Props = require(script.Parent:WaitForChild("Props"))

local Seasonal = {}

local C = Color3.fromRGB
local M = Enum.Material

local function shape(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	mesh: Enum.MeshType?
): Part
	local p = Instance.new("Part")
	p.Name = "Season"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material or M.SmoothPlastic
	if mesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = mesh
		m.Parent = p
	end
	p.Parent = parent
	return p
end

local function lamp(parent: Instance, at: CFrame, color: Color3, range: number)
	local p = shape(parent, Vector3.one * 0.2, at, color)
	p.Transparency = 1
	local l = Instance.new("PointLight")
	l.Name = "Light"
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, 3, false
	l.Parent = p
end

local FIRE = C(255, 150, 50)

-- A grinning jack-o'-lantern about 2.6 studs wide, lit from inside.
function Seasonal.pumpkin(parent: Instance, at: CFrame, scale: number, lit: boolean?)
	if Props.place(parent, "h_pumpkin", at, { centred = true, stretch = Vector3.one * scale }) then
		-- the model is hollow: this shows through its carved face
		local ember = at * CFrame.new(0, 0.85 * scale, 0)
		shape(parent, Vector3.new(2.12, 1.6, 2.12) * scale, ember, FIRE, M.Neon, Enum.MeshType.Sphere)
	else
		local s = scale
		for i = 0, 2 do -- three squashed balls make the ribs
			local turn = at * CFrame.new(0, 1.05 * s, 0) * CFrame.Angles(0, i * math.pi / 3, 0)
			shape(parent, Vector3.new(2.6, 2.1, 1.9) * s, turn, C(236, 118, 36), nil, Enum.MeshType.Sphere)
		end
		local stem = at * CFrame.new(0.1 * s, 2.25 * s, 0) * CFrame.Angles(0, 0, 0.25)
		shape(parent, Vector3.new(0.35, 0.7, 0.35) * s, stem, C(92, 122, 58))
		for _, x in { -1, 1 } do
			local eye = at * CFrame.new(x * 0.5 * s, 1.35 * s, -1.16 * s) * CFrame.Angles(0, 0, x * 0.5)
			shape(parent, Vector3.new(0.5, 0.36, 0.3) * s, eye, FIRE, M.Neon)
		end
		for i = -2, 2 do -- a crooked grin
			local tooth = at * CFrame.new(i * 0.28 * s, (0.62 + i * i * 0.05) * s, -1.18 * s)
			shape(parent, Vector3.new(0.24, 0.26 + (i % 2) * 0.1, 0.3) * s, tooth, FIRE, M.Neon)
		end
	end
	if lit ~= false then
		lamp(parent, at * CFrame.new(0, 1.2 * scale, -1.7 * scale), FIRE, 13)
	end
end

-- One big and two small pumpkins leaning together.
function Seasonal.pile(parent: Instance, at: CFrame)
	Seasonal.pumpkin(parent, at * CFrame.new(0, 0, 0.6), 1.15)
	Seasonal.pumpkin(parent, at * CFrame.new(1.9, 0, -0.9) * CFrame.Angles(0, -0.5, 0), 0.72, false)
	Seasonal.pumpkin(parent, at * CFrame.new(-1.7, 0, -1.1) * CFrame.Angles(0, 0.6, 0), 0.6, false)
end

function Seasonal.gravestone(parent: Instance, at: CFrame)
	if Props.place(parent, "h_grave", at, { centred = true, solid = true }) then
		return
	end
	local stone = C(136, 140, 160)
	local lean = at * CFrame.Angles(0.06, 0, 0.09)
	shape(parent, Vector3.new(2.6, 2.6, 0.7), lean * CFrame.new(0, 1.3, 0), stone, M.Slate).CanCollide = true
	local top = shape(parent, Vector3.new(0.7, 2.6, 2.6), lean * CFrame.new(0, 2.6, 0), stone, M.Slate)
	top.Shape = Enum.PartType.Cylinder
	top.CFrame = lean * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, math.pi / 2, 0)
	shape(parent, Vector3.new(3.4, 0.5, 2.2), at * CFrame.new(0, 0.2, -0.4), C(84, 70, 66), M.Ground)
end

-- A cobweb across the corner where two walls meet the ceiling. `corner` is that corner, looking into the room.
function Seasonal.cobweb(parent: Instance, corner: CFrame)
	if Props.place(parent, "h_web", corner, { origin = true, shadow = false }) then
		return
	end
	local silk = C(226, 230, 244)
	local function strand(a: Vector3, b: Vector3)
		local from, to = corner * a, corner * b
		local p = shape(
			parent,
			Vector3.new(0.07, 0.07, (to - from).Magnitude),
			CFrame.lookAt((from + to) / 2, to),
			silk
		)
		p.Transparency = 0.35
	end
	local ends = {
		Vector3.new(-3.4, -0.3, -3.4),
		Vector3.new(-1.9, -2.2, -2.6),
		Vector3.new(0, -3.6, -0.4),
		Vector3.new(1.9, -2.2, -2.6),
		Vector3.new(3.4, -0.3, -3.4),
	}
	for i, e in ends do
		strand(Vector3.zero, e)
		for _, k in if ends[i + 1] then { 0.4, 0.7, 0.95 } else {} do
			strand(e * k, ends[i + 1] * k)
		end
	end
end

return Seasonal
