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
local Layout = require(Shared:WaitForChild("Core"):WaitForChild("Layout"))
local function gen(name: string): any
	return (require :: any)(
		Shared:WaitForChild("Data"):WaitForChild("Generated"):WaitForChild("World"):WaitForChild(name)
	)
end

local Greybox = {}

local WALL_H = 14
local WALL_T = 2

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
local function wall(parent: Instance, a: Vector3, b: Vector3, door: number?, doorAt: number?)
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
		local at = doorAt or len / 2 -- middle of the doorway, measured from a
		seg(0, at - door / 2)
		seg(at + door / 2, len)
		local mid = a + dir * at + Vector3.new(0, WALL_H - 2, 0)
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

-- Builds the raid map from a Core/Layout description (K-1): a seeded arrangement of rooms, halls,
-- doors, spawns, exits, monster packs and chests. Seed and size come from Config (LayoutSeed 0 = new
-- map every server).
function Greybox.build(): Folder
	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace
	local seed = if Config.LayoutSeed ~= 0 then Config.LayoutSeed else math.floor(os.time() % 1e6)
	-- monster packs only for enemies the server can run yet (Config.LayoutEnemies)
	local packs = {}
	for _, row in gen("LayoutPacks") do
		if Config.LayoutEnemies[row.enemy] then
			table.insert(packs, row)
		end
	end
	local rules = Layout.rules(gen("LayoutRules"), gen("LayoutKinds"), packs)
	local layout = Layout.generate(seed, {
		width = Config.LayoutSize,
		height = Config.LayoutSize,
		players = 4,
		rules = rules,
	})
	map:SetAttribute("Seed", seed)
	local cell = layout.cell
	local W, H = layout.width * cell, layout.height * cell
	local origin = Vector3.new(-W / 2, 0, -H / 2) -- layout (0, 0) in world space
	local function world(x: number, z: number, y: number?): Vector3
		return origin + Vector3.new(x, y or 0, z)
	end

	part(map, "Floor", Vector3.new(W + 4, 2, H + 4), CFrame.new(0, -1, 0), FLOOR, Enum.Material.Cobblestone)
	local ceiling = part(map, "Ceiling", Vector3.new(W + 4, 2, H + 4), CFrame.new(0, WALL_H + 1, 0), FLOOR)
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
			local a, b = ownerAt(gx - 1, gz), ownerAt(gx, gz)
			if a ~= b or a == nil then
				local z0, z1, x = gz * cell, (gz + 1) * cell, gx * cell
				local d = doorOn("z", x, z0, z1)
				wall(map, world(x, z0), world(x, z1), d and d.width, d and (d.at - z0))
			end
		end
	end

	local spawnRooms: { [number]: boolean } = {}
	for _, id in layout.spawns do
		spawnRooms[id] = true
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
	local half = cell / 2
	for _, room in layout.rooms do
		local cx, cz = Layout.centre(layout, room)
		local centre = world(cx, cz)
		local theme = room.theme
		local x0, z0 = room.x * cell, room.z * cell -- low corner, layout space

		if spawnRooms[room.id] then
			local sp = Instance.new("SpawnLocation")
			sp.Anchored = true
			sp.Size = Vector3.new(6, 1, 6)
			sp.CFrame = CFrame.new(centre + Vector3.new(0, 0.5, 0))
			sp.Neutral = true
			sp.Duration = 0
			sp.Transparency = 0.6
			sp.Color = FLOOR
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
			CollectionService:AddTag(zone, "Extraction")
			Lights.place(
				"hanging_lantern",
				"moonlight",
				CFrame.new(centre + Vector3.new(2.5, WALL_H, 2.5)), -- beside the rope, not through it
				map,
				{ noSound = true }
			)
		end

		for _, pk in room.packs do
			local sp = part(
				map,
				"MonsterSpawn",
				Vector3.new(2, 1, 2),
				CFrame.new(centre + Vector3.new(pk.x, 0.5, pk.z))
			)
			sp.Transparency = 1
			sp.CanCollide = false
			sp.CanQuery = false
			local enemy = pk.enemy
			if enemy == "en_bonewright" and nextToSpawn[room.id] then
				enemy = "en_hollowed"
			end
			sp:SetAttribute("Enemy", enemy)
			sp:SetAttribute("Count", pk.count)
			-- the room's floor box: idle monsters wander only inside it (MonsterService)
			sp:SetAttribute("RoomCentre", centre)
			sp:SetAttribute("RoomHalf", Vector3.new(room.w * half - 3, 0, room.d * half - 3))
			CollectionService:AddTag(sp, "MonsterSpawn")
		end
		local usedCorners: { [string]: boolean } = {}
		for _, ch in room.chests do
			chest(map, centre + Vector3.new(ch.x, 0, ch.z), ch.large, ch.yaw)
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
				elseif room.kind ~= "rope" then
					Lights.place("chandelier", theme, CFrame.new(ceilingAt), map)
				end
				if theme == "witchlight" then
					Lights.place("glow_mushrooms", theme, CFrame.new(world(mx - 12, mz - 8)), map)
				end
				Lights.fill(theme, world(mx, mz, 7), map)
			end
		end

		-- dressing: a banner on the east wall, barrels with candles in a corner no chest uses
		local east = world(x0 + room.w * cell - WALL_T / 2, z0 + half - 13, 7)
		banner(map, east, Vector3.new(-1, 0, 0))
		local sx, sz = freeCorner()
		if sx and sz then
			local bx = cx + sx * (room.w * half - 3)
			local bz = cz + sz * (room.d * half - 3.5)
			barrel(map, world(bx, bz))
			barrel(map, world(bx, bz - sz * 3.5))
			Lights.place("candle_cluster", theme, CFrame.new(world(bx, bz, 3)), map)
			if room.kind == "combat" and room.w * room.d >= 2 then
				pillar(map, world(cx + sx * (room.w * half - 7), cz + sz * (room.d * half - 7)))
				-- across the hall from the pillar
				rubble(map, world(cx - sx * (room.w * half - 6), cz + sz * (room.d * half - 12)))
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
