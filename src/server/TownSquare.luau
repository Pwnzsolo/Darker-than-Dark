--!strict
-- The Town Square (D-033, SPEC_R2_PLAYTEST_ADDITIONS §6): a small village that sprang up around the
-- dungeon entrance when it was discovered. Players arrive here after a raid and leave from here for the
-- next one. Outdoors in daylight (the client switches lighting, client/Ambience.luau). Built from parts
-- in the same place as the dungeon, far from it, so it works unpublished. The raid gate works; the
-- stalls say what they will become.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lights = require(Shared.Lights)

local TownSquare = {}

local ORIGIN = Vector3.new(0, 0, 4000) -- well beyond the dungeon and every streaming radius
local SQUARE = 96 -- cobbled square, studs

local PLASTER = Color3.fromRGB(226, 214, 190)
local PLASTER_WARM = Color3.fromRGB(222, 196, 160)
local PLASTER_ROSE = Color3.fromRGB(214, 178, 160)
local BEAM = Color3.fromRGB(70, 46, 30)
local STONE = Color3.fromRGB(128, 122, 112)
local ROOF_RED = Color3.fromRGB(150, 70, 50)
local ROOF_BROWN = Color3.fromRGB(96, 70, 52)
local ROOF_SLATE = Color3.fromRGB(76, 80, 88)
local WOOD = Color3.fromRGB(116, 82, 52)
local GRASS = Color3.fromRGB(92, 124, 62)
local SHUTTER = Color3.fromRGB(70, 96, 70)
local PANE = Color3.fromRGB(104, 124, 138)
local FLOWERS = { Color3.fromRGB(196, 70, 84), Color3.fromRGB(226, 180, 70), Color3.fromRGB(150, 96, 176) }

local town: Model? = nil
local spawnAt = CFrame.new(ORIGIN + Vector3.new(0, 3, 20))

-- Called when a player uses the raid gate.
TownSquare.onEnterRaid = nil :: ((Player) -> ())?
-- Called for a stall: (player, stall id).
TownSquare.onStall = nil :: ((Player, string) -> ())?

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.Parent = parent
	return w
end

-- Sized in studs, so far signs look small and don't pile up over near ones. `tall` is the letter height.
local function sign(parent: BasePart, text: string, height: number, tall: number, seenFrom: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(#text * tall * 0.62, tall)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = seenFrom
	gui.Parent = parent
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.BuilderSansBold
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(250, 236, 200)
	l.TextStrokeTransparency = 0.3
	l.Text = text
	l.Parent = gui
end

-- Painted letters on the front face of a board.
local function painted(board: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(0.92, 0.8)
	l.Position = UDim2.fromScale(0.04, 0.1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.BuilderSansBold
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(250, 226, 170)
	l.Text = text
	l.Parent = gui
end

-- Village lamps and fires burn low in daylight, so they don't turn everything around them orange.
local function dayLight(kind: string, palette: string, cf: CFrame, parent: Instance)
	local fixture = Lights.place(kind, palette, cf, parent, { noSound = true })
	for _, d in fixture:GetDescendants() do
		if d:IsA("Light") then
			d.Brightness *= 0.25
			d.Shadows = false
		end
	end
end

local function prompt(
	parent: BasePart,
	action: string,
	object: string,
	key: Enum.KeyCode,
	onUse: (Player) -> ()
)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = key
	pp.HoldDuration = 0.3
	pp.MaxActivationDistance = 12
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	pp.Triggered:Connect(onUse)
end

-- A timber-framed house: stone footing, plaster walls with dark beams, shuttered windows, a door, a
-- pitched tiled roof with gables and a chimney. `cf` is the centre of the ground floor; the front
-- (door side) faces -Z in that frame.
local function house(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	floors: number,
	wall: Color3,
	roof: Color3
)
	local m = Instance.new("Model")
	m.Name = "House"
	local h = 11 * floors
	part(
		m,
		"Footing",
		Vector3.new(w + 1, 2, d + 1),
		cf * CFrame.new(0, 1, 0),
		STONE,
		Enum.Material.Cobblestone
	)
	part(m, "Walls", Vector3.new(w, h, d), cf * CFrame.new(0, 2 + h / 2, 0), wall, Enum.Material.Plaster)
	for _, x in { -w / 2, w / 2 } do
		for _, z in { -d / 2, d / 2 } do
			part(m, "Post", Vector3.new(1, h, 1), cf * CFrame.new(x, 2 + h / 2, z), BEAM, Enum.Material.Wood)
		end
	end
	for f = 0, floors do
		local y = 2 + f * 11
		for _, z in { -d / 2 - 0.05, d / 2 + 0.05 } do
			part(
				m,
				"Band",
				Vector3.new(w + 0.4, 0.8, 0.5),
				cf * CFrame.new(0, y, z),
				BEAM,
				Enum.Material.Wood
			)
		end
		for _, x in { -w / 2 - 0.05, w / 2 + 0.05 } do
			part(
				m,
				"Band",
				Vector3.new(0.5, 0.8, d + 0.4),
				cf * CFrame.new(x, y, 0),
				BEAM,
				Enum.Material.Wood
			)
		end
	end
	-- a small window on each side wall, on the top floor
	for _, x in { -1, 1 } do
		local y = 2 + (floors - 0.5) * 11
		part(
			m,
			"Window",
			Vector3.new(0.3, 4, 3),
			cf * CFrame.new(x * (w / 2 + 0.1), y, 0),
			PANE,
			Enum.Material.Glass
		)
		part(
			m,
			"Bar",
			Vector3.new(0.2, 4, 0.25),
			cf * CFrame.new(x * (w / 2 + 0.25), y, 0),
			BEAM,
			Enum.Material.Wood
		)
		part(
			m,
			"Sill",
			Vector3.new(0.8, 0.4, 3.6),
			cf * CFrame.new(x * (w / 2 + 0.3), y - 2.2, 0),
			BEAM,
			Enum.Material.Wood
		)
	end
	for f = 1, floors do
		local y = 2 + (f - 0.5) * 11
		-- a little further out than the quarter line, so shutters clear the door
		for _, x in { -w / 4 - 0.8, w / 4 + 0.8 } do
			-- glazing bars
			part(
				m,
				"Bar",
				Vector3.new(0.25, 4, 0.2),
				cf * CFrame.new(x, y, -d / 2 - 0.25),
				BEAM,
				Enum.Material.Wood
			)
			part(
				m,
				"Bar",
				Vector3.new(3, 0.25, 0.2),
				cf * CFrame.new(x, y, -d / 2 - 0.25),
				BEAM,
				Enum.Material.Wood
			)
			if f == 1 then
				-- flower box
				part(
					m,
					"FlowerBox",
					Vector3.new(3.4, 0.9, 1.1),
					cf * CFrame.new(x, y - 2.8, -d / 2 - 0.7),
					WOOD,
					Enum.Material.WoodPlanks
				)
				for i = -1, 1 do
					part(
						m,
						"Flowers",
						Vector3.one * 1.1,
						cf * CFrame.new(x + i, y - 2.2, -d / 2 - 0.75),
						FLOWERS[(i + 1 + math.floor(w)) % #FLOWERS + 1],
						Enum.Material.LeafyGrass,
						Enum.PartType.Ball
					).CanCollide =
						false
				end
			end
			part(
				m,
				"Window",
				Vector3.new(3, 4, 0.3),
				cf * CFrame.new(x, y, -d / 2 - 0.1),
				PANE,
				Enum.Material.Glass
			)
			part(
				m,
				"Shutter",
				Vector3.new(1.4, 4.2, 0.3),
				cf * CFrame.new(x - 2.3, y, -d / 2 - 0.2),
				SHUTTER,
				Enum.Material.WoodPlanks
			)
			part(
				m,
				"Shutter",
				Vector3.new(1.4, 4.2, 0.3),
				cf * CFrame.new(x + 2.3, y, -d / 2 - 0.2),
				SHUTTER,
				Enum.Material.WoodPlanks
			)
			part(
				m,
				"Sill",
				Vector3.new(3.6, 0.4, 0.8),
				cf * CFrame.new(x, y - 2.2, -d / 2 - 0.3),
				BEAM,
				Enum.Material.Wood
			)
		end
	end
	part(
		m,
		"Door",
		Vector3.new(4, 7, 0.4),
		cf * CFrame.new(0, 5.5, -d / 2 - 0.15),
		Color3.fromRGB(80, 52, 32),
		Enum.Material.WoodPlanks
	)
	part(m, "Step", Vector3.new(6, 1, 2), cf * CFrame.new(0, 0.5, -d / 2 - 1.2), STONE, Enum.Material.Slate)
	-- roof: two tiled slopes along the width, wedge gables at the ends
	local top = 2 + h
	local rise = d * 0.45
	local run = d / 2 + 1.5
	local slope = math.sqrt(run * run + rise * rise)
	local ang = math.atan2(rise, run)
	for _, side in { -1, 1 } do
		part(
			m,
			"Roof",
			Vector3.new(w + 3, 0.8, slope),
			cf * CFrame.new(0, top + rise / 2, side * run / 2) * CFrame.Angles(side * ang, 0, 0),
			roof,
			Enum.Material.ClayRoofTiles
		)
	end
	for _, x in { -w / 2, w / 2 } do
		for _, side in { -1, 1 } do
			-- a wedge is tallest at its +Z end; turn the far half so both rise to the ridge
			wedge(
				m,
				Vector3.new(0.6, rise, d / 2),
				cf
					* CFrame.new(x, top + rise / 2, side * d / 4)
					* CFrame.Angles(0, if side > 0 then math.pi else 0, 0),
				wall,
				Enum.Material.Plaster
			)
		end
	end
	part(
		m,
		"Chimney",
		Vector3.new(2.5, rise + 2.5, 2.5),
		cf * CFrame.new(w / 2 - 3, top + (rise + 2.5) / 2, d / 4),
		STONE,
		Enum.Material.Brick
	)
	m.Parent = parent
	return m
end

local function tree(parent: Instance, at: Vector3, scale: number)
	part(
		parent,
		"Trunk",
		Vector3.new(12 * scale, 2 * scale, 2 * scale),
		CFrame.new(at + Vector3.new(0, 6 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(86, 62, 44),
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	for i, off in { Vector3.new(0, 13, 0), Vector3.new(2.5, 11, 1.5), Vector3.new(-2, 11.5, -2) } do
		local s = (9 - i) * scale
		part(
			parent,
			"Leaves",
			Vector3.new(s, s, s),
			CFrame.new(at + off * scale),
			Color3.fromRGB(70 + i * 8, 110 + i * 6, 52),
			Enum.Material.LeafyGrass,
			Enum.PartType.Ball
		)
	end
end

local function lampPost(parent: Instance, at: Vector3)
	part(
		parent,
		"LampPost",
		Vector3.new(0.6, 10, 0.6),
		CFrame.new(at + Vector3.new(0, 5, 0)),
		BEAM,
		Enum.Material.Wood
	)
	part(
		parent,
		"LampArm",
		Vector3.new(0.4, 0.4, 2.4),
		CFrame.new(at + Vector3.new(0, 9.8, -1)),
		BEAM,
		Enum.Material.Wood
	)
	dayLight("hanging_lantern", "hearth", CFrame.new(at + Vector3.new(0, 9.65, -2)), parent)
end

-- A bench with its middle at `cf` (on the ground).
local function bench(parent: Instance, cf: CFrame)
	part(
		parent,
		"Bench",
		Vector3.new(6, 0.4, 1.6),
		cf * CFrame.new(0, 1.7, 0),
		WOOD,
		Enum.Material.WoodPlanks
	)
	for _, x in { -2.3, 2.3 } do
		part(
			parent,
			"BenchLeg",
			Vector3.new(0.5, 1.5, 1.4),
			cf * CFrame.new(x, 0.75, 0),
			BEAM,
			Enum.Material.Wood
		)
	end
end

local function crate(parent: Instance, cf: CFrame, size: number)
	part(parent, "Crate", Vector3.one * size, cf * CFrame.new(0, size / 2, 0), WOOD, Enum.Material.WoodPlanks)
end

-- A two-wheeled hay cart.
local function cart(parent: Instance, cf: CFrame)
	part(
		parent,
		"CartBed",
		Vector3.new(4.4, 0.4, 7),
		cf * CFrame.new(0, 2.4, 0),
		WOOD,
		Enum.Material.WoodPlanks
	)
	for _, x in { -2.2, 2.2 } do
		part(
			parent,
			"CartSide",
			Vector3.new(0.3, 1.4, 7),
			cf * CFrame.new(x, 3.2, 0),
			WOOD,
			Enum.Material.WoodPlanks
		)
		part(
			parent,
			"Wheel",
			Vector3.new(0.4, 4, 4),
			cf * CFrame.new(x * 1.2, 2, 0),
			BEAM,
			Enum.Material.Wood,
			Enum.PartType.Cylinder
		)
		part(
			parent,
			"Shaft",
			Vector3.new(0.3, 0.3, 5.4),
			cf * CFrame.new(x * 0.7, 1.3, -5.6) * CFrame.Angles(math.rad(-20), 0, 0),
			BEAM,
			Enum.Material.Wood
		)
	end
	part(
		parent,
		"Hay",
		Vector3.new(3.8, 1.8, 6.4),
		cf * CFrame.new(0, 3.4, 0),
		Color3.fromRGB(206, 176, 96),
		Enum.Material.Grass
	)
end

-- A stone well with a little tiled roof.
local function well(parent: Instance, at: Vector3)
	local cf = CFrame.new(at)
	local stand = CFrame.Angles(0, 0, math.rad(90))
	part(
		parent,
		"Well",
		Vector3.new(3, 6, 6),
		cf * CFrame.new(0, 1.5, 0) * stand,
		STONE,
		Enum.Material.Cobblestone,
		Enum.PartType.Cylinder
	)
	part(
		parent,
		"WellShaft",
		Vector3.new(0.1, 4.6, 4.6),
		cf * CFrame.new(0, 3.05, 0) * stand,
		Color3.fromRGB(24, 32, 38),
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	for _, x in { -2.6, 2.6 } do
		part(parent, "WellPost", Vector3.new(0.5, 8, 0.5), cf * CFrame.new(x, 4, 0), BEAM, Enum.Material.Wood)
	end
	part(
		parent,
		"WellBeam",
		Vector3.new(5.6, 0.5, 0.5),
		cf * CFrame.new(0, 6.4, 0),
		BEAM,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	for _, side in { -1, 1 } do
		part(
			parent,
			"WellRoof",
			Vector3.new(7, 0.4, 3.6),
			cf * CFrame.new(0, 8.6, side * 1.4) * CFrame.Angles(side * math.rad(35), 0, 0),
			ROOF_BROWN,
			Enum.Material.ClayRoofTiles
		)
	end
end

-- A post-and-rail fence running along Z.
local function fence(parent: Instance, x: number, z0: number, z1: number)
	local len = z1 - z0
	for i = 0, math.floor(len / 8) do
		part(
			parent,
			"FencePost",
			Vector3.new(0.6, 4, 0.6),
			CFrame.new(ORIGIN + Vector3.new(x, 2, z0 + i * 8)),
			WOOD,
			Enum.Material.Wood
		)
	end
	for _, y in { 1.8, 3.2 } do
		part(
			parent,
			"FenceRail",
			Vector3.new(0.3, 0.4, len),
			CFrame.new(ORIGIN + Vector3.new(x, y, (z0 + z1) / 2)),
			WOOD,
			Enum.Material.Wood
		)
	end
end

-- A market stall: counter, posts, a striped canopy, goods, a sign and a prompt.
local function stall(parent: Instance, id: string, title: string, at: Vector3, facing: Vector3, cloth: Color3)
	local cf = CFrame.lookAt(at, at + facing)
	local counter = part(
		parent,
		title,
		Vector3.new(10, 3.5, 3),
		cf * CFrame.new(0, 1.75, 0),
		WOOD,
		Enum.Material.WoodPlanks
	)
	for _, x in { -4.6, 4.6 } do
		part(
			parent,
			"Post",
			Vector3.new(0.6, 8.6, 0.6),
			cf * CFrame.new(x, 4.3, 2.5),
			BEAM,
			Enum.Material.Wood
		)
		part(
			parent,
			"Post",
			Vector3.new(0.6, 7.5, 0.6),
			cf * CFrame.new(x, 3.75, -1.2),
			BEAM,
			Enum.Material.Wood
		)
	end
	for i = 0, 4 do
		local c = if i % 2 == 0 then cloth else Color3.fromRGB(236, 226, 206)
		part(
			parent,
			"Canopy",
			Vector3.new(2.2, 0.3, 5.2),
			cf * CFrame.new(-4.4 + i * 2.2, 8.4, 0.7) * CFrame.Angles(math.rad(-14), 0, 0),
			c,
			Enum.Material.Fabric
		)
	end
	for i = -1, 1 do
		part(
			parent,
			"Goods",
			Vector3.new(1.6, 1.2, 1.4),
			cf * CFrame.new(i * 3, 4.1, 0),
			WOOD,
			Enum.Material.WoodPlanks
		)
		for _, x in { -0.4, 0.4 } do
			part(
				parent,
				"Wares",
				Vector3.one * 0.9,
				cf * CFrame.new(i * 3 + x, 4.8, x * 0.5),
				if i == 0 then cloth else FLOWERS[(i + 3) % #FLOWERS + 1],
				Enum.Material.SmoothPlastic,
				Enum.PartType.Ball
			)
		end
	end
	part(
		parent,
		"Barrel",
		Vector3.new(3, 2.4, 2.4),
		cf * CFrame.new(6.5, 1.5, 1) * CFrame.Angles(0, 0, math.rad(90)),
		WOOD,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	sign(counter, title, 9.4, 1.9, 90)
	prompt(counter, title, "Village", Enum.KeyCode.F, function(player)
		if TownSquare.onStall then
			TownSquare.onStall(player, id)
		end
	end)
end

-- The dungeon entrance just outside the village: an old stone arch over stairs going down, with the
-- scaffolding and tents of the people who dug it out. `facing` points from the arch to the village.
local function dungeonGate(parent: Instance, at: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(at, at + facing)
	local dark = Color3.fromRGB(10, 9, 9)
	local old = Color3.fromRGB(110, 108, 100)
	part(
		parent,
		"Threshold",
		Vector3.new(11, 0.5, 5),
		cf * CFrame.new(0, 0.1, -1.5),
		STONE,
		Enum.Material.Slate
	)
	-- the rocky rise the abbey is buried in, so the arch leads into something
	for _, r in
		{ { 0, 2, 13, 24 }, { -13, 0, 13, 20 }, { 13, 0, 14, 21 }, { -23, -3, 16, 17 }, { 24, -3, 18, 18 } }
	do
		part(
			parent,
			"Mound",
			Vector3.one * r[4],
			cf * CFrame.new(r[1], r[2], r[3]),
			Color3.fromRGB(98, 104, 78),
			Enum.Material.Rock,
			Enum.PartType.Ball
		)
	end
	for _, x in { -7, 7 } do
		part(
			parent,
			"GatePillar",
			Vector3.new(3, 15, 3),
			cf * CFrame.new(x, 7.5, 0),
			old,
			Enum.Material.Limestone
		)
		part(
			parent,
			"Rubble",
			Vector3.new(4, 2, 3),
			cf * CFrame.new(x * 1.4, 1, -2) * CFrame.Angles(0.2, x * 0.05, 0.1),
			STONE,
			Enum.Material.Rock
		)
	end
	local arch = part(
		parent,
		"GateArch",
		Vector3.new(17, 3, 3),
		cf * CFrame.new(0, 16.5, 0),
		old,
		Enum.Material.Limestone
	)
	local door = part(
		parent,
		"RaidGate",
		Vector3.new(11, 15, 0.6),
		cf * CFrame.new(0, 7.5, 0.8),
		dark,
		Enum.Material.Slate
	)
	door.CanCollide = false
	sign(arch, "The Cursed Mansion", 3.4, 2.6, 160)
	prompt(door, "Enter the mansion", "Raid Gate", Enum.KeyCode.G, function(player)
		if TownSquare.onEnterRaid then
			TownSquare.onEnterRaid(player)
		end
	end)
	-- scaffolding beside the arch
	for _, x in { -11, -14 } do
		for _, z in { -1, -4 } do
			part(
				parent,
				"Scaffold",
				Vector3.new(0.6, 14, 0.6),
				cf * CFrame.new(x, 7, z),
				WOOD,
				Enum.Material.Wood
			)
		end
	end
	part(
		parent,
		"Planks",
		Vector3.new(4, 0.4, 4),
		cf * CFrame.new(-12.5, 9, -2.5),
		WOOD,
		Enum.Material.WoodPlanks
	)
	part(
		parent,
		"Planks",
		Vector3.new(4, 0.4, 4),
		cf * CFrame.new(-12.5, 4, -2.5),
		WOOD,
		Enum.Material.WoodPlanks
	)
	-- excavators' tents
	for i, x in { 18, 28 } do
		local tc = cf * CFrame.new(x, 0, -4 - i * 2)
		local cloth = if i == 1 then Color3.fromRGB(196, 180, 140) else Color3.fromRGB(150, 120, 90)
		for _, side in { -1, 1 } do
			part(
				parent,
				"Tent",
				Vector3.new(6, 0.3, 5.5),
				tc * CFrame.new(side * 1.9, 2.4, 0) * CFrame.Angles(0, 0, side * math.rad(-50)),
				cloth,
				Enum.Material.Fabric
			)
			-- closed at the back
			wedge(
				parent,
				Vector3.new(0.2, 4.4, 3.7),
				tc * CFrame.new(side * 1.85, 2.2, 2.4) * CFrame.Angles(0, -side * math.pi / 2, 0),
				cloth,
				Enum.Material.Fabric
			)
		end
		part(
			parent,
			"TentPole",
			Vector3.new(0.3, 4.8, 0.3),
			tc * CFrame.new(0, 2.4, -2.6),
			BEAM,
			Enum.Material.Wood
		)
	end
	for i, c in { { 23, -3 }, { 24.6, -4.6 }, { -17.5, -3 } } do
		crate(parent, cf * CFrame.new(c[1], 0, c[2]) * CFrame.Angles(0, i * 0.6, 0), 1.8 + (i % 2) * 0.5)
	end
	for _, x in { -11.5, 11.5 } do
		dayLight("brazier_bowl", "ember", cf * CFrame.new(x, 0, -6), parent)
	end
end

function TownSquare.build(): Model
	if town then
		return town
	end
	local m = Instance.new("Model")
	m.Name = "Town"
	-- meadow, the cobbled square, and a ring of low hills so the world doesn't end at the edge
	part(
		m,
		"Meadow",
		Vector3.new(700, 2, 700),
		CFrame.new(ORIGIN - Vector3.new(0, 1.05, 0)),
		GRASS,
		Enum.Material.Grass
	)
	part(
		m,
		"Square",
		Vector3.new(SQUARE, 0.4, SQUARE),
		CFrame.new(ORIGIN - Vector3.new(0, 0.1, 0)),
		Color3.fromRGB(150, 140, 126),
		Enum.Material.Cobblestone
	)
	-- always loaded: the hills are beyond the streaming radius
	local hills = Instance.new("Model")
	hills.Name = "Hills"
	hills.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	hills.Parent = m
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local s = 200 + (i * 5 % 3) * 40
		-- a ball part is always round, so sink a big one to leave a low dome
		part(
			hills,
			"Hill",
			Vector3.one * s,
			CFrame.new(ORIGIN + Vector3.new(math.cos(a) * 290, -s * 0.36, math.sin(a) * 290)),
			Color3.fromRGB(84, 114, 60),
			Enum.Material.Grass,
			Enum.PartType.Ball
		)
	end
	local ROAD = Color3.fromRGB(130, 112, 86)
	part(
		m,
		"Road",
		Vector3.new(14, 0.3, 102),
		CFrame.new(ORIGIN + Vector3.new(0, -0.1, SQUARE / 2 + 49)),
		ROAD,
		Enum.Material.Ground
	)
	part(
		m,
		"Road",
		Vector3.new(14, 0.3, 14), -- up to the inn's step
		CFrame.new(ORIGIN + Vector3.new(0, -0.1, -SQUARE / 2 - 6)),
		ROAD,
		Enum.Material.Ground
	)

	-- the fountain in the middle of the square
	local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinders lie along X; stand them up
	part(
		m,
		"FountainBasin",
		Vector3.new(1.6, 16, 16),
		CFrame.new(ORIGIN + Vector3.new(0, 0.8, 0)) * UP,
		STONE,
		Enum.Material.Limestone,
		Enum.PartType.Cylinder
	)
	-- a rim around the water
	for i = 0, 15 do
		part(
			m,
			"FountainRim",
			Vector3.new(3.4, 2.6, 1.2),
			CFrame.new(ORIGIN) * CFrame.Angles(0, i / 16 * math.pi * 2, 0) * CFrame.new(0, 1.3, -7.8),
			STONE,
			Enum.Material.Limestone
		)
	end
	local water = part(
		m,
		"Water",
		Vector3.new(0.4, 15, 15),
		CFrame.new(ORIGIN + Vector3.new(0, 1.95, 0)) * UP,
		Color3.fromRGB(70, 120, 140),
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	water.Transparency = 0.25
	water.CanCollide = false
	part(
		m,
		"FountainPillar",
		Vector3.new(2, 7, 2),
		CFrame.new(ORIGIN + Vector3.new(0, 5, 0)),
		STONE,
		Enum.Material.Limestone
	)
	part(
		m,
		"FountainBowl",
		Vector3.new(1, 6, 6),
		CFrame.new(ORIGIN + Vector3.new(0, 8.5, 0)) * UP,
		STONE,
		Enum.Material.Limestone,
		Enum.PartType.Cylinder
	)

	-- water spilling from the bowl into the basin
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		local spill = part(
			m,
			"Spill",
			Vector3.new(0.5, 6.8, 0.5),
			CFrame.new(ORIGIN + Vector3.new(math.cos(a) * 3.2, 5.4, math.sin(a) * 3.2)),
			Color3.fromRGB(190, 220, 230),
			Enum.Material.Glass
		)
		spill.Transparency = 0.5
		spill.CanCollide = false
	end

	-- houses around the square, fronts facing in; gaps for the two roads
	local walls = { PLASTER, PLASTER_WARM, PLASTER_ROSE }
	local roofs = { ROOF_RED, ROOF_BROWN, ROOF_SLATE }
	local placements: { { any } } = {
		-- x, z, width, depth, floors
		{ -34, -62, 22, 16, 2 },
		{ 34, -62, 22, 16, 2 },
		{ -62, -30, 20, 16, 2 },
		{ -62, 4, 18, 14, 1 },
		{ -62, 34, 22, 16, 2 },
		{ 62, -30, 20, 16, 1 },
		{ 62, 4, 22, 16, 2 },
		{ 62, 34, 18, 14, 2 },
		{ -34, 62, 20, 16, 1 },
		{ 34, 62, 22, 16, 2 },
	}
	for i, h in placements do
		local at = ORIGIN + Vector3.new(h[1], 0, h[2])
		local x, z = h[1] :: number, h[2] :: number
		-- the side of the square it stands on decides which way the door faces
		local inward = if math.abs(x) > math.abs(z)
			then Vector3.new(-math.sign(x), 0, 0)
			else Vector3.new(0, 0, -math.sign(z))
		-- front is -Z in the house frame: look towards the square
		house(m, CFrame.lookAt(at, at + inward), h[3], h[4], h[5], walls[i % 3 + 1], roofs[(i + 1) % 3 + 1])
	end
	-- the inn: bigger, across the north road's end, with a hanging sign
	local innAt = ORIGIN + Vector3.new(0, 0, -70)
	local inn = house(m, CFrame.lookAt(innAt, innAt + Vector3.zAxis), 30, 18, 2, PLASTER_WARM, ROOF_RED)
	inn.Name = "Inn"
	local innSign = part(
		m,
		"InnSign",
		Vector3.new(16, 2.6, 0.4),
		CFrame.new(innAt + Vector3.new(0, 13, 9.5)) * CFrame.Angles(0, math.pi, 0), -- front to the square
		Color3.fromRGB(78, 52, 34),
		Enum.Material.WoodPlanks
	)
	painted(innSign, "The Lantern's Rest")
	for _, x in { -3.4, 3.4 } do
		dayLight("hanging_lantern", "hearth", CFrame.new(innAt + Vector3.new(x, 11.4, 10.4)), m)
		part(
			m,
			"Bracket",
			Vector3.new(0.3, 0.3, 1.8),
			CFrame.new(innAt + Vector3.new(x, 11.5, 9.7)),
			BEAM,
			Enum.Material.Wood
		)
	end

	-- market stalls around the fountain, facing it
	local stalls = {
		{ "stash", "Stash", Vector3.new(-28, 0, -24), Color3.fromRGB(70, 80, 120) },
		{ "merchant", "Merchant", Vector3.new(28, 0, -24), Color3.fromRGB(150, 50, 44) },
		{ "crafter", "Crafter", Vector3.new(36, 0, 10), Color3.fromRGB(70, 110, 60) },
		{ "smith", "Smith", Vector3.new(-36, 0, 10), Color3.fromRGB(80, 76, 70) },
		{ "party", "Party Board", Vector3.new(-22, 0, 32), Color3.fromRGB(150, 120, 50) },
	}
	for _, s in stalls do
		local at = ORIGIN + (s[3] :: Vector3)
		stall(m, s[1] :: string, s[2] :: string, at, ORIGIN - at, s[4] :: Color3)
	end

	for _, t in
		{
			{ -44, -44 },
			{ 44, -44 },
			{ -46, 46 },
			{ 46, 46 },
			{ -90, -70 },
			{ 95, 80 },
			{ -100, 60 },
			{ 85, -95 },
			{ -24, 110 },
			{ 42, 118 },
			{ -58, 92 },
			{ 60, 100 },
			{ -48, 150 },
			{ 54, 158 },
			{ -110, -10 },
			{ 112, 10 },
		}
	do
		tree(m, ORIGIN + Vector3.new(t[1], 0, t[2]), 1 + ((t[1] + t[2]) % 3) * 0.15)
	end
	for _, l in
		-- clear of the arrival spot and its view across the square
		{ { -24, -6 }, { 24, -6 }, { -10, 42 }, { 26, 30 }, { -9, 66 }, { 9, 66 }, { -9, 110 }, { 9, 110 } }
	do
		lampPost(m, ORIGIN + Vector3.new(l[1], 0, l[2]))
	end
	for _, z in { 12.5, -12.5 } do
		bench(m, CFrame.new(ORIGIN + Vector3.new(0, 0, z)))
	end
	well(m, ORIGIN + Vector3.new(38, 0, 38))
	cart(m, CFrame.new(ORIGIN + Vector3.new(-40, 0, -8)) * CFrame.Angles(0, math.rad(20), 0))
	for i, c in { { 38, -20 }, { 40, -21.5 }, { -44, 22 }, { -45.4, 24 }, { 12, -57 } } do
		crate(
			m,
			CFrame.new(ORIGIN + Vector3.new(c[1], 0, c[2])) * CFrame.Angles(0, i * 0.7, 0),
			2 + (i % 2) * 0.6
		)
	end
	for _, x in { -13, 13 } do
		fence(m, x, 74, 130)
	end

	-- the dungeon entrance at the end of the south road, just outside the village
	dungeonGate(m, ORIGIN + Vector3.new(0, 0, SQUARE / 2 + 100), -Vector3.zAxis)

	-- arrive beside the fountain, looking across the square to the stalls; the gate road is behind you
	spawnAt = CFrame.lookAt(ORIGIN + Vector3.new(12, 3, 25), ORIGIN + Vector3.new(4, 3, -20))
	m.Parent = workspace
	town = m
	return m
end

-- Where arriving players stand: by the fountain, spread out a little.
function TownSquare.arrival(): CFrame
	local a = math.random() * math.pi * 2
	return spawnAt + Vector3.new(math.cos(a) * 4, 0, math.sin(a) * 4)
end

-- Is this position in the village (for the client's daylight)?
TownSquare.ORIGIN = ORIGIN

return TownSquare
