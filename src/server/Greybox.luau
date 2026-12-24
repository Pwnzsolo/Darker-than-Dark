--!strict
-- Code-built greybox raid map for R1 playtests, so the whole prototype lives in Git and needs no
-- uploaded assets (D-023). A 3x3 grid of stone rooms joined by doorways, one 2 m corridor for testing
-- wall bounces, chests in every room, a lift in the centre, spawns in the corners, and real darkness.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lights = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Lights"))

local Greybox = {}

local ROOM = 40 -- studs, room size
local WALL_H = 14
local WALL_T = 2
local DOOR = 9
local GRID = 3

local STONE = Color3.fromRGB(84, 86, 92)
local FLOOR = Color3.fromRGB(62, 62, 66)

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
	p.Material = material or Enum.Material.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A wall segment from a to b (on the floor plane) with an optional centred doorway.
local function wall(parent: Instance, a: Vector3, b: Vector3, door: number?)
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local function seg(from: number, to: number)
		if to - from < 0.5 then
			return
		end
		local mid = a + dir * ((from + to) / 2) + Vector3.new(0, WALL_H / 2, 0)
		local cf = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0)
		part(parent, "Wall", Vector3.new(to - from, WALL_H, WALL_T), cf)
	end
	if door and door > 0 then
		seg(0, (len - door) / 2)
		seg((len + door) / 2, len)
		local mid = a + dir * (len / 2) + Vector3.new(0, WALL_H - 2, 0)
		part(
			parent,
			"Lintel",
			Vector3.new(door, 4, WALL_T),
			CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0)
		)
	else
		seg(0, len)
	end
end

-- A chest model: planked body, domed lid, iron bands and a lock plate. Tagged as a loot container.
local function chest(parent: Instance, pos: Vector3, large: boolean, yaw: number?)
	local w, h, d = if large then 4.6 else 3.4, if large then 2.4 else 1.9, if large then 2.8 else 2.2
	local model = Instance.new("Model")
	model.Name = if large then "LargeChest" else "Chest"
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local wood = Color3.fromRGB(112, 80, 50)
	local iron = Color3.fromRGB(46, 44, 42)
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
		Color3.fromRGB(150, 120, 60),
		Enum.Material.Metal
	)
	for _, p in model:GetChildren() do
		(p :: BasePart).CanCollide = p == body
	end
	model.PrimaryPart = body
	model:SetAttribute("Title", if large then "Iron-bound chest" else "Chest")
	model:SetAttribute("LootTable", if large then "lt_container_large" else "lt_container_small")
	model:SetAttribute("SourceTier", if large then "container_large" else "container_small")
	model.Parent = parent
	CollectionService:AddTag(model, "LootContainer")
end

-- Dungeon dressing ------------------------------------------------------------------------------

local function pillar(parent: Instance, pos: Vector3)
	part(parent, "PillarBase", Vector3.new(3.4, 1, 3.4), CFrame.new(pos + Vector3.new(0, 0.5, 0)), STONE)
	local shaft = part(
		parent,
		"Pillar",
		Vector3.new(WALL_H - 2, 2.4, 2.4),
		CFrame.new(pos + Vector3.new(0, WALL_H / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		STONE,
		Enum.Material.Slate
	)
	shaft.Shape = Enum.PartType.Cylinder
	part(
		parent,
		"PillarCap",
		Vector3.new(3.4, 1, 3.4),
		CFrame.new(pos + Vector3.new(0, WALL_H - 0.5, 0)),
		STONE
	)
end

local rubbleSeed = 7
local function rnd(): number
	rubbleSeed = (rubbleSeed * 1103515245 + 12345) % 2147483648
	return rubbleSeed / 2147483648
end

local function rubble(parent: Instance, pos: Vector3)
	for _ = 1, 6 do
		local sz = 0.4 + rnd() * 1.1
		local offset = Vector3.new((rnd() - 0.5) * 3, sz / 2 - 0.1, (rnd() - 0.5) * 3)
		local r = part(
			parent,
			"Rubble",
			Vector3.new(sz, sz * 0.7, sz * 1.1),
			CFrame.new(pos + offset) * CFrame.Angles(rnd() * 3, rnd() * 3, rnd() * 3),
			STONE:Lerp(Color3.new(), rnd() * 0.3),
			Enum.Material.Slate
		)
		r.CanCollide = false
	end
end

local function barrel(parent: Instance, pos: Vector3)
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
	local cloth = part(
		parent,
		"Banner",
		Vector3.new(2.6, 5, 0.1),
		cf * CFrame.new(0, 0, -0.1),
		Color3.fromRGB(96, 34, 36),
		Enum.Material.SmoothPlastic
	)
	cloth.CanCollide = false
	part(
		parent,
		"BannerRod",
		Vector3.new(3.2, 0.2, 0.2),
		cf * CFrame.new(0, 2.6, -0.2),
		Color3.fromRGB(40, 36, 32),
		Enum.Material.Metal
	).CanCollide =
		false
end

function Greybox.build(): Folder
	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace
	local size = ROOM * GRID
	local origin = Vector3.new(-size / 2, 0, -size / 2)

	part(
		map,
		"Floor",
		Vector3.new(size + 4, 2, size + 4),
		CFrame.new(0, -1, 0),
		FLOOR,
		Enum.Material.Cobblestone
	)
	local ceiling =
		part(map, "Ceiling", Vector3.new(size + 4, 2, size + 4), CFrame.new(0, WALL_H + 1, 0), FLOOR)
	ceiling.CastShadow = true

	-- outer walls
	local c0, c1 = origin, origin + Vector3.new(size, 0, size)
	wall(map, Vector3.new(c0.X, 0, c0.Z), Vector3.new(c1.X, 0, c0.Z))
	wall(map, Vector3.new(c1.X, 0, c0.Z), Vector3.new(c1.X, 0, c1.Z))
	wall(map, Vector3.new(c1.X, 0, c1.Z), Vector3.new(c0.X, 0, c1.Z))
	wall(map, Vector3.new(c0.X, 0, c1.Z), Vector3.new(c0.X, 0, c0.Z))

	-- inner walls with doorways; the wall between rooms (0,1) and (1,1) has a narrow 2 m (7 stud) door
	for i = 1, GRID - 1 do
		for j = 0, GRID - 1 do
			local x = origin.X + i * ROOM
			local z0, z1 = origin.Z + j * ROOM, origin.Z + (j + 1) * ROOM
			wall(map, Vector3.new(x, 0, z0), Vector3.new(x, 0, z1), if i == 1 and j == 1 then 7 else DOOR)
			local z = origin.Z + i * ROOM
			local x0, x1 = origin.X + j * ROOM, origin.X + (j + 1) * ROOM
			wall(
				map,
				Vector3.new(x0, 0, z),
				Vector3.new(x1, 0, z),
				if (i + j) % 2 == 0 then DOOR else DOOR + 4
			)
		end
	end

	-- light palette per room (Data/World/light_palettes.csv). Mostly warm fire, with a few rooms in
	-- other colours to try the palettes out; later levels pick their own mix.
	local ROOM_THEMES = {
		["0,0"] = "ember",
		["2,0"] = "ember",
		["0,2"] = "ember",
		["2,2"] = "ember",
		["1,1"] = "hearth",
		["1,0"] = "ghostfire",
		["0,1"] = "arcane",
		["2,1"] = "witchlight",
		["1,2"] = "bloodfire",
	}

	-- room contents
	local spawnRooms = { ["0,0"] = true, ["2,0"] = true, ["0,2"] = true, ["2,2"] = true }
	for i = 0, GRID - 1 do
		for j = 0, GRID - 1 do
			local centre = origin + Vector3.new((i + 0.5) * ROOM, 0, (j + 0.5) * ROOM)
			local key = i .. "," .. j
			local theme = ROOM_THEMES[key] or "ember"
			if spawnRooms[key] then
				local s = Instance.new("SpawnLocation")
				s.Anchored = true
				s.Size = Vector3.new(6, 1, 6)
				s.CFrame = CFrame.new(centre + Vector3.new(0, 0.5, 0))
				s.Neutral = true
				s.Duration = 0
				s.Transparency = 0.6
				s.Color = FLOOR
				s.Parent = map
				Lights.place(
					"brazier_bowl",
					theme,
					CFrame.new(centre + Vector3.new(ROOM / 2 - 5, 0, ROOM / 2 - 5)),
					map
				)
			elseif key == "1,0" or key == "0,1" or key == "2,1" or key == "1,2" then
				local s = part(
					map,
					"MonsterSpawn",
					Vector3.new(2, 1, 2),
					CFrame.new(centre + Vector3.new(6, 0.5, 6))
				)
				s.Transparency = 1
				s.CanCollide = false
				s.CanQuery = false
				s:SetAttribute("Enemy", "en_hollowed")
				s:SetAttribute("Count", 2) -- packs of 2 while there is only one class to test with
				CollectionService:AddTag(s, "MonsterSpawn")
			elseif key == "1,1" then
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
			end
			-- wall lights on two walls of every room so no room is pitch black
			local wallKind = if (i + j) % 2 == 0 then "wall_torch" else "wall_sconce_iron"
			local w1 = centre + Vector3.new(10, 7, -ROOM / 2 + WALL_T / 2)
			local w2 = centre + Vector3.new(-ROOM / 2 + WALL_T / 2, 7, 12)
			Lights.place(wallKind, theme, CFrame.lookAt(w1, w1 + Vector3.new(0, 0, 1)), map)
			Lights.place(wallKind, theme, CFrame.lookAt(w2, w2 + Vector3.new(1, 0, 0)), map)
			-- a ceiling light in the middle, so a room reads through its doorways from the next room
			local ceiling = centre + Vector3.new(0, WALL_H, 0)
			if theme == "arcane" then
				Lights.place("glow_crystal", theme, CFrame.new(centre + Vector3.new(-6, 0, 4)), map)
				Lights.place(
					"glow_crystal",
					theme,
					CFrame.new(centre + Vector3.new(7, 0, -5)) * CFrame.Angles(0, 2, 0),
					map
				)
			elseif theme == "witchlight" then
				Lights.place("chandelier", theme, CFrame.new(ceiling), map)
				Lights.place("glow_mushrooms", theme, CFrame.new(centre + Vector3.new(-12, 0, -8)), map)
				Lights.place(
					"glow_mushrooms",
					theme,
					CFrame.new(centre + Vector3.new(5, 0, 13)) * CFrame.Angles(0, 1.3, 0),
					map
				)
			elseif key == "1,1" then
				for _, c in { Vector3.new(-6, 0, 6), Vector3.new(6, 0, -6) } do
					Lights.place("hanging_lantern", theme, CFrame.new(ceiling + c), map, { noSound = true })
				end
			elseif not spawnRooms[key] then
				Lights.place("chandelier", theme, CFrame.new(ceiling), map)
			else
				Lights.place(
					"hanging_lantern",
					theme,
					CFrame.new(ceiling + Vector3.new(-4, 0, -4)),
					map,
					{ noSound = true }
				)
			end
			Lights.fill(theme, centre + Vector3.new(0, 7, 0), map)
			-- small lights on the dressing
			Lights.place(
				"candle_cluster",
				theme,
				CFrame.new(centre + Vector3.new(-ROOM / 2 + 3, 3, ROOM / 2 - 4)),
				map
			)
			if (i + j) % 2 == 1 then
				Lights.place("candelabra", theme, CFrame.new(centre + Vector3.new(ROOM / 2 - 3, 0, -7)), map)
			end
			-- dressing: pillars in the corners, rubble, barrels, a banner
			if not spawnRooms[key] and key ~= "1,1" then
				for _, c in { Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
					pillar(map, centre + Vector3.new(c.X * (ROOM / 2 - 7), 0, c.Z * (ROOM / 2 - 7)))
				end
			end
			rubble(map, centre + Vector3.new(ROOM / 2 - 6, 0, ROOM / 2 - 12))
			barrel(map, centre + Vector3.new(-ROOM / 2 + 3, 0, ROOM / 2 - 4))
			barrel(map, centre + Vector3.new(-ROOM / 2 + 3, 0, ROOM / 2 - 7.5))
			banner(map, centre + Vector3.new(ROOM / 2 - WALL_T / 2 - 0.2, 7, -11), Vector3.new(-1, 0, 0))
			chest(
				map,
				centre + Vector3.new(-ROOM / 2 + 4, 0, -ROOM / 2 + 4),
				key == "1,0" or key == "1,2",
				math.rad(45) + math.pi
			)
			if (i + j) % 2 == 1 then
				chest(
					map,
					centre + Vector3.new(ROOM / 2 - 5, 0, -ROOM / 2 + 4),
					false,
					math.rad(-30) + math.pi
				)
			end
		end
	end

	-- darkness that still reads: the light you carry matters, but shapes are visible
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromRGB(22, 24, 32)
	Lighting.OutdoorAmbient = Color3.fromRGB(14, 14, 18)
	Lighting.EnvironmentDiffuseScale = 0.2
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.GlobalShadows = true
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0
	atmosphere.Color = Color3.fromRGB(18, 20, 26)
	atmosphere.Decay = Color3.fromRGB(10, 8, 8)
	atmosphere.Glare = 0
	atmosphere.Haze = 1
	atmosphere.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Contrast = 0.15
	grade.Saturation = -0.25
	grade.TintColor = Color3.fromRGB(235, 240, 255)
	grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	return map
end

return Greybox
