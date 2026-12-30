--!strict
-- The Town Square (D-033, SPEC_R2_PLAYTEST_ADDITIONS §6): a small village that sprang up around the Cursed
-- Mansion when it was discovered. Players arrive here after a raid and leave from here for the next one.
-- Outdoors in daylight (the client switches lighting, client/Ambience.luau). Built from our own models
-- (tools/models/town.py and market.py) in the same place as the raid floors, far from them, so it works
-- unpublished.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Art = require(Shared.Art)
local Db = require(Shared.Data.Db)
local SeasonFloors = require(Shared.SeasonFloors)
local Props = require(script.Parent.Props)
local Seasonal = require(script.Parent.Seasonal)

local TownSquare = {}

local ORIGIN = Vector3.new(0, 0, 4000) -- well beyond the raid floors and every streaming radius
local SQUARE = 96 -- cobbled square, studs
local GROUND_H, UPPER_H = 11.1, 10.1 -- storey heights (GH and UH in town.py, less their overlap)

local town: Model? = nil
local spawnAt = CFrame.new(ORIGIN + Vector3.new(0, 3, 20))

-- Called when a player uses a dungeon's door: (player, dungeon id).
TownSquare.onEnterRaid = nil :: ((Player, string) -> ())?
-- Called for a stall: (player, stall id).
TownSquare.onStall = nil :: ((Player, string) -> ())?

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Something to bump into: models carry no collision of their own, so simple shapes stand in for them.
local function blocker(parent: Instance, size: Vector3, cf: CFrame, shape: Enum.PartType?)
	local p = part(parent, "Blocker", size, cf, Color3.new(), shape)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinders lie along X; stand them up

-- Ground with one of our painted patterns on top.
local function ground(
	parent: Instance,
	name: string,
	size: Vector3,
	at: Vector3,
	pattern: string,
	tile: number,
	color: Color3? -- shows where the pattern isn't drawn yet
)
	local p = part(parent, name, size, CFrame.new(ORIGIN + at), color or Color3.fromRGB(92, 142, 70))
	local t = Instance.new("Texture")
	t.Texture = pattern
	t.Face = Enum.NormalId.Top
	t.StudsPerTileU, t.StudsPerTileV = tile, tile
	if pattern == Art.meadow then
		t.Color3 = Color3.fromRGB(196, 206, 190) -- softer than the painting, which glows in full sun
	end
	t.Parent = p
	return p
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
	l.TextColor3 = Color3.fromRGB(255, 246, 220)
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
	l.TextColor3 = Color3.fromRGB(255, 230, 170)
	l.Text = text
	l.Parent = gui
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

local function put(parent: Instance, name: string, cf: CFrame, stretch: Vector3?): BasePart?
	return Props.place(parent, name, cf, { origin = true, stretch = stretch })
end

-- A house from its stacked parts. `cf` is the middle of its ground floor; the door faces -Z in that frame.
type Plan = { ground: string, upper: string?, roof: string, w: number, d: number }
local function house(parent: Instance, name: string, cf: CFrame, plan: Plan, wide: number): Model
	local m = Instance.new("Model")
	m.Name = name
	local stretch = Vector3.new(wide, 1, 1)
	local h = GROUND_H
	put(m, plan.ground, cf, stretch)
	if plan.upper then
		put(m, plan.upper, cf * CFrame.new(0, h, 0), stretch)
		h += UPPER_H
	end
	put(m, plan.roof, cf * CFrame.new(0, h, 0), stretch)
	blocker(m, Vector3.new(plan.w * wide, h + 8, plan.d), cf * CFrame.new(0, (h + 8) / 2, 0))
	m.Parent = parent
	return m
end

local function tree(parent: Instance, name: string, at: Vector3, scale: number, turn: number)
	put(parent, name, CFrame.new(at) * CFrame.Angles(0, turn, 0), Vector3.one * scale)
	blocker(
		parent,
		Vector3.new(12, 2.4, 2.4) * scale,
		CFrame.new(at + Vector3.new(0, 6 * scale, 0)) * UP,
		Enum.PartType.Cylinder
	)
end

local function lampPost(parent: Instance, cf: CFrame)
	put(parent, "t_lamp", cf)
	blocker(parent, Vector3.new(1.4, 10, 1.4), cf * CFrame.new(0, 5, 0))
end

-- A market stall: a timber frame, its awning and goods, a sign and a prompt. The front faces -Z.
local function stall(parent: Instance, title: string, at: Vector3, facing: Vector3, look: number)
	local cf = CFrame.lookAt(at, at + facing)
	put(parent, "t_stall", cf)
	put(parent, "t_cloth" .. look, cf)
	put(parent, "t_wares" .. look, cf * CFrame.new(0, 3.78, 0))
	local counter = blocker(parent, Vector3.new(10.6, 3.8, 3.4), cf * CFrame.new(0, 1.9, 0))
	counter.Name = title
	return counter
end

local function trade(counter: BasePart, id: string, title: string, height: number)
	sign(counter, title, height, 1.9, 90)
	prompt(counter, title, "Village", Enum.KeyCode.F, function(player)
		if TownSquare.onStall then
			TownSquare.onStall(player, id)
		end
	end)
end

-- The Class Book: a great open book on a stone pedestal, lit from its pages. The reader stands at -Z.
local function classBook(parent: Instance, cf: CFrame)
	if not put(parent, "t_book", cf * CFrame.new(0, 0, 1.6)) then
		local stone, gold = Color3.fromRGB(150, 146, 158), Color3.fromRGB(226, 184, 96)
		part(parent, "BookFoot", Vector3.new(3.2, 0.6, 3.2), cf * CFrame.new(0, 0.3, 0), stone)
		part(parent, "BookPost", Vector3.new(1.5, 2.6, 1.5), cf * CFrame.new(0, 1.9, 0), stone)
		local top = cf * CFrame.new(0, 3.5, 0) * CFrame.Angles(math.rad(-24), 0, 0) -- leans towards the reader
		part(parent, "BookRest", Vector3.new(3.4, 0.3, 2.6), top, stone)
		part(parent, "BookCover", Vector3.new(3.8, 0.12, 2.5), top * CFrame.new(0, 0.2, 0), gold)
		for _, x in { -1, 1 } do
			local page = top * CFrame.new(x * 0.9, 0.4, 0) * CFrame.Angles(0, 0, math.rad(x * -6))
			part(parent, "BookPage", Vector3.new(1.75, 0.22, 2.25), page, Color3.fromRGB(246, 232, 200))
		end
	end
	local body = blocker(parent, Vector3.new(3.4, 4.4, 3.4), cf * CFrame.new(0, 2.2, 0))
	body.Name = "Class Book"
	local shine = Instance.new("PointLight")
	shine.Color, shine.Range, shine.Brightness, shine.Shadows = Color3.fromRGB(255, 214, 130), 12, 1.6, false
	shine.Parent = blocker(parent, Vector3.one * 0.2, cf * CFrame.new(0, 5.2, -0.6))
	trade(body, "classes", "Class Book", 5)
end

-- The Cursed Mansion at the end of the road: a tall front between two leaning towers, with a doorway full of
-- purple light. `facing` points from the door to the village.
local function mansion(parent: Instance, at: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(at, at + facing)
	put(parent, "t_manor", cf)
	for side = -1, 1, 2 do
		local tower = cf * CFrame.new(side * 15, 0, 1.5) * CFrame.Angles(0, side * 0.35, 0)
		put(parent, "t_turret", tower, Vector3.new(1, if side > 0 then 1.12 else 0.94, 1))
		blocker(
			parent,
			Vector3.new(26, 11.4, 11.4),
			tower * CFrame.new(0, 13, 0) * UP,
			Enum.PartType.Cylinder
		)
	end
	local walls = blocker(parent, Vector3.new(22, 26, 11.6), cf * CFrame.new(0, 13, 2))
	walls.Name = "Mansion"
	local door = blocker(parent, Vector3.new(7, 10, 0.6), cf * CFrame.new(0, 5.2, -4.4))
	door.Name = "RaidGate"
	door.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range = Color3.fromRGB(176, 96, 255), 3, 20
	light.Shadows = false
	light.Parent = door
	sign(door, SeasonFloors.now(1).name, 37, 3.4, 170)
	prompt(door, "Enter the mansion", "Raid Gate", Enum.KeyCode.G, function(player)
		if TownSquare.onEnterRaid then
			TownSquare.onEnterRaid(player, "mansion")
		end
	end)
	-- a dark little garden
	for i, t in
		{ { -29, 4 }, { 30, 6 }, { -26, -13 }, { 27, -12 }, { -40, -4 }, { 42, -2 }, { -20, 20 }, { 19, 21 } }
	do
		local spot = (cf * CFrame.new(t[1], 0, t[2])).Position
		tree(parent, "t_pine", spot, 1.05 + (i % 3) * 0.2, i)
	end
end

-- The way down to the beginners' dungeon: a cellar hatch against the inn's wall, one leaf thrown open on warm light.
-- `cf` is the middle of its back edge, on the ground; the front faces -Z.
local function cellar(parent: Instance, cf: CFrame)
	local TALL, DEEP, HALF = 3.2, 6, 3.3
	if not put(parent, "t_hatch", cf) then
		local stone, wood = Color3.fromRGB(150, 146, 150), Color3.fromRGB(132, 86, 52)
		for _, side in { -1, 1 } do
			local w = Instance.new("WedgePart") -- tall end at the wall
			w.Name = "HatchSide"
			w.Anchored = true
			w.Size = Vector3.new(0.9, TALL, DEEP)
			w.CFrame = cf * CFrame.new(side * HALF, TALL / 2, -DEEP / 2)
			w.Color, w.Material = stone, Enum.Material.Cobblestone
			w.Parent = parent
		end
		local slope = cf * CFrame.new(0, TALL / 2, -DEEP / 2) * CFrame.Angles(-math.atan(TALL / DEEP), 0, 0)
		local long = math.sqrt(TALL * TALL + DEEP * DEEP)
		part(parent, "HatchLeaf", Vector3.new(HALF, 0.3, long), slope * CFrame.new(-HALF / 2, 0.1, 0), wood)
		local open = slope * CFrame.new(HALF + 0.3, 0, 0) * CFrame.Angles(0, 0, math.rad(68))
		part(parent, "HatchLeaf", Vector3.new(HALF, 0.3, long), open * CFrame.new(HALF / 2, 0.1, 0), wood)
		local hole = slope * CFrame.new(HALF / 2, -0.1, 0)
		part(parent, "HatchHole", Vector3.new(HALF, 0.1, long), hole, Color3.fromRGB(46, 28, 22))
	end
	local door =
		blocker(parent, Vector3.new(HALF * 2, TALL * 0.7, DEEP), cf * CFrame.new(0, TALL * 0.35, -DEEP / 2))
	door.Name = "CellarDoor"
	local lamp = blocker(parent, Vector3.one * 0.2, cf * CFrame.new(HALF / 2, 2.6, -DEEP * 0.6))
	lamp.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(255, 176, 90), 3, 12, false
	light.Parent = lamp
	sign(door, Db.dungeons.cellar.name, 4.4, 1.9, 120)
	prompt(door, "Go down (for beginners)", Db.dungeons.cellar.name, Enum.KeyCode.G, function(player)
		if TownSquare.onEnterRaid then
			TownSquare.onEnterRaid(player, "cellar")
		end
	end)
	-- a chalked board for newcomers
	local board = part(
		parent,
		"CellarBoard",
		Vector3.new(3.6, 2.4, 0.3),
		cf * CFrame.new(-HALF - 2.6, 1.5, -DEEP - 0.6) * CFrame.Angles(math.rad(12), math.rad(-14), 0),
		Color3.fromRGB(58, 52, 60)
	)
	painted(board, "New here? Start below!")
end

-- The trophy wall: a long panelled board with a shelf for every trophy (Data/Town/trophies.csv). It is the same for
-- everyone here; each client fills it with the trophies of whoever it is looking at (client/TrophyWall), from the
-- attributes on the shelves.
local function trophyWall(parent: Instance, cf: CFrame)
	local COLS, WIDE, TALL = 6, 3.5, 4.6
	local rows = math.ceil(#Db.trophies / COLS)
	local w, h = COLS * WIDE + 1, rows * TALL + 1.2
	local dark, light, gold =
		Color3.fromRGB(70, 44, 40), Color3.fromRGB(112, 72, 52), Color3.fromRGB(226, 184, 96)
	local wall =
		part(parent, "TrophyWall", Vector3.new(w, h, 0.8), cf * CFrame.new(0, h / 2 + 0.4, 0.6), dark)
	wall.Material = Enum.Material.WoodPlanks
	for _, x in { -w / 2, w / 2 } do
		part(
			parent,
			"TrophyPost",
			Vector3.new(0.9, h + 1.8, 1.3),
			cf * CFrame.new(x, (h + 1.8) / 2, 0.5),
			light
		)
		part(
			parent,
			"TrophyKnob",
			Vector3.one * 1.3,
			cf * CFrame.new(x, h + 2.2, 0.5),
			gold,
			Enum.PartType.Ball
		)
	end
	-- a little roof, so nobody's trophies get wet
	for _, side in { -1, 1 } do
		part(
			parent,
			"TrophyRoof",
			Vector3.new(w + 2.6, 0.35, 2.4),
			cf * CFrame.new(0, h + 1.5, 0.3 + side * 0.95) * CFrame.Angles(side * 0.6, 0, 0),
			Color3.fromRGB(122, 62, 112)
		)
	end
	for i, row in Db.trophies do
		local col, line = (i - 1) % COLS, (i - 1) // COLS
		local at = cf * CFrame.new((COLS / 2 - 0.5 - col) * WIDE, h - 0.3 - (line + 1) * TALL + 1.1, 0)
		part(
			parent,
			"TrophyBack",
			Vector3.new(WIDE - 0.4, TALL - 1.4, 0.2),
			at * CFrame.new(0, 1.6, 0.12),
			light
		)
		local shelf =
			part(parent, "TrophyShelf", Vector3.new(WIDE - 0.4, 0.25, 1.9), at * CFrame.new(0, 0, -0.7), gold)
		shelf:SetAttribute("Index", i)
		shelf:SetAttribute("Trophy", row.id)
		CollectionService:AddTag(shelf, "TrophyShelf")
	end
	local title =
		part(parent, "TrophyTitle", Vector3.new(13, 1.5, 0.3), cf * CFrame.new(0, h + 0.9, -0.2), dark)
	CollectionService:AddTag(title, "TrophyTitle")
	painted(title, "Trophy Wall")
	local stand = blocker(parent, Vector3.new(w, h, 1.4), cf * CFrame.new(0, h / 2, 0.4))
	stand.Name = "Trophy Wall"
	sign(stand, "Trophy Wall", h / 2 + 3.4, 1.9, 90)
	local reach = blocker(parent, Vector3.one, cf * CFrame.new(0, 3, -1.5))
	reach.CanCollide = false
	CollectionService:AddTag(reach, "TrophyReach") -- its prompt works on each client by itself
end

function TownSquare.build(): Model
	if town then
		return town
	end
	local m = Instance.new("Model")
	m.Name = "Town"
	-- meadow, the cobbled square, and a ring of low hills so the world doesn't end at the edge
	ground(m, "Meadow", Vector3.new(700, 2, 700), Vector3.new(0, -1.05, 0), Art.meadow, 26)
	ground(
		m,
		"Square",
		Vector3.new(SQUARE, 0.4, SQUARE),
		Vector3.new(0, -0.1, 0),
		Art.cobbles,
		14,
		Color3.fromRGB(176, 164, 146)
	)
	ground(
		m,
		"Road",
		Vector3.new(14, 0.3, 112),
		Vector3.new(0, -0.1, SQUARE / 2 + 54),
		Art.lane,
		14,
		Color3.fromRGB(214, 186, 134)
	)
	ground(
		m,
		"Road",
		Vector3.new(14, 0.3, 14),
		Vector3.new(0, -0.1, -SQUARE / 2 - 6),
		Art.lane,
		14,
		Color3.fromRGB(214, 186, 134)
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
			Color3.fromRGB(84 + (i % 3) * 8, 130 + (i % 3) * 8, 72),
			Enum.PartType.Ball
		)
	end

	-- the fountain in the middle of the square
	put(m, "t_fountain", CFrame.new(ORIGIN) * CFrame.Angles(0, math.rad(160), 0)) -- the frog greets arrivals
	blocker(
		m,
		Vector3.new(2.6, 16.4, 16.4),
		CFrame.new(ORIGIN + Vector3.new(0, 1.3, 0)) * UP,
		Enum.PartType.Cylinder
	)
	blocker(
		m,
		Vector3.new(12, 3.4, 3.4),
		CFrame.new(ORIGIN + Vector3.new(0, 6, 0)) * UP,
		Enum.PartType.Cylinder
	)

	-- houses around the square, fronts facing in; gaps for the two roads
	local plans: { Plan } = {
		{ ground = "t_ground1", upper = "t_upper1", roof = "t_roof1", w = 20, d = 15 },
		{ ground = "t_ground2", upper = "t_upper2", roof = "t_roof2", w = 20, d = 15 },
		{ ground = "t_ground1", upper = "t_upper1", roof = "t_roof2", w = 20, d = 15 },
		{ ground = "t_ground2", upper = "t_upper2", roof = "t_roof1", w = 20, d = 15 },
		{ ground = "t_ground1", upper = nil, roof = "t_roof2", w = 20, d = 15 },
		{ ground = "t_ground2", upper = nil, roof = "t_roof1", w = 20, d = 15 },
	}
	local placements = {
		-- x, z, plan, width
		{ -34, -62, 1, 1.04 },
		{ 34, -62, 2, 1.04 },
		{ -62, -30, 2, 1 },
		{ -62, 2, 5, 0.96 },
		{ -62, 33, 1, 1.06 },
		{ 62, -30, 5, 1 },
		{ 62, 2, 4, 1.04 },
		{ 62, 33, 3, 0.96 },
		{ -34, 62, 6, 1 },
		{ 34, 62, 1, 1.04 },
	}
	for i, h in placements do
		local at = ORIGIN + Vector3.new(h[1], 0, h[2])
		-- the side of the square it stands on decides which way the door faces
		local inward = if math.abs(h[1]) > math.abs(h[2])
			then Vector3.new(-math.sign(h[1]), 0, 0)
			else Vector3.new(0, 0, -math.sign(h[2]))
		-- nothing in this village is quite straight
		local cf = CFrame.lookAt(at, at + inward) * CFrame.Angles(0, math.rad((i * 7 % 5 - 2) * 1.5), 0)
		house(m, "House", cf, plans[h[3]], h[4])
	end
	-- the inn: bigger, across the north road's end, with its name over the door
	local innAt = ORIGIN + Vector3.new(0, 0, -70)
	local innCf = CFrame.lookAt(innAt, innAt + Vector3.zAxis)
	house(m, "Inn", innCf, { ground = "t_inn1", upper = "t_inn2", roof = "t_innroof", w = 30, d = 18 }, 1)
	local innSign = part(
		m,
		"InnSign",
		Vector3.new(15, 2.2, 0.4),
		innCf * CFrame.new(0, 13, -10.6),
		Color3.fromRGB(74, 44, 28)
	)
	innSign.Material = Enum.Material.WoodPlanks
	painted(innSign, "The Lantern's Rest")
	cellar(m, innCf * CFrame.new(9.6, 0, -9.1))

	-- market stalls around the fountain, facing it
	local stalls = {
		{ "stash", "Stash", Vector3.new(-28, 0, -24), 1 },
		{ "merchant", "Merchant", Vector3.new(28, 0, -24), 2 },
		{ "crafter", "Crafter", Vector3.new(36, 0, 10), 3 },
		{ "smith", "Smith", Vector3.new(-36, 0, 10), 4 },
	}
	for _, s in stalls do
		local at = ORIGIN + (s[3] :: Vector3)
		local id, title = s[1] :: string, s[2] :: string
		trade(stall(m, title, at, ORIGIN - at, s[4] :: number), id, title, 9.6)
	end
	do
		local at = ORIGIN + Vector3.new(-22, 0, 32)
		local cf = CFrame.lookAt(at, ORIGIN)
		put(m, "t_board", cf)
		local board = blocker(m, Vector3.new(8, 8, 1.2), cf * CFrame.new(0, 4, 0))
		board.Name = "Party Board"
		trade(board, "party", "Party Board", 7.4)
	end
	do -- abilities and talents (client/BuildUi)
		local at = ORIGIN + Vector3.new(18, 0, 36)
		local cf = CFrame.lookAt(at, ORIGIN)
		put(m, "t_board", cf)
		local board = blocker(m, Vector3.new(8, 8, 1.2), cf * CFrame.new(0, 4, 0))
		board.Name = "Training Board"
		trade(board, "build", "Training Board", 7.4)
	end
	do -- choosing a class (client/ClassUi): the first thing on the right for whoever arrives
		local at = ORIGIN + Vector3.new(19, 0, 6)
		classBook(m, CFrame.lookAt(at, Vector3.new(spawnAt.X, 0, spawnAt.Z)))
	end
	do -- the merchants' quests and the daily ones (client/QuestUi)
		local at = ORIGIN + Vector3.new(-13, 0, -36)
		local cf = CFrame.lookAt(at, ORIGIN)
		put(m, "t_board", cf)
		local board = blocker(m, Vector3.new(8, 8, 1.2), cf * CFrame.new(0, 4, 0))
		board.Name = "Quest Board"
		trade(board, "quests", "Quest Board", 7.4)
	end

	do
		local at = ORIGIN + Vector3.new(-32, 0, 46)
		trophyWall(m, CFrame.lookAt(at, at - Vector3.zAxis))
	end
	if workspace:GetAttribute("Season") == "halloween" then
		for i, p in
			{
				{ -10, 52 },
				{ 10, 52 },
				{ -20, -30 },
				{ 20, -30 },
				{ -8, -50 },
				{ 8, -50 },
				{ -10, 98 },
				{ 10, 98 },
			}
		do
			local at = ORIGIN + Vector3.new(p[1], 0, p[2])
			local cf = CFrame.lookAt(at, ORIGIN + Vector3.new(0, 0, math.clamp(p[2], -20, 30)))
			if i % 2 == 0 then
				Seasonal.pile(m, cf)
			else
				Seasonal.pumpkin(m, cf, 1.2)
			end
		end
	end

	-- trees: round ones in the village, firs further out
	for i, t in
		{
			{ -44, -44 },
			{ 44, -44 },
			{ -46, 46 },
			{ 46, 46 },
			{ -90, -70 },
			{ 95, 80 },
			{ -100, 60 },
			{ 85, -95 },
			{ -24, 104 },
			{ 30, 112 },
			{ -58, 92 },
			{ 60, 100 },
			{ -48, 135 },
			{ 54, 140 },
			{ -110, -10 },
			{ 112, 10 },
			{ -30, -96 },
			{ 26, -100 },
		}
	do
		local near = i <= 4 or i % 3 == 0
		tree(
			m,
			if near then "t_tree" else "t_pine",
			ORIGIN + Vector3.new(t[1], 0, t[2]),
			0.95 + (i * 7 % 4) * 0.12,
			i * 1.3
		)
	end
	for i, b in
		{
			{ -20, -50 },
			{ 20, -50 },
			{ -51, -14 },
			{ 51, -14 },
			{ -51, 18 },
			{ 51, 18 },
			{ -19, 54 },
			{ 19, 54 },
			{ -12, 72 },
			{ 12, 80 },
			{ -13, 122 },
			{ 14, 128 },
		}
	do
		put(
			m,
			"t_bush",
			CFrame.new(ORIGIN + Vector3.new(b[1], 0, b[2])) * CFrame.Angles(0, i * 1.9, 0),
			Vector3.one * (0.8 + (i % 3) * 0.15)
		)
	end
	for _, l in
		-- clear of the arrival spot and its view across the square; the lantern hangs towards the middle
		{ { -24, -6 }, { 24, -6 }, { -10, 42 }, { 26, 30 }, { -9, 66 }, { 9, 66 }, { -9, 110 }, { 9, 110 } }
	do
		local at = ORIGIN + Vector3.new(l[1], 0, l[2])
		lampPost(m, CFrame.lookAt(at, Vector3.new(ORIGIN.X, 0, at.Z)))
	end
	for _, z in { 12.5, -12.5 } do
		local at = ORIGIN + Vector3.new(0, 0, z)
		local cf = CFrame.lookAt(at, at + Vector3.new(0, 0, z)) -- backs to the water
		put(m, "t_bench", cf)
		blocker(m, Vector3.new(6.4, 1.9, 2), cf * CFrame.new(0, 0.95, 0))
	end
	put(m, "t_well", CFrame.new(ORIGIN + Vector3.new(38, 0, 38)) * CFrame.Angles(0, 0.7, 0))
	blocker(
		m,
		Vector3.new(9, 6, 6),
		CFrame.new(ORIGIN + Vector3.new(38, 4.5, 38)) * UP,
		Enum.PartType.Cylinder
	)
	local cart = CFrame.new(ORIGIN + Vector3.new(-42, 0, -9)) * CFrame.Angles(0, math.rad(20), 0)
	put(m, "t_cart", cart)
	blocker(m, Vector3.new(6.4, 5, 7.4), cart * CFrame.new(0, 2.5, 0))
	for i, c in
		{
			{ "d_crates", 40, -19 },
			{ "d_barrel", -44, 20 },
			{ "d_barrel", -45, 23.4 },
			{ "d_crates", 15, -55 },
		}
	do
		Props.place(
			m,
			c[1] :: string,
			CFrame.new(ORIGIN + Vector3.new(c[2] :: number, 0, c[3] :: number)) * CFrame.Angles(0, i * 0.7, 0),
			{ centred = true, solid = true }
		)
	end
	for _, x in { -13, 13 } do
		for z = 82, 130, 8 do
			local cf = CFrame.new(ORIGIN + Vector3.new(x, 0, z))
				* CFrame.Angles(0, math.sign(x) * math.pi / 2, 0)
			put(m, "t_fence", cf)
			blocker(m, Vector3.new(8, 4, 0.8), cf * CFrame.new(0, 2, 0))
		end
	end

	-- where raids start, at the end of the south road
	mansion(m, ORIGIN + Vector3.new(0, 0, SQUARE / 2 + 112), -Vector3.zAxis)

	-- arrive beside the fountain, looking across the square to the stalls; the mansion road is behind you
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
