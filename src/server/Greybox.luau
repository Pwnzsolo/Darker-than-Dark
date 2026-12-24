--!strict
-- Code-built greybox raid map for R1 playtests, so the whole prototype lives in Git and needs no
-- uploaded assets (D-023). A 3x3 grid of stone rooms joined by doorways, one 2 m corridor for testing
-- wall bounces, chests in every room, a lift in the centre, spawns in the corners, and real darkness.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sounds"))

local function crackle(parent: BasePart)
	local s = Instance.new("Sound")
	s.Name = "Crackle"
	s.SoundId = Sounds.fire.id
	s.Volume = Sounds.fire.volume
	s.Looped = true
	s.RollOffMinDistance = 4
	s.RollOffMaxDistance = 28
	s.TimePosition = math.random() * 60
	s.Parent = parent
	s:Play()
end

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

-- Wall sconce: a bracket and a flickering flame on a wall face.
local function sconce(parent: Instance, pos: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(pos, pos + facing)
	local bracket = part(
		parent,
		"Sconce",
		Vector3.new(0.4, 1.2, 0.8),
		cf * CFrame.new(0, 0, -0.3),
		Color3.fromRGB(40, 36, 32),
		Enum.Material.Metal
	)
	local flame = part(
		parent,
		"Flame",
		Vector3.new(0.5, 0.8, 0.5),
		cf * CFrame.new(0, 0.9, -0.6),
		Color3.fromRGB(255, 140, 50),
		Enum.Material.Neon
	)
	flame.CanCollide = false
	flame.CastShadow = false
	bracket.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 110)
	light.Range = 16
	light.Brightness = 1.1
	light.Shadows = true
	light.Parent = flame
	CollectionService:AddTag(light, "Flicker")
end

local function brazier(parent: Instance, pos: Vector3)
	local p = part(
		parent,
		"Brazier",
		Vector3.new(2, 3, 2),
		CFrame.new(pos + Vector3.new(0, 1.5, 0)),
		Color3.fromRGB(70, 50, 30),
		Enum.Material.Metal
	)
	local fire = part(
		parent,
		"Embers",
		Vector3.new(1.6, 0.4, 1.6),
		CFrame.new(pos + Vector3.new(0, 3.2, 0)),
		Color3.fromRGB(255, 120, 40),
		Enum.Material.Neon
	)
	fire.CanCollide = false
	fire.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 80)
	light.Range = 26
	light.Brightness = 1.8
	light.Shadows = true
	light.Parent = fire
	crackle(fire)
	CollectionService:AddTag(light, "Flicker")
	return p
end

local function chest(parent: Instance, pos: Vector3, large: boolean)
	local size = if large then Vector3.new(5, 3, 3) else Vector3.new(3.5, 2.4, 2.4)
	local c = part(
		parent,
		if large then "LargeChest" else "Chest",
		size,
		CFrame.new(pos + Vector3.new(0, size.Y / 2, 0)),
		Color3.fromRGB(92, 64, 40),
		Enum.Material.Wood
	)
	c:SetAttribute("Title", if large then "Iron-bound chest" else "Chest")
	c:SetAttribute("LootTable", if large then "lt_container_large" else "lt_container_small")
	c:SetAttribute("SourceTier", if large then "container_large" else "container_small")
	CollectionService:AddTag(c, "LootContainer")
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

	-- room contents
	local spawnRooms = { ["0,0"] = true, ["2,0"] = true, ["0,2"] = true, ["2,2"] = true }
	for i = 0, GRID - 1 do
		for j = 0, GRID - 1 do
			local centre = origin + Vector3.new((i + 0.5) * ROOM, 0, (j + 0.5) * ROOM)
			local key = i .. "," .. j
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
				brazier(map, centre + Vector3.new(ROOM / 2 - 5, 0, ROOM / 2 - 5))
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
				brazier(map, centre + Vector3.new(9, 0, 9))
				brazier(map, centre + Vector3.new(-9, 0, -9))
			end
			-- a sconce on two walls of every room so no room is pitch black
			sconce(map, centre + Vector3.new(0, 7, -ROOM / 2 + WALL_T / 2 + 0.2), Vector3.new(0, 0, 1))
			sconce(map, centre + Vector3.new(-ROOM / 2 + WALL_T / 2 + 0.2, 7, 6), Vector3.new(1, 0, 0))
			chest(map, centre + Vector3.new(-ROOM / 2 + 4, 0, -ROOM / 2 + 4), key == "1,0" or key == "1,2")
			if (i + j) % 2 == 1 then
				chest(map, centre + Vector3.new(ROOM / 2 - 5, 0, -ROOM / 2 + 4), false)
			end
		end
	end

	-- darkness that still reads: the light you carry matters, but shapes are visible
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromRGB(16, 18, 26)
	Lighting.OutdoorAmbient = Color3.fromRGB(14, 14, 18)
	Lighting.EnvironmentDiffuseScale = 0.2
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.GlobalShadows = true
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.45
	atmosphere.Offset = 0
	atmosphere.Color = Color3.fromRGB(18, 20, 26)
	atmosphere.Decay = Color3.fromRGB(10, 8, 8)
	atmosphere.Glare = 0
	atmosphere.Haze = 2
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
