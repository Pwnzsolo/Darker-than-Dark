--!strict
-- Code-built greybox raid map for R1 playtests, so the whole prototype lives in Git and needs no
-- uploaded assets (D-023). The room arrangement comes from Core/Layout (seeded), and this file turns
-- it into walls, doorways, lights, chests, monster spawns, exits and dressing.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lights = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Lights"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Floors = require(Shared:WaitForChild("Floors"))
local Layout = require(Shared:WaitForChild("Core"):WaitForChild("Layout"))
local Dungeons = require(Shared:WaitForChild("Core"):WaitForChild("Dungeons"))
local Art = require(Shared:WaitForChild("Art"))
local Db = require(Shared:WaitForChild("Data"):WaitForChild("Db"))
local Pressure = require(Shared:WaitForChild("Core"):WaitForChild("Pressure"))
local Season = require(Shared:WaitForChild("Core"):WaitForChild("Season"))
local SeasonFloors = require(Shared:WaitForChild("SeasonFloors"))
local Seasonal = require(script.Parent:WaitForChild("Seasonal"))
local Props = require(script.Parent:WaitForChild("Props"))
local Perils = require(Shared:WaitForChild("Core"):WaitForChild("Perils"))
local ShrineModels = require(script.Parent:WaitForChild("ShrineModels"))
local function gen(name: string, from: string?): any
	return (require :: any)(
		Shared:WaitForChild("Data"):WaitForChild("Generated"):WaitForChild(from or "World"):WaitForChild(name)
	)
end

local Greybox = {}

local WALL_H = 14
local WALL_T = 2
-- No shooters in the rooms next to an entrance, so nobody is shot as they arrive: these stand in for them.
local NEAR_ENTRANCE: { [string]: string } = {
	en_bonewright = "en_hollowed",
	en_goblin_archer = "en_goblin",
	en_imp = "en_geode",
}
-- And no big ones, where the floor is a gentle one (floor_pressure.csv): these come in their place.
local INSTEAD_OF_BIG: { [string]: string } = {
	en_werewolf = "en_thrall",
	en_vampire = "en_thrall",
}

-- The floor being built: `use` switches these before each one.
local look: Floors.Floor = Floors[1]
local STONE = look.wall
local FLOOR = look.floor

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3?,
	material: Enum.Material?
)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color or STONE
	p.Material = material or look.wallMaterial
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Decoration only: nothing collides with it or hits it.
local function deco(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	m: Enum.Material?
)
	local p = part(parent, name, size, cf, color, m or Enum.Material.SmoothPlastic)
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	return p
end

-- Our own furniture for each style of floor: the same jobs, different pieces. A style without a kit, or whose
-- pieces are not uploaded yet, falls back to plain shapes.
type Kit = {
	foot: string, -- along the bottom of a wall, `footWide` studs a piece
	footWide: number,
	footEvery: number, -- about how wide each copy is stretched to
	top: string, -- along the top of a wall
	topWide: number,
	topDrop: number, -- how far its underside hangs below the ceiling
	arch: string,
	pillar: string,
	paper: string,
	paperTint: Color3,
	paperSize: number,
	ground: string,
	groundTint: Color3,
	groundSize: number,
}
local KITS: { [string]: Kit } = {
	mansion = {
		foot = "panelling",
		footWide = 5,
		footEvery = 6.5,
		top = "cornice",
		topWide = 8,
		topDrop = 1.6,
		arch = "doorcase",
		pillar = "pillar",
		paper = Art.wallpaper,
		paperTint = Color3.fromRGB(150, 150, 165), -- quieter than the furniture
		paperSize = 2.75,
		ground = Art.parquet,
		groundTint = Color3.new(1, 1, 1),
		groundSize = 8,
	},
	dungeon = {
		foot = "d_base",
		footWide = 10,
		footEvery = 10,
		top = "d_beam",
		topWide = 10,
		topDrop = 1.9,
		arch = "d_arch",
		pillar = "d_pillar",
		paper = Art.masonry,
		paperTint = Color3.fromRGB(142, 156, 172),
		paperSize = 9,
		ground = Art.flagstones,
		groundTint = Color3.fromRGB(158, 156, 164),
		groundSize = 12,
	},
	depths = {
		foot = "c_base",
		footWide = 10,
		footEvery = 10,
		top = "c_top",
		topWide = 10,
		topDrop = 2.6,
		arch = "c_arch",
		pillar = "c_pillar",
		paper = Art.basalt,
		paperTint = Color3.fromRGB(150, 146, 172),
		paperSize = 12,
		ground = Art.crust,
		groundTint = Color3.fromRGB(168, 158, 184),
		groundSize = 16,
	},
}
local kit: Kit? = nil

local function use(floor: Floors.Floor)
	look = floor
	STONE, FLOOR = floor.wall, floor.floor
	kit = KITS[floor.style]
	if kit and not (Props.has(kit.foot) and Props.has(kit.top)) then
		kit = nil
	end
end

-- Our mouldings and wall pattern on both faces of a wall; the footing only when the wall reaches the floor.
local function dressWall(parent: Instance, w: BasePart, cf: CFrame, long: number, footed: boolean, k: Kit)
	local top = w.Size.Y / 2
	for _, turn in { 0, 180 } do
		local face = cf * CFrame.Angles(0, math.rad(turn), 0) * CFrame.new(0, 0, -WALL_T / 2)
		local function row(name: string, unit: number, wide: number, y: number)
			local n = math.max(1, math.round(long / unit))
			for i = 1, n do
				Props.place(parent, name, face * CFrame.new(-long / 2 + (i - 0.5) * long / n, y, 0), {
					stretch = Vector3.new(long / n / wide, 1, 1),
					shadow = false,
				})
			end
		end
		if footed then
			row(k.foot, k.footEvery, k.footWide, -top)
		end
		row(k.top, 10, k.topWide, top - k.topDrop)
	end
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local paper = Instance.new("Texture")
		paper.Texture = k.paper
		paper.Face = side
		paper.Color3 = k.paperTint
		paper.StudsPerTileU, paper.StudsPerTileV = k.paperSize, k.paperSize
		paper.Parent = w
	end
end

-- A barred hole low in the wall, with eyes behind it.
local function grate(parent: Instance, pos: Vector3, facing: Vector3)
	local at = Vector3.new(pos.X, 0, pos.Z)
	Props.place(parent, "d_grate", CFrame.lookAt(at, at + facing))
end

-- Things in the depths shine: crystals cold, lava warm.
local function glow(parent: Instance, name: string, at: CFrame, centred: boolean): BasePart?
	local p = Props.place(parent, name, at, { centred = centred, solid = centred })
	if p then
		local l = Instance.new("PointLight")
		l.Name = "Light"
		l.Color = if name == "c_blue"
			then Color3.fromRGB(90, 210, 255)
			elseif name == "c_violet" then Color3.fromRGB(196, 110, 255)
			else Color3.fromRGB(255, 130, 50)
		l.Brightness, l.Range, l.Shadows = 3, 18, false
		local lamp = deco(parent, "Glow", Vector3.one * 0.2, at * CFrame.new(0, 2.5, -2.6), l.Color)
		lamp.Transparency = 1
		l.Parent = lamp
	end
	return p
end

-- Lava breaking through an outside wall.
local function lavafall(parent: Instance, pos: Vector3, facing: Vector3)
	local at = Vector3.new(pos.X, 0, pos.Z)
	glow(parent, "c_fall", CFrame.lookAt(at, at + facing), false)
end

-- Where a doorway's door hangs: on the floor in the middle of it, X along the wall. DoorService builds the door.
local function doorway(parent: Instance, at: CFrame, width: number)
	local spot = part(parent, "Doorway", Vector3.new(1, 1, 1), at * CFrame.new(0, 0.5, 0))
	spot.Transparency = 1
	spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
	spot:SetAttribute("Width", width)
	spot:SetAttribute("Height", WALL_H - 4)
	spot:SetAttribute("Style", look.style)
	CollectionService:AddTag(spot, "Doorway")
end

-- A wall segment from a to b (on the floor plane) with an optional centred doorway.
local function wall(parent: Instance, a: Vector3, b: Vector3, door: number?, doorAt: number?)
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local function seg(from: number, to: number)
		if to - from < 0.5 then
			return
		end
		local mid = a + dir * ((from + to) / 2) + Vector3.new(0, WALL_H / 2, 0)
		local cf = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0)
		local w = part(parent, "Wall", Vector3.new(to - from, WALL_H, WALL_T), cf)
		local long = to - from
		if kit then
			dressWall(parent, w, cf, long, true, kit)
			return
		end
		if look.panel then
			deco(
				parent,
				"Panel",
				Vector3.new(long, 3.6, WALL_T + 0.3),
				cf * CFrame.new(0, 1.8 - WALL_H / 2, 0),
				look.panel,
				Enum.Material.Wood
			)
			deco(
				parent,
				"Rail",
				Vector3.new(long, 0.3, WALL_T + 0.6),
				cf * CFrame.new(0, 3.75 - WALL_H / 2, 0),
				look.trim
			)
		end
		deco(
			parent,
			"Cornice",
			Vector3.new(long, 0.7, WALL_T + 0.6),
			cf * CFrame.new(0, WALL_H / 2 - 0.35, 0),
			look.trim
		)
	end
	if door and door > 0 then
		local at = doorAt or len / 2 -- middle of the doorway, measured from a
		seg(0, at - door / 2)
		seg(at + door / 2, len)
		local mid = a + dir * at + Vector3.new(0, WALL_H - 2, 0)
		local lintel = part(
			parent,
			"Lintel",
			Vector3.new(door, 4, WALL_T),
			CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0)
		)
		-- door frame
		local floorCf = CFrame.lookAt(a + dir * at, a + dir * at + dir) * CFrame.Angles(0, math.rad(90), 0)
		doorway(parent, floorCf, door)
		if
			kit
			and Props.place(parent, kit.arch, floorCf, {
				centred = true,
				stretch = Vector3.new(door / 8, 1, 1),
			})
		then
			dressWall(parent, lintel, lintel.CFrame, door, false, kit)
			return
		end
		local frame = look.panel or look.trim
		local cf = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0)
		deco(parent, "Cornice", Vector3.new(door, 0.7, WALL_T + 0.6), cf * CFrame.new(0, 1.65, 0), look.trim)
		deco(
			parent,
			"DoorTop",
			Vector3.new(door + 1.4, 0.8, WALL_T + 0.8),
			cf * CFrame.new(0, -2, 0),
			frame,
			Enum.Material.Wood
		)
		for _, side in { -1, 1 } do
			deco(
				parent,
				"DoorPost",
				Vector3.new(0.7, WALL_H - 4, WALL_T + 0.8),
				cf * CFrame.new(side * (door / 2 + 0.35), -WALL_H / 2, 0),
				frame,
				Enum.Material.Wood
			)
		end
	else
		seg(0, len)
	end
end

-- A chest model: planked body, domed lid, iron bands and a lock plate. Tagged as a loot container. A `safe` one is
-- never trapped or a mimic (ChestService decides about the others, so nothing here gives it away).
-- `boss`: this is the hoard that boss guards, sealed until it falls (BossService).
local function chest(
	parent: Instance,
	pos: Vector3,
	large: boolean,
	yaw: number?,
	layer: number?,
	safe: boolean?,
	boss: string?,
	plain: boolean?
)
	local w, h, d = if large then 4.6 else 3.4, if large then 2.4 else 1.9, if large then 2.8 else 2.2
	local model = Instance.new("Model")
	model.Name = if large then "LargeChest" else "Chest"
	model:SetAttribute("Layer", layer) -- deeper floors hold better loot
	model:SetAttribute("Safe", safe)
	model:SetAttribute("Plain", plain) -- known to be harmless: no looking it over (ChestService)
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local wood = if boss
		then Color3.fromRGB(64, 46, 92)
		elseif large then Color3.fromRGB(150, 74, 150)
		else Color3.fromRGB(176, 112, 62)
	local iron = Color3.fromRGB(240, 190, 84)
	local body = part(
		model,
		"Body",
		Vector3.new(w, h, d),
		base * CFrame.new(0, h / 2, 0),
		wood,
		Enum.Material.WoodPlanks
	)
	local lid = part(
		model,
		"Lid",
		Vector3.new(d, w, d),
		base * CFrame.new(0, h, 0) * CFrame.Angles(0, 0, math.rad(90)),
		wood,
		Enum.Material.WoodPlanks
	)
	lid.Shape = Enum.PartType.Cylinder
	lid.Size = Vector3.new(w, d * 0.9, d)
	lid.CFrame = base * CFrame.new(0, h, 0)
	for _, x in { -w / 2 + 0.35, w / 2 - 0.35, if large then 0 else nil } do
		if x then
			part(
				model,
				"Band",
				Vector3.new(0.22, h + 0.06, d + 0.08),
				base * CFrame.new(x, h / 2, 0),
				iron,
				Enum.Material.Metal
			)
			local band = part(
				model,
				"LidBand",
				Vector3.new(0.22, d * 0.92, d * 1.02),
				base * CFrame.new(x, h, 0),
				iron,
				Enum.Material.Metal
			)
			band.Shape = Enum.PartType.Cylinder
			band.CFrame = base * CFrame.new(x, h, 0)
		end
	end
	part(
		model,
		"Lock",
		Vector3.new(0.5, 0.6, 0.15),
		base * CFrame.new(0, h - 0.2, -d / 2 - 0.06),
		Color3.fromRGB(255, 236, 150),
		Enum.Material.Metal
	)
	for _, p in model:GetChildren() do
		(p :: BasePart).CanCollide = p == body
	end
	model.PrimaryPart = body
	model:SetAttribute("Title", if large then "Iron-bound chest" else "Chest")
	model:SetAttribute("LootTable", if large then "lt_container_large" else "lt_container_small")
	model:SetAttribute("SourceTier", if large then "container_large" else "container_small")
	if boss then
		model.Name = "Hoard"
		model:SetAttribute("Title", "The hoard")
		model:SetAttribute("LootTable", "lt_sealed_cache")
		model:SetAttribute("SourceTier", "sealed_cache")
		model:SetAttribute("Sealed", boss)
	end
	model.Parent = parent
	CollectionService:AddTag(model, "LootContainer")
end

-- Dungeon dressing ------------------------------------------------------------------------------

local function pillar(parent: Instance, pos: Vector3)
	if kit and Props.place(parent, kit.pillar, CFrame.new(pos), { centred = true, solid = true }) then
		return
	end
	part(parent, "PillarBase", Vector3.new(3.4, 1, 3.4), CFrame.new(pos + Vector3.new(0, 0.5, 0)), look.trim)
	local shaft = part(
		parent,
		"Pillar",
		Vector3.new(WALL_H - 2, 2.4, 2.4),
		CFrame.new(pos + Vector3.new(0, WALL_H / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		look.pillar,
		Enum.Material.SmoothPlastic
	)
	shaft.Shape = Enum.PartType.Cylinder
	part(
		parent,
		"PillarCap",
		Vector3.new(3.4, 1, 3.4),
		CFrame.new(pos + Vector3.new(0, WALL_H - 0.5, 0)),
		look.trim
	)
end

local rubbleSeed = 7
local function rnd(): number
	rubbleSeed = (rubbleSeed * 1103515245 + 12345) % 2147483648
	return rubbleSeed / 2147483648
end

local function rubble(parent: Instance, pos: Vector3)
	local turned = CFrame.new(pos) * CFrame.Angles(0, rnd() * 6, 0)
	if look.style == "dungeon" and Props.place(parent, "d_rubble", turned, { centred = true }) then
		return
	end
	if look.style == "depths" and glow(parent, "c_violet", turned, true) then
		return
	end
	for _ = 1, 6 do
		local sz = 0.4 + rnd() * 1.1
		local offset = Vector3.new((rnd() - 0.5) * 3, sz / 2 - 0.1, (rnd() - 0.5) * 3)
		local r = part(
			parent,
			"Rubble",
			Vector3.new(sz, sz * 0.7, sz * 1.1),
			CFrame.new(pos + offset) * CFrame.Angles(rnd() * 3, rnd() * 3, rnd() * 3),
			STONE:Lerp(Color3.new(), rnd() * 0.3),
			look.wallMaterial
		)
		r.CanCollide = false
	end
end

local function barrel(parent: Instance, pos: Vector3)
	if
		look.style == "dungeon"
		and Props.place(parent, "d_barrel", CFrame.new(pos), { centred = true, solid = true })
	then
		return
	end
	local b = part(
		parent,
		"Barrel",
		Vector3.new(3, 2.2, 2.2),
		CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(112, 80, 50),
		Enum.Material.WoodPlanks
	)
	b.Shape = Enum.PartType.Cylinder
	for _, y in { 0.5, 2.5 } do
		local hoop = part(
			parent,
			"Hoop",
			Vector3.new(0.18, 2.3, 2.3),
			CFrame.new(pos + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(40, 38, 36),
			Enum.Material.Metal
		)
		hoop.Shape = Enum.PartType.Cylinder
		hoop.CanCollide = false
	end
end

local function banner(parent: Instance, pos: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(pos, pos + facing)
	if look.style == "mansion" and Props.place(parent, "portrait", cf * CFrame.new(0, -1.6, 0)) then
		return
	end
	if look.style == "dungeon" and Props.place(parent, "d_banner", cf * CFrame.new(0, -1.4, 0)) then
		return
	end
	if look.style == "depths" and glow(parent, "c_face", cf * CFrame.new(0, -pos.Y, 0), false) then
		return
	end
	local cloth = part(
		parent,
		"Banner",
		Vector3.new(2.6, 5, 0.1),
		cf * CFrame.new(0, 0, -0.1),
		look.banner,
		Enum.Material.SmoothPlastic
	)
	cloth.CanCollide = false
	part(
		parent,
		"BannerRod",
		Vector3.new(3.2, 0.2, 0.2),
		cf * CFrame.new(0, 2.6, -0.2),
		look.trim,
		Enum.Material.Metal
	).CanCollide =
		false
end

-- Mansion furniture ------------------------------------------------------------------------------

local WOOD = Color3.fromRGB(128, 78, 56)
local BOOKS = {
	Color3.fromRGB(214, 74, 88),
	Color3.fromRGB(82, 156, 214),
	Color3.fromRGB(242, 186, 74),
	Color3.fromRGB(98, 180, 122),
	Color3.fromRGB(158, 104, 210),
}

-- A free-standing bookcase, books on both sides.
local function bookcase(parent: Instance, pos: Vector3)
	local base = CFrame.new(pos)
	if Props.place(parent, "bookcase", base, { solid = true }) then
		Props.place(parent, "bookcase", base * CFrame.Angles(0, math.pi, 0), { solid = true }) -- back to back
		return
	end
	part(parent, "Bookcase", Vector3.new(6, 8, 1), base * CFrame.new(0, 4, 0), WOOD, Enum.Material.Wood)
	for _, x in { -3, 3 } do
		deco(parent, "Side", Vector3.new(0.4, 8.2, 2.2), base * CFrame.new(x, 4.1, 0), WOOD)
	end
	for shelf = 0, 4 do
		deco(parent, "Shelf", Vector3.new(6.2, 0.3, 2.2), base * CFrame.new(0, 0.15 + shelf * 2, 0), WOOD)
	end
	for shelf = 0, 3 do
		for _, side in { -1, 1 } do
			local x = -2.6
			while x < 2 do
				local wide = 0.7 + rnd() * 0.9
				local tall = 1.1 + rnd() * 0.45
				deco(
					parent,
					"Books",
					Vector3.new(wide - 0.08, tall, 0.45),
					base * CFrame.new(x + wide / 2, 0.3 + shelf * 2 + tall / 2, side * 0.72),
					BOOKS[1 + math.floor(rnd() * #BOOKS) % #BOOKS]
				)
				x += wide
			end
		end
	end
end

-- A small table, 3 studs high like a barrel, so the candles on it sit right.
local function sideTable(parent: Instance, pos: Vector3)
	if Props.place(parent, "side_table", CFrame.new(pos), { centred = true, solid = true }) then
		return
	end
	part(
		parent,
		"Table",
		Vector3.new(3, 0.4, 3),
		CFrame.new(pos + Vector3.new(0, 2.8, 0)),
		WOOD,
		Enum.Material.Wood
	)
	part(parent, "TableLeg", Vector3.new(0.7, 2.6, 0.7), CFrame.new(pos + Vector3.new(0, 1.3, 0)), look.trim)
	deco(parent, "TableFoot", Vector3.new(1.8, 0.3, 1.8), CFrame.new(pos + Vector3.new(0, 0.15, 0)), WOOD)
end

local function clock(parent: Instance, pos: Vector3, facing: Vector3)
	local base = CFrame.lookAt(pos, pos + facing)
	if Props.place(parent, "clock", base, { solid = true }) then
		return
	end
	part(parent, "Clock", Vector3.new(2.2, 8, 1.6), base * CFrame.new(0, 4, 0), WOOD, Enum.Material.Wood)
	deco(parent, "ClockTop", Vector3.new(2.7, 0.6, 2), base * CFrame.new(0, 8.2, 0), look.trim)
	deco(
		parent,
		"ClockCase",
		Vector3.new(1.2, 3.6, 0.1),
		base * CFrame.new(0, 3, -0.82),
		Color3.fromRGB(70, 46, 60)
	)
	deco(parent, "Pendulum", Vector3.new(0.16, 2.4, 0.1), base * CFrame.new(0, 3.3, -0.88), look.trim)
	local face = deco(
		parent,
		"ClockFace",
		Vector3.new(0.12, 1.6, 1.6),
		base * CFrame.new(0, 6.5, -0.84),
		Color3.fromRGB(250, 240, 214)
	)
	face.Shape = Enum.PartType.Cylinder
	face.CFrame = base * CFrame.new(0, 6.5, -0.84) * CFrame.Angles(0, math.rad(90), 0)
	deco(
		parent,
		"Hand",
		Vector3.new(0.1, 0.65, 0.08),
		base * CFrame.new(0, 6.75, -0.94),
		Color3.fromRGB(50, 40, 60)
	)
	deco(
		parent,
		"Hand",
		Vector3.new(0.45, 0.1, 0.08),
		base * CFrame.new(-0.2, 6.5, -0.94),
		Color3.fromRGB(50, 40, 60)
	)
end

-- A tall moonlit window on an outside wall; `pos` is on the wall's face at mid height.
local function window(parent: Instance, pos: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(pos, pos + facing)
	if Props.place(parent, "window", cf * CFrame.new(0, -pos.Y, 0), { shadow = false }) then
		return
	end
	deco(parent, "WindowFrame", Vector3.new(5, 7.4, 0.3), cf, look.trim)
	for _, x in { -1.1, 1.1 } do
		for _, y in { -1.65, 1.65 } do
			deco(
				parent,
				"Pane",
				Vector3.new(1.9, 3, 0.36),
				cf * CFrame.new(x, y, 0),
				Color3.fromRGB(132, 168, 240),
				Enum.Material.Neon
			)
		end
	end
	for _, x in { -3.1, 3.1 } do
		deco(parent, "Curtain", Vector3.new(1.5, 8.4, 0.5), cf * CFrame.new(x, 0, -0.1), look.banner)
	end
	deco(parent, "CurtainRod", Vector3.new(8.4, 0.3, 0.7), cf * CFrame.new(0, 4.3, -0.1), look.trim)
end

-- Our carved chandelier around the working light: keeps the light and its flames, and drops the plain ring.
local CANDLES, CANDLE_R, CANDLE_Y = 8, 2.35, 1.35 -- as sculpted (tools/models/pieces.py)
local function dressChandelier(light: Model, ceiling: Vector3)
	local piece = Props.place(light, "chandelier", CFrame.new(ceiling), { centred = true, shadow = false })
	if not piece then
		return
	end
	piece.CFrame -= Vector3.new(0, piece.Size.Y, 0) -- hangs from the ceiling
	local hub = piece.Position.Y - piece.Size.Y / 2 + 0.5
	local flames: { BasePart } = {}
	for _, p in light:GetChildren() do
		if p:IsA("BasePart") and p ~= piece and p.Name ~= "Switch" then -- (LightService's)
			if p.Name ~= "Flame" then
				p:Destroy()
			elseif p.Transparency < 1 then
				table.insert(flames, p)
			end
		end
	end
	for i = 1, CANDLES do
		local f = flames[i]
		if not f and flames[1] then
			f = flames[1]:Clone()
			f.Parent = light
		end
		if f then
			local a = i * 2 * math.pi / CANDLES
			f.Size = Vector3.new(0.2, 0.42, 0.2)
			f.CFrame = CFrame.new(
				ceiling.X + math.sin(a) * CANDLE_R,
				hub + CANDLE_Y,
				ceiling.Z + math.cos(a) * CANDLE_R
			)
		end
	end
end

-- Builds the raid map from a Core/Layout description (K-1): a seeded arrangement of rooms, halls,
-- doors, spawns, exits, monster packs and chests. Seed and size come from Config (LayoutSeed 0 = new
-- map every server).
-- A stairwell in the middle of a room: a hole in the floor, steps down into the next floor's light, a railing
-- round it, and a sign. Whoever walks to the bottom is taken down (FloorService). Steps go down towards +z.
local WELL = Vector3.new(10, 12, 16) -- the hole: width, depth, length

local function stairwell(parent: Instance, centre: Vector3, layer: number)
	local below = SeasonFloors.now(layer + 1)
	local w, depth, long = WELL.X, WELL.Y, WELL.Z
	local wood = (look.panel or Color3.fromRGB(104, 70, 46)):Lerp(Color3.new(0, 0, 0), 0.15)
	-- old cellar stone below the floor, whatever the rooms above look like
	local stone = Color3.fromRGB(116, 122, 138)
	local function lay(p: BasePart, image: string, size: number, faces: { Enum.NormalId })
		for _, face in faces do
			local t = Instance.new("Texture")
			t.Texture = image
			t.Face = face
			t.Color3 = Color3.fromRGB(176, 178, 190)
			t.StudsPerTileU, t.StudsPerTileV = size, size
			t.Parent = p
		end
	end
	local N = Enum.NormalId
	local function side(size: Vector3, at: Vector3, face: Enum.NormalId)
		local p = part(parent, "WellWall", size, CFrame.new(centre + at), stone, Enum.Material.SmoothPlastic)
		lay(p, Art.masonry, 7, { face })
	end
	side(Vector3.new(1, depth, long + 2), Vector3.new(-w / 2 - 0.5, -depth / 2 - 0.05, 0), N.Right)
	side(Vector3.new(1, depth, long + 2), Vector3.new(w / 2 + 0.5, -depth / 2 - 0.05, 0), N.Left)
	side(Vector3.new(w, depth, 1), Vector3.new(0, -depth / 2 - 0.05, -long / 2 - 0.5), N.Back)
	side(Vector3.new(w, depth, 1), Vector3.new(0, -depth / 2 - 0.05, long / 2 + 0.5), N.Front)
	local base = part(
		parent,
		"WellFloor",
		Vector3.new(w + 2, 1, long + 2),
		CFrame.new(centre + Vector3.new(0, -depth - 0.5, 0)),
		stone,
		Enum.Material.SmoothPlastic
	)
	lay(base, Art.flagstones, 10, { N.Top })
	-- the steps are for looks; feet follow a smooth slope along their edges
	local STEPS, run = 10, long - 4
	for i = 1, STEPS - 1 do
		local top = -depth * i / STEPS
		local step = deco(
			parent,
			"Step",
			Vector3.new(w, depth + top, run / STEPS + 0.1),
			CFrame.new(centre + Vector3.new(0, (top - depth) / 2, -long / 2 + (i - 0.5) * run / STEPS)),
			stone
		)
		lay(step, Art.masonry, 7, { N.Back })
		lay(step, Art.flagstones, 10, { N.Top })
		-- a worn, rounded lip that catches the light
		local lip = deco(
			parent,
			"StepLip",
			Vector3.new(w, 0.3, 0.3),
			CFrame.new(centre + Vector3.new(0, top - 0.13, -long / 2 + i * run / STEPS + 0.05)),
			stone:Lerp(Color3.new(1, 1, 1), 0.06)
		)
		lip.Shape = Enum.PartType.Cylinder
	end
	local from, to = Vector3.new(0, 0, -long / 2), Vector3.new(0, -depth, -long / 2 + run)
	local slope = part(
		parent,
		"StairSlope",
		Vector3.new(w, 1, (to - from).Magnitude),
		CFrame.lookAt(centre + (from + to) / 2, centre + to) * CFrame.new(0, -0.5, 0)
	)
	slope.Transparency = 1
	slope.CanQuery = false
	-- the railing: a hand rail on turned posts, on the three sides nobody should fall in from
	local function post(x: number, z: number, big: boolean)
		local h, r = if big then 3.7 else 2.9, if big then 0.75 else 0.32
		local p = part(
			parent,
			"RailPost",
			Vector3.new(h, r, r),
			CFrame.new(centre + Vector3.new(x, h / 2, z)) * CFrame.Angles(0, 0, math.pi / 2),
			wood,
			Enum.Material.Wood
		)
		p.Shape = Enum.PartType.Cylinder
		if big then
			local knob = part(
				parent,
				"RailKnob",
				Vector3.one * 0.95,
				CFrame.new(centre + Vector3.new(x, h + 0.3, z)),
				look.trim,
				Enum.Material.SmoothPlastic
			)
			knob.Shape = Enum.PartType.Ball
		else
			local ring = deco(
				parent,
				"RailRing",
				Vector3.one * 0.55,
				CFrame.new(centre + Vector3.new(x, h * 0.55, z)),
				wood,
				Enum.Material.Wood
			)
			ring.Shape = Enum.PartType.Ball
		end
	end
	local function rail(size: Vector3, at: Vector3)
		part(parent, "Rail", size, CFrame.new(centre + at), wood, Enum.Material.Wood)
		part(
			parent,
			"RailFoot",
			Vector3.new(size.X, 0.3, size.Z),
			CFrame.new(centre + Vector3.new(at.X, 0.15, at.Z)),
			wood,
			Enum.Material.Wood
		)
	end
	local z0, z1 = -long / 2, long / 2 + 0.5
	for _, x in { -w / 2 - 0.5, w / 2 + 0.5 } do
		rail(Vector3.new(0.6, 0.35, z1 - z0), Vector3.new(x, 3, (z0 + z1) / 2))
		post(x, z0, true)
		post(x, z1, true)
		for i = 1, 8 do
			post(x, z0 + i * (z1 - z0) / 9, false)
		end
	end
	rail(Vector3.new(w + 1, 0.35, 0.6), Vector3.new(0, 3, z1))
	for i = 1, 5 do
		post(-w / 2 - 0.5 + i * (w + 1) / 6, z1, false)
	end
	-- at the bottom, the next floor's own archway, dark inside and lit in its colour
	local wallAt = centre + Vector3.new(0, -depth, long / 2)
	local under = KITS[below.style]
	if under and Props.has(under.arch) then
		Props.place(parent, under.arch, CFrame.lookAt(wallAt, wallAt - Vector3.zAxis), {
			centred = true,
			stretch = Vector3.new(0.9, 0.88, 1),
		})
	end
	deco(
		parent,
		"Beyond",
		Vector3.new(7, 7.4, 0.1),
		CFrame.new(wallAt + Vector3.new(0, 3.7, -0.06)),
		below.banner:Lerp(Color3.new(0, 0, 0), 0.88)
	)
	local lamp = deco(
		parent,
		"WellGlow",
		Vector3.one * 0.2,
		CFrame.new(wallAt + Vector3.new(0, 4, -2.5)),
		below.banner
	)
	lamp.Transparency = 1
	local l = Instance.new("PointLight")
	l.Name = "Light"
	l.Color, l.Range, l.Brightness, l.Shadows = below.banner, 18, 5, false
	l.Parent = lamp
	-- a wooden sign on the railing's far side, facing whoever comes to the steps
	local board = part(
		parent,
		"StairSign",
		Vector3.new(7.4, 1.5, 0.3),
		CFrame.new(centre + Vector3.new(0, 4.4, z1)),
		wood,
		Enum.Material.Wood
	)
	for _, x in { -2.6, 2.6 } do
		part(
			parent,
			"SignPost",
			Vector3.new(0.35, 1.4, 0.35),
			CFrame.new(centre + Vector3.new(x, 3.8, z1)),
			wood,
			Enum.Material.Wood
		)
	end
	for _, face in { N.Front, N.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 60
		g.LightInfluence = 0.3
		g.Parent = board
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(0.92, 0.8)
		t.Position = UDim2.fromScale(0.04, 0.1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 232, 180)
		t.Text = below.name
		t.Parent = g
	end
	local zone = part(
		parent,
		"StairZone",
		Vector3.new(w, 6, 5),
		CFrame.new(centre + Vector3.new(0, -depth + 3, long / 2 - 2.5))
	)
	zone.Transparency = 1
	zone.CanCollide, zone.CanQuery, zone.CanTouch = false, false, false
	zone:SetAttribute("Layer", layer)
	CollectionService:AddTag(zone, "StairsDown")
end

-- The ground slab, in up to four pieces round a stairwell's hole. The pattern is laid from each piece's corner,
-- so pieces start on whole tiles to keep it running through.
local function groundSlab(map: Instance, low: Vector3, size: Vector3, hole: Vector3?): ()
	local tile = if kit then kit.groundSize else 4
	local function piece(x0: number, z0: number, x1: number, z1: number)
		if x1 - x0 < 0.1 or z1 - z0 < 0.1 then
			return
		end
		local p = part(
			map,
			"Floor",
			Vector3.new(x1 - x0, 2, z1 - z0),
			CFrame.new(low + Vector3.new((x0 + x1) / 2, -1, (z0 + z1) / 2)),
			FLOOR,
			look.floorMaterial
		)
		if kit then
			p.Material = Enum.Material.SmoothPlastic
			local t = Instance.new("Texture")
			t.Texture = kit.ground
			t.Color3 = kit.groundTint
			t.Face = Enum.NormalId.Top
			t.StudsPerTileU, t.StudsPerTileV = kit.groundSize, kit.groundSize
			-- whichever corner Roblox counts from, both ends' remainders are taken off
			t.OffsetStudsU, t.OffsetStudsV = x0 % tile, z0 % tile
			t.Parent = p
		end
	end
	if not hole then
		piece(0, 0, size.X, size.Z)
		return
	end
	local h = hole - low
	local x0, x1 = h.X - WELL.X / 2, h.X + WELL.X / 2
	local z0, z1 = h.Z - WELL.Z / 2, h.Z + WELL.Z / 2
	piece(0, 0, size.X, z0)
	piece(0, z1, size.X, size.Z)
	piece(0, z0, x0, z1)
	piece(x1, z0, size.X, z1)
end

-- `breathe` is called between pieces of work, so a map built while people play can spread over many frames.
local function buildFloor(
	parent: Instance,
	dungeon: Dungeons.Dungeon,
	layer: number,
	seed: number,
	breathe: () -> ()
)
	use(SeasonFloors.now(layer))
	local depth = Dungeons.depth(dungeon, layer)
	local map = Instance.new("Folder")
	map.Name = "Floor" .. layer
	map.Parent = parent
	-- only the monsters that live on this floor
	local packs = {}
	for _, row in Dungeons.packs(dungeon, gen("LayoutPacks")) do
		if look.enemies[row.enemy] then
			local weight = (look.packs or {} :: { [string]: number })[row.enemy]
			if weight then
				row = table.clone(row)
				row.weight = weight
			end
			table.insert(packs, row)
		end
	end
	local rules = Layout.rules(gen("LayoutRules"), gen("LayoutKinds"), packs)
	rules.p.max_monsters = dungeon.max_monsters
	for param, value in look.rules or {} do
		rules.p[param] = value
	end
	local side = if Config.LayoutSize > 0 then Config.LayoutSize else dungeon.cells
	local layout = Layout.generate(seed, {
		width = side,
		height = side,
		parties = 4,
		rules = rules,
		noLift = layer > 1,
		stairs = depth < dungeon.floors,
		boss = look.boss ~= nil,
		weights = look.weights,
	})
	local cell = layout.cell
	local W, H = layout.width * cell, layout.height * cell
	local origin = Vector3.new((layer - 1) * Config.FloorApart - W / 2, 0, -H / 2) -- layout (0, 0) in world space
	local function world(x: number, z: number, y: number?): Vector3
		return origin + Vector3.new(x, y or 0, z)
	end
	-- for the closing darkness (DarknessService)
	map:SetAttribute("Middle", world(W / 2, H / 2))
	map:SetAttribute("Half", math.max(W, H) / 2)
	map:SetAttribute("Cell", cell)

	local well: Vector3? = nil
	for _, room in layout.rooms do
		if room.kind == "stairs" then
			local x, z = Layout.centre(layout, room)
			well = world(x, z)
		end
	end
	groundSlab(map, origin - Vector3.new(2, 0, 2), Vector3.new(W + 4, 2, H + 4), well)
	local furnished = look.style == "mansion" and kit ~= nil
	local ceiling = part(
		map,
		"Ceiling",
		Vector3.new(W + 4, 2, H + 4),
		CFrame.new(world(W / 2, H / 2, WALL_H + 1)),
		look.ceiling,
		Enum.Material.SmoothPlastic
	)
	ceiling.CastShadow = true

	-- which room owns each grid cell
	local owner: { [string]: number } = {}
	for _, r in layout.rooms do
		for gx = r.x, r.x + r.w - 1 do
			for gz = r.z, r.z + r.d - 1 do
				owner[gx .. "," .. gz] = r.id
			end
		end
	end
	local function ownerAt(gx: number, gz: number): number?
		return owner[gx .. "," .. gz]
	end
	-- a wall on every cell edge between different rooms (or the outside), with that edge's doorway
	local function doorOn(axis: string, line: number, from: number, to: number): Layout.Door?
		for _, d in layout.doors do
			if d.axis == axis and math.abs(d.line - line) < 0.01 and d.at > from and d.at < to then
				return d
			end
		end
		return nil
	end
	for gz = 0, layout.height do
		for gx = 0, layout.width - 1 do
			breathe()
			local a, b = ownerAt(gx, gz - 1), ownerAt(gx, gz)
			if a ~= b or a == nil then
				local x0, x1, z = gx * cell, (gx + 1) * cell, gz * cell
				local d = doorOn("x", z, x0, x1)
				wall(map, world(x0, z), world(x1, z), d and d.width, d and (d.at - x0))
			end
		end
	end
	for gx = 0, layout.width do
		for gz = 0, layout.height - 1 do
			breathe()
			local a, b = ownerAt(gx - 1, gz), ownerAt(gx, gz)
			if a ~= b or a == nil then
				local z0, z1, x = gz * cell, (gz + 1) * cell, gx * cell
				local d = doorOn("z", x, z0, z1)
				wall(map, world(x, z0), world(x, z1), d and d.width, d and (d.at - z0))
			end
		end
	end

	-- the corner entrances, by party: party 1 always arrives at corner 1, on every floor
	local spawnRooms: { [number]: number } = {}
	for corner, id in layout.spawns do
		spawnRooms[id] = corner
	end
	-- rooms one door from an entrance: no archers there, so nobody is shot as they arrive
	local nextToSpawn: { [number]: boolean } = {}
	for _, d in layout.doors do
		if spawnRooms[d.a] then
			nextToSpawn[d.b] = true
		end
		if spawnRooms[d.b] then
			nextToSpawn[d.a] = true
		end
	end
	-- how many doors every room is from the nearest entrance
	local doorsAway: { [number]: number } = {}
	for id in spawnRooms do
		for room, hops in Layout.hops(layout, id) do
			doorsAway[room] = math.min(doorsAway[room] or math.huge, hops)
		end
	end
	local press = Db.pressure[layer]
	local half = cell / 2
	for _, room in layout.rooms do
		breathe()
		local cx, cz = Layout.centre(layout, room)
		local centre = world(cx, cz)
		local theme = look.themes and look.themes[room.theme] or room.theme
		local x0, z0 = room.x * cell, room.z * cell -- low corner, layout space

		if room.kind == "stairs" then
			stairwell(map, centre, layer) -- no rug over the hole
		elseif furnished then
			-- one woven rug to a room, longest side along the room
			local w, d = room.w * cell - 16, room.d * cell - 16
			local turned = d > w
			local long, short = math.max(w, d), math.min(w, d)
			long, short = math.min(long, short * 1.5), math.min(short, long / 1.2)
			local mat = deco(
				map,
				"Rug",
				Vector3.new(long, 0.1, short),
				CFrame.new(centre + Vector3.new(0, 0.05, 0))
					* CFrame.Angles(0, if turned then math.pi / 2 else 0, 0),
				Color3.fromRGB(110, 26, 38),
				Enum.Material.Fabric
			)
			local weave = Instance.new("Decal")
			weave.Texture = Art.rug
			weave.Face = Enum.NormalId.Top
			weave.Parent = mat
			CollectionService:AddTag(mat, "Rug") -- footsteps go soft on it (client/Feel)
		elseif look.carpet then
			local w, d = room.w * cell - 14, room.d * cell - 14
			deco(
				map,
				"CarpetEdge",
				Vector3.new(w, 0.06, d),
				CFrame.new(centre + Vector3.new(0, 0.03, 0)),
				look.trim,
				Enum.Material.SmoothPlastic
			)
			local carpet = deco(
				map,
				"Carpet",
				Vector3.new(w - 1.6, 0.1, d - 1.6),
				CFrame.new(centre + Vector3.new(0, 0.05, 0)),
				look.carpet,
				Enum.Material.SmoothPlastic
			)
			CollectionService:AddTag(carpet, "Rug")
		end
		if look.style == "mansion" or kit then
			local opening = if look.style == "mansion"
				then window
				elseif look.style == "dungeon" then grate
				else lavafall
			for gx = room.x, room.x + room.w - 1 do
				for gz = room.z, room.z + room.d - 1 do
					local mx, mz = (gx + 0.5) * cell, (gz + 0.5) * cell
					if gx == 0 then
						opening(map, world(WALL_T / 2, mz, 8), Vector3.new(1, 0, 0))
					end
					if gz == 0 then
						opening(map, world(mx, WALL_T / 2, 8), Vector3.new(0, 0, 1))
					end
					if gx == layout.width - 1 then
						opening(map, world(W - WALL_T / 2, mz, 8), Vector3.new(-1, 0, 0))
					end
					if gz == layout.height - 1 then
						opening(map, world(mx, H - WALL_T / 2, 8), Vector3.new(0, 0, -1))
					end
				end
			end
		end

		if spawnRooms[room.id] and depth > 1 then
			-- the stairs from above come out here
			local a = part(map, "Arrival", Vector3.new(1, 1, 1), CFrame.new(centre + Vector3.new(0, 0.5, 0)))
			a.Transparency = 1
			a.CanCollide, a.CanQuery, a.CanTouch = false, false, false
			a:SetAttribute("Layer", layer)
			a:SetAttribute("Corner", spawnRooms[room.id])
			CollectionService:AddTag(a, "Arrival")
		elseif spawnRooms[room.id] then
			local sp = Instance.new("SpawnLocation")
			sp.Anchored = true
			sp.Size = Vector3.new(6, 1, 6)
			sp.CFrame = CFrame.new(centre + Vector3.new(0, 0.5, 0))
			sp.Neutral = true
			sp.Duration = 0
			sp.Transparency = 1
			sp.Color = FLOOR
			sp:SetAttribute("Corner", spawnRooms[room.id])
			sp:SetAttribute("Layer", layer)
			CollectionService:AddTag(sp, "RaidEntrance")
			sp.Parent = map
		elseif room.kind == "lift" then
			local lift = part(
				map,
				"LiftPlatform",
				Vector3.new(14, 1, 14),
				CFrame.new(centre + Vector3.new(0, 0.5, 0)),
				Color3.fromRGB(80, 74, 60),
				Enum.Material.DiamondPlate
			)
			lift:SetAttribute("Kind", "lift")
			CollectionService:AddTag(lift, "Extraction")
			Lights.place("brazier_bowl", theme, CFrame.new(centre + Vector3.new(9, 0, 9)), map)
			Lights.place("brazier_bowl", theme, CFrame.new(centre + Vector3.new(-9, 0, -9)), map)
		elseif room.kind == "rope" then
			-- a rope hanging from a shaft in the ceiling, lit by pale light from above
			local rope = part(
				map,
				"Rope",
				Vector3.new(0.5, WALL_H, 0.5),
				CFrame.new(centre + Vector3.new(0, WALL_H / 2, 0)),
				Color3.fromRGB(120, 96, 64),
				Enum.Material.Fabric
			)
			rope.CanCollide = false
			local zone = part(
				map,
				"RopeZone",
				Vector3.new(8, 1, 8),
				CFrame.new(centre + Vector3.new(0, 0.5, 0)),
				Color3.fromRGB(70, 66, 60),
				Enum.Material.Slate
			)
			zone:SetAttribute("Kind", "rope_climb")
			zone:SetAttribute("Layer", layer)
			CollectionService:AddTag(zone, "Extraction")
			Lights.place(
				"hanging_lantern",
				"moonlight",
				CFrame.new(centre + Vector3.new(2.5, WALL_H, 2.5)), -- beside the rope, not through it
				map,
				{ noSound = true }
			)
		end

		if room.kind == "boss" then
			-- the hoard in the middle of a wall, where a hall has no doorway, with fires beside it and pillars around
			local hx, hz = room.w * half, room.d * half
			local wide = room.w > 1
			local at = centre + Vector3.new(if wide then 0 else -hx + 4, 0, -hz + 4)
			chest(map, at, true, if wide then math.pi else math.atan2(-1, -1), depth, true, look.boss, true)
			if wide then
				for _, x in { -6, 6 } do
					Lights.place("brazier_bowl", theme, CFrame.new(at + Vector3.new(x, 0, 0)), map)
				end
			end
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					if wide and room.d > 1 then
						pillar(map, centre + Vector3.new(sx * (hx - 12), 0, sz * (hz - 12)))
					end
				end
			end
			local sp =
				part(map, "MonsterSpawn", Vector3.new(2, 1, 2), CFrame.new(centre + Vector3.new(0, 0.5, 0)))
			sp.Transparency = 1
			sp.CanCollide, sp.CanQuery = false, false
			sp:SetAttribute("Enemy", look.boss)
			sp:SetAttribute("Count", 1)
			sp:SetAttribute("Layer", layer)
			sp:SetAttribute("RoomCentre", centre)
			sp:SetAttribute("RoomHalf", Vector3.new(hx - 3, 0, hz - 3))
			CollectionService:AddTag(sp, "MonsterSpawn")
		end
		local there = 0
		for _, pk in room.packs do
			local enemy = pk.enemy
			if nextToSpawn[room.id] and NEAR_ENTRANCE[enemy] then
				enemy = NEAR_ENTRANCE[enemy]
			end
			local count, big = Pressure.pack(press, doorsAway[room.id] or math.huge, pk.count, there)
			if not big and INSTEAD_OF_BIG[enemy] then
				enemy = INSTEAD_OF_BIG[enemy]
				count = Pressure.pack(press, doorsAway[room.id] or math.huge, press.entrance_pack, there)
			end
			if count <= 0 then
				continue
			end
			there += count
			local sp = part(
				map,
				"MonsterSpawn",
				Vector3.new(2, 1, 2),
				CFrame.new(centre + Vector3.new(pk.x, 0.5, pk.z))
			)
			sp.Transparency = 1
			sp.CanCollide = false
			sp.CanQuery = false
			sp:SetAttribute("Enemy", enemy)
			sp:SetAttribute("Count", count)
			sp:SetAttribute("Layer", layer)
			-- the room's floor box: idle monsters wander only inside it (MonsterService)
			sp:SetAttribute("RoomCentre", centre)
			sp:SetAttribute("RoomHalf", Vector3.new(room.w * half - 3, 0, room.d * half - 3))
			CollectionService:AddTag(sp, "MonsterSpawn")
		end
		local usedCorners: { [string]: boolean } = {}
		for _, ch in room.chests do
			local safe = look.plainChests or spawnRooms[room.id] ~= nil
			chest(
				map,
				centre + Vector3.new(ch.x, 0, ch.z),
				ch.large and not look.smallChests,
				ch.yaw,
				depth,
				safe,
				nil,
				look.plainChests
			)
			-- chests half-way along a hall's wall leave the corners free
			if math.abs(ch.x) > room.w * half - 8 and math.abs(ch.z) > room.d * half - 8 then
				usedCorners[(if ch.x < 0 then "w" else "e") .. (if ch.z < 0 then "n" else "s")] = true
			end
		end
		-- the next corner without a chest, as its signs along x and z; each corner is handed out once
		local function freeCorner(): (number?, number?)
			for _, corner in { "ws", "es", "wn", "en" } do
				if not usedCorners[corner] then
					usedCorners[corner] = true
					return if string.sub(corner, 1, 1) == "w" then -1 else 1,
						if string.sub(corner, 2, 2) == "n" then -1 else 1
				end
			end
			return nil, nil
		end
		if spawnRooms[room.id] then
			local sx, sz = freeCorner()
			if sx and sz then
				local at = centre + Vector3.new(sx * (half - 5), 0, sz * (half - 5))
				Lights.place("brazier_bowl", theme, CFrame.new(at), map)
			end
		end

		-- lights for every cell: two wall lights on the room's own north and west walls, a ceiling light
		-- and a dim fill, so each cell reads through its doorways
		for gx = room.x, room.x + room.w - 1 do
			for gz = room.z, room.z + room.d - 1 do
				local mx, mz = (gx + 0.5) * cell, (gz + 0.5) * cell
				local wallKind = if (gx + gz) % 2 == 0 then "wall_torch" else "wall_sconce_iron"
				if gz == room.z then
					-- 12 from the middle clears the widest, most shifted doorway (4 + 13 / 2)
					local w1 = world(mx + 12, z0 + WALL_T / 2, 7)
					Lights.place(wallKind, theme, CFrame.lookAt(w1, w1 + Vector3.new(0, 0, 1)), map)
				end
				if gx == room.x then
					local w2 = world(x0 + WALL_T / 2, mz + 12, 7)
					Lights.place(wallKind, theme, CFrame.lookAt(w2, w2 + Vector3.new(1, 0, 0)), map)
				end
				local ceilingAt = world(mx, mz, WALL_H)
				if room.kind == "lift" then
					Lights.place(
						"hanging_lantern",
						theme,
						CFrame.new(ceilingAt + Vector3.new(-6, 0, 6)),
						map,
						{ noSound = true }
					)
				elseif theme == "arcane" then
					Lights.place("glow_crystal", theme, CFrame.new(world(mx - 6, mz + 4)), map)
				elseif room.kind ~= "rope" and room.kind ~= "stairs" then
					local hanging = Lights.place("chandelier", theme, CFrame.new(ceilingAt), map)
					if furnished then
						dressChandelier(hanging, ceilingAt)
					end
				end
				if theme == "witchlight" then
					Lights.place("glow_mushrooms", theme, CFrame.new(world(mx - 12, mz - 8)), map)
				end
				Lights.fill(theme, world(mx, mz, 7), map)
			end
		end

		if workspace:GetAttribute("Season") == "halloween" and layer == 1 then
			for _, c in { { -1, 1 }, { 1, -1 } } do
				-- below the moulding and just clear of the wall, or both would swallow the outer threads
				local clear = WALL_T / 2 + 0.2
				local at = world(
					cx + c[1] * (room.w * half - clear),
					cz + c[2] * (room.d * half - clear),
					WALL_H - (if kit then kit.topDrop else 0)
				)
				Seasonal.cobweb(map, CFrame.lookAt(at, Vector3.new(centre.X, at.Y, centre.Z)))
			end
			local gx, gz = freeCorner()
			if gx and gz and room.kind ~= "lift" then
				local spot = world(cx + gx * (room.w * half - 4), cz + gz * (room.d * half - 4))
				local at = CFrame.lookAt(spot, centre)
				if room.id % 3 == 0 then
					Seasonal.gravestone(map, at)
					Seasonal.pumpkin(map, at * CFrame.new(2.4, 0, -1), 0.7)
				else
					Seasonal.pile(map, at)
				end
			end
		end

		-- dressing: a banner on the east wall, barrels with candles in a corner no chest uses
		local east = world(x0 + room.w * cell - WALL_T / 2, z0 + half - 13, 7)
		banner(map, east, Vector3.new(-1, 0, 0))
		local sx, sz = freeCorner()
		if sx and sz then
			local bx = cx + sx * (room.w * half - 3)
			local bz = cz + sz * (room.d * half - 3.5)
			if look.style == "mansion" then
				sideTable(map, world(bx, bz))
				if furnished then
					local wallX = cx + sx * (room.w * half - WALL_T / 2)
					local wallZ = cz + sz * (room.d * half - WALL_T / 2)
					-- a wall light hangs on the west wall near its south end: there the clock and the chair swap walls
					local swap = sx < 0 and sz > 0
					if swap then
						clock(map, world(bx - sx * 3.4, wallZ), Vector3.new(0, 0, -sz))
					else
						clock(map, world(wallX, bz - sz * 3.4), Vector3.new(-sx, 0, 0))
					end
					local seat = if swap
						then world(bx + sx * 0.6, bz - sz * 3.6)
						else world(bx - sx * 3.6, bz + sz * 0.6)
					Props.place(
						map,
						"armchair",
						CFrame.lookAt(seat, centre),
						{ centred = true, solid = true }
					)
				else
					clock(map, world(bx + sx * 0.8, bz - sz * 4), Vector3.new(-sx, 0, 0))
				end
			elseif look.style == "depths" and kit then
				glow(map, if room.id % 2 == 0 then "c_blue" else "c_violet", CFrame.new(world(bx, bz)), true)
			else
				barrel(map, world(bx, bz))
				if kit then
					local wallX = cx + sx * (room.w * half - WALL_T / 2)
					local wallZ = cz + sz * (room.d * half - WALL_T / 2)
					local swap = sx < 0 and sz > 0 -- the wall light again
					local crates = if swap then world(bx, bz - sz * 4.4) else world(bx - sx * 4.4, bz)
					Props.place(
						map,
						"d_crates",
						CFrame.lookAt(crates, centre),
						{ centred = true, solid = true }
					)
					local rack = if swap then world(bx - sx * 5, wallZ) else world(wallX, bz - sz * 5)
					local out = if swap then Vector3.new(0, 0, -sz) else Vector3.new(-sx, 0, 0)
					Props.place(map, "d_rack", CFrame.lookAt(rack, rack + out), { solid = true })
				else
					barrel(map, world(bx, bz - sz * 3.5))
				end
			end
			if not (look.style == "depths" and kit) then
				Lights.place("candle_cluster", theme, CFrame.new(world(bx, bz, 3)), map)
			end
			if look.style ~= "mansion" and kit and not spawnRooms[room.id] then
				-- somebody lives here: goblins cook and keep cages, demons keep a forge, bones and a lava well
				local px, pz = freeCorner()
				if px and pz then
					local spot = world(cx + px * (room.w * half - 5), cz + pz * (room.d * half - 5))
					local at = CFrame.lookAt(spot, centre)
					if look.style == "dungeon" then
						local name = if room.id % 2 == 0 then "d_cauldron" else "d_cage"
						Props.place(map, name, at, { centred = true, solid = true })
					elseif room.id % 3 == 0 then
						glow(map, "c_pool", at, true)
					else
						local name = if room.id % 3 == 1 then "c_skull" else "c_anvil"
						Props.place(map, name, at, { centred = true, solid = true })
					end
				end
			end
			if room.kind == "combat" and room.w * room.d >= 2 then
				pillar(map, world(cx + sx * (room.w * half - 7), cz + sz * (room.d * half - 7)))
				-- across the hall from the pillar
				local at = world(cx - sx * (room.w * half - 6), cz + sz * (room.d * half - 12))
				if look.style == "mansion" then
					bookcase(map, at)
				else
					rubble(map, at)
				end
			end
		end
	end
	for _, placed in Perils.shrines(seed, layout, Perils.only(gen("Shrines", "Raid"), look.shrines)) do
		breathe()
		local x, z = Layout.centre(layout, layout.rooms[placed.room])
		ShrineModels.build(map, placed.shrine, world(x, z), layer)
	end
	for _, l in map:GetDescendants() do
		if l:IsA("Light") then
			l.Brightness *= look.light
			l.Color = l.Color:Lerp(Color3.new(1, 1, 1), 0.4) -- cleaner colours on the walls
		end
	end
end

-- One dungeon's floors, freshly laid out; the other dungeons stay as they are. With `gently` the work is spread over
-- frames (the caller waits for it), so people in the village don't notice a new dungeon being made.
function Greybox.build(dungeon: Dungeons.Dungeon, gently: boolean?)
	if Dungeons.has(dungeon, 1) then -- a season arrives with a new mansion, never in the middle of a raid
		local today = os.date("!*t") :: any
		workspace:SetAttribute("Season", Season.pick(Db.seasons, Config.Season, today.month, today.day))
	end
	local all = workspace:FindFirstChild("Map") or Instance.new("Folder")
	all.Name = "Map"
	all.Parent = workspace
	local old = all:FindFirstChild(dungeon.id)
	if old then
		old:Destroy()
	end
	local map = Instance.new("Folder")
	map.Name = dungeon.id
	map.Parent = all
	local seed = if Config.LayoutSeed ~= 0 then Config.LayoutSeed else math.random(1, 1e6)
	map:SetAttribute("Seed", seed)
	local since = os.clock()
	local function breathe()
		if gently and os.clock() - since > 0.006 then
			local mine = look
			task.wait()
			use(mine) -- another dungeon may have been building meanwhile
			since = os.clock()
		end
	end
	for i = 1, dungeon.floors do
		buildFloor(map, dungeon, dungeon.first_floor + i - 1, seed + (i - 1) * 7919, breathe)
	end
end

-- The dungeon's light. Each client changes it for the floor it is on (client/Ambience).
function Greybox.light()
	use(Floors[1])
	-- night, but a friendly one: every shape reads without a torch, and lights add colour and warmth
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = look.ambient
	Lighting.OutdoorAmbient = look.ambient
	Lighting.EnvironmentDiffuseScale = 0.2
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.GlobalShadows = true
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.18
	atmosphere.Offset = 0
	atmosphere.Color = look.haze
	atmosphere.Decay = look.haze
	atmosphere.Glare = 0
	atmosphere.Haze = 1
	atmosphere.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Contrast = 0.08
	grade.Saturation = 0
	grade.TintColor = Color3.new(1, 1, 1)
	grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

return Greybox
