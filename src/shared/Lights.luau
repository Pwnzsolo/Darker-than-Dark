--!strict
-- Light fixtures with swappable colour palettes (Data/World/light_palettes.csv).
--
-- Lights.place(kind, paletteId, cframe, parent) puts a fixture in the world. If
-- ReplicatedStorage.Assets.Lights holds a model named `kind` it is cloned; otherwise a code-built
-- fallback is used, so the map never depends on assets being present. Either way the palette tints
-- every part named "Flame" or "Glass", the PointLight named "Light", and the particle emitters.
--
-- Model conventions (shared with assets/lights/*.rbxm): pivot at the mount point; wall pieces face
-- local -Z into the room (CFrame.lookAt(wallPoint, wallPoint + facing)); ceiling pieces hang down
-- -Y; floor and table pieces stand on +Y. Attribute Mount = wall | floor | ceiling | table.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent
local Cues = require(Shared:WaitForChild("Cues"))
local SoundIds = require(Shared:WaitForChild("SoundIds"))
local Sounds = require(Shared:WaitForChild("Sounds"))
local Palettes = require(
	Shared:WaitForChild("Data"):WaitForChild("Generated"):WaitForChild("World"):WaitForChild("LightPalettes")
)

local STUDS_PER_M = 3.5

export type Palette = {
	id: string,
	flame: Color3,
	light: Color3,
	glass: Color3,
	brightness: number,
	range: number, -- studs
	flicker: number,
	shadows: boolean,
}

local Lights = {}

local palettes: { [string]: Palette } = {}
for _, row in Palettes do
	palettes[row.id] = table.freeze({
		id = row.id,
		flame = Color3.fromHex(row.flame_hex),
		light = Color3.fromHex(row.light_hex),
		glass = Color3.fromHex(row.glass_hex),
		brightness = row.brightness,
		range = math.min(row.range_m * STUDS_PER_M, 60),
		flicker = row.flicker,
		shadows = row.shadows == 1,
	}) :: Palette
end

function Lights.palette(id: string?): Palette
	return palettes[id or "ember"] or palettes.ember
end

function Lights.paletteIds(): { string }
	local ids = {}
	for _, row in Palettes do
		table.insert(ids, row.id)
	end
	return ids
end

-- Kinds that burn (get crackle, fire particles). Crystals and moonlight grates are silent.
local BURNS = {
	wall_torch = true,
	wall_sconce_iron = true,
	hanging_lantern = true,
	candle_cluster = true,
	candelabra = true,
	brazier_bowl = true,
	chandelier = true,
}

local SHADOW_KINDS = {
	wall_torch = true,
	wall_sconce_iron = true,
	hanging_lantern = true,
	brazier_bowl = true,
	chandelier = true,
}
local SMALL_KINDS = { candle_cluster = true, candelabra = true, glow_crystal = true, glow_mushrooms = true }
-- Big lights' range relative to the palette's, tuned so colour doesn't bleed far into the next room.
local RANGE_CAP: { [string]: number } = { brazier_bowl = 0.67, chandelier = 0.95, hanging_lantern = 0.95 }
local SMOKELESS = { ghostfire = true, witchlight = true, arcane = true, moonlight = true }

local IRON = Color3.fromRGB(42, 40, 38)
local WROUGHT = Color3.fromRGB(98, 92, 100)
local WOOD = Color3.fromRGB(96, 66, 40)
local WAX = Color3.fromRGB(222, 212, 186)

local function part(
	model: Model,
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
	p.CanCollide = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	if name == "Flame" or name == "Glass" then
		p.CastShadow = false
		p.CanQuery = false
	end
	p.Parent = model
	return p
end

local function flame(model: Model, cf: CFrame, size: number): Part
	local f = part(
		model,
		"Flame",
		Vector3.new(size * 0.7, size, size * 0.7),
		cf,
		Color3.new(1, 0.5, 0.2),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	f.Transparency = 0.15
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Fire"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.9),
		NumberSequenceKeypoint.new(1, size * 0.15),
	})
	fire.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	fire.Lifetime = NumberRange.new(0.35, 0.65)
	fire.Rate = 22
	fire.Speed = NumberRange.new(size * 1.5, size * 2.5)
	fire.SpreadAngle = Vector2.new(8, 8)
	fire.Acceleration = Vector3.new(0, size * 2, 0)
	fire.RotSpeed = NumberRange.new(-40, 40)
	fire.Rotation = NumberRange.new(0, 360)
	fire.EmissionDirection = Enum.NormalId.Top
	fire.Parent = f
	if size >= 0.6 then
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "Embers"
		embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		embers.LightEmission = 1
		embers.LightInfluence = 0
		embers.Size = NumberSequence.new(0.08)
		embers.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		embers.Lifetime = NumberRange.new(1.2, 2.4)
		embers.Rate = 3
		embers.Speed = NumberRange.new(2, 4)
		embers.SpreadAngle = Vector2.new(25, 25)
		embers.Acceleration = Vector3.new(0, -1, 0)
		embers.EmissionDirection = Enum.NormalId.Top
		embers.Parent = f
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "Smoke"
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(40, 38, 36))
		smoke.LightInfluence = 1
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.6),
			NumberSequenceKeypoint.new(1, size * 2),
		})
		smoke.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(1.5, 2.5)
		smoke.Rate = 3
		smoke.Speed = NumberRange.new(1.5, 2.5)
		smoke.EmissionDirection = Enum.NormalId.Top
		smoke.Parent = f
	end
	return f
end

local function light(parent: Instance)
	local l = Instance.new("PointLight")
	l.Name = "Light"
	l.Parent = parent
end

local function candle(model: Model, base: CFrame, height: number)
	part(
		model,
		"Candle",
		Vector3.new(height, 0.28, 0.28),
		base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		WAX,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	return flame(model, base * CFrame.new(0, height + 0.18, 0), 0.32)
end

-- Code-built fallbacks, one per kind. Each returns the model with its pivot at the mount point.
local build: { [string]: (Model) -> () } = {}

build.wall_torch = function(m)
	m:SetAttribute("Mount", "wall")
	part(m, "Bracket", Vector3.new(0.5, 1.4, 0.2), CFrame.new(0, 0, -0.1), IRON, Enum.Material.Metal)
	part(m, "Arm", Vector3.new(0.18, 0.18, 0.9), CFrame.new(0, -0.3, -0.5), IRON, Enum.Material.Metal)
	local tilt = CFrame.new(0, 0, -0.95) * CFrame.Angles(math.rad(-18), 0, 0)
	part(
		m,
		"Handle",
		Vector3.new(1.8, 0.3, 0.3),
		tilt * CFrame.Angles(0, 0, math.rad(90)),
		WOOD,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	part(
		m,
		"Ring",
		Vector3.new(0.14, 0.42, 0.42),
		tilt * CFrame.new(0, -0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	part(
		m,
		"Wrap",
		Vector3.new(0.45, 0.45, 0.45),
		tilt * CFrame.new(0, 0.95, 0),
		Color3.fromRGB(50, 34, 22),
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	light(flame(m, tilt * CFrame.new(0, 1.55, 0), 0.8))
end

build.wall_sconce_iron = function(m)
	m:SetAttribute("Mount", "wall")
	part(m, "Plate", Vector3.new(0.9, 1.6, 0.15), CFrame.new(0, 0, -0.08), IRON, Enum.Material.Metal)
	part(m, "Arm", Vector3.new(0.16, 0.16, 0.8), CFrame.new(0, -0.4, -0.5), IRON, Enum.Material.Metal)
	part(
		m,
		"Cup",
		Vector3.new(0.3, 0.8, 0.8),
		CFrame.new(0, -0.3, -0.95) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	light(flame(m, CFrame.new(0, 0.15, -0.95), 0.6))
end

build.hanging_lantern = function(m)
	m:SetAttribute("Mount", "ceiling")
	part(m, "Chain", Vector3.new(0.12, 3, 0.12), CFrame.new(0, -1.5, 0), IRON, Enum.Material.Metal)
	part(
		m,
		"Cap",
		Vector3.new(0.3, 1.1, 1.1),
		CFrame.new(0, -3.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	part(
		m,
		"Glass",
		Vector3.new(0.9, 1.3, 0.9),
		CFrame.new(0, -3.9, 0),
		Color3.new(1, 0.8, 0.5),
		Enum.Material.Glass
	).Transparency =
		0.45
	for _, c in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		part(
			m,
			"Bar",
			Vector3.new(0.1, 1.4, 0.1),
			CFrame.new(c * 0.47 + Vector3.new(0, -3.9, 0)),
			IRON,
			Enum.Material.Metal
		)
	end
	part(m, "Base", Vector3.new(1.1, 0.2, 1.1), CFrame.new(0, -4.6, 0), IRON, Enum.Material.Metal)
	light(flame(m, CFrame.new(0, -4.1, 0), 0.4))
end

build.candle_cluster = function(m)
	m:SetAttribute("Mount", "table")
	local f = candle(m, CFrame.new(0, 0, 0), 1)
	candle(m, CFrame.new(0.42, 0, 0.2), 0.7)
	candle(m, CFrame.new(-0.35, 0, 0.3), 0.55)
	candle(m, CFrame.new(0.1, 0, -0.4), 0.8)
	part(m, "Drips", Vector3.new(1.4, 0.1, 1.3), CFrame.new(0, 0.05, 0), WAX, Enum.Material.SmoothPlastic)
	light(f)
end

build.candelabra = function(m)
	m:SetAttribute("Mount", "floor")
	part(
		m,
		"Foot",
		Vector3.new(0.25, 1.6, 1.6),
		CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	part(
		m,
		"Stem",
		Vector3.new(5, 0.25, 0.25),
		CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	part(m, "Bar", Vector3.new(2.2, 0.18, 0.18), CFrame.new(0, 4.6, 0), IRON, Enum.Material.Metal)
	local f = candle(m, CFrame.new(0, 5.1, 0), 0.9)
	for _, x in { -1, 1 } do
		part(m, "Arm", Vector3.new(0.18, 0.6, 0.18), CFrame.new(x * 1.05, 4.85, 0), IRON, Enum.Material.Metal)
		candle(m, CFrame.new(x * 1.05, 5.15, 0), 0.7)
	end
	light(f)
end

build.brazier_bowl = function(m)
	m:SetAttribute("Mount", "floor")
	for k = 0, 2 do
		local a = k * math.pi * 2 / 3
		local foot = Vector3.new(math.cos(a) * 1.2, 0, math.sin(a) * 1.2)
		local top = Vector3.new(math.cos(a) * 0.6, 2.4, math.sin(a) * 0.6)
		local mid = (foot + top) / 2
		part(
			m,
			"Leg",
			Vector3.new(0.2, (top - foot).Magnitude, 0.2),
			CFrame.lookAt(mid, top) * CFrame.Angles(math.rad(90), 0, 0),
			IRON,
			Enum.Material.Metal
		)
	end
	part(
		m,
		"Bowl",
		Vector3.new(0.7, 2.6, 2.6),
		CFrame.new(0, 2.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.CorrodedMetal,
		Enum.PartType.Cylinder
	)
	part(
		m,
		"Rim",
		Vector3.new(0.15, 2.9, 2.9),
		CFrame.new(0, 3.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local coals = part(
		m,
		"Coals",
		Vector3.new(0.3, 2.2, 2.2),
		CFrame.new(0, 3.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(60, 24, 12),
		Enum.Material.Basalt,
		Enum.PartType.Cylinder
	)
	coals.CastShadow = false
	light(flame(m, CFrame.new(0, 3.7, 0), 1.3))
end

build.chandelier = function(m)
	m:SetAttribute("Mount", "ceiling")
	part(m, "Chain", Vector3.new(0.14, 4, 0.14), CFrame.new(0, -2, 0), IRON, Enum.Material.Metal)
	local ringY = -4.2
	part(
		m,
		"Ring",
		Vector3.new(0.3, 5, 5),
		CFrame.new(0, ringY, 0) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	).Transparency =
		0
	part(
		m,
		"Hub",
		Vector3.new(0.5, 0.5, 0.5),
		CFrame.new(0, ringY, 0),
		IRON,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	local first: Part? = nil
	for k = 0, 5 do
		local a = k * math.pi / 3
		local f = candle(m, CFrame.new(math.cos(a) * 2.2, ringY + 0.15, math.sin(a) * 2.2), 0.6)
		first = first or f
	end
	-- the light hangs at the hub so the whole ring lights evenly
	local hub = part(
		m,
		"Flame",
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(0, ringY + 0.6, 0),
		Color3.new(1, 0.6, 0.3),
		Enum.Material.Neon
	)
	hub.Transparency = 1
	light(hub)
end

build.glow_crystal = function(m)
	m:SetAttribute("Mount", "floor")
	local shards = {
		{ Vector3.new(0, 0, 0), 3.2, 0, 0 },
		{ Vector3.new(0.6, 0, 0.3), 2.1, 20, 15 },
		{ Vector3.new(-0.5, 0, 0.4), 1.6, -25, 10 },
		{ Vector3.new(0.1, 0, -0.6), 1.9, 10, -25 },
		{ Vector3.new(-0.4, 0, -0.3), 1.2, -15, -20 },
	}
	local main: Part? = nil
	for _, s in shards do
		local pos, h, rx, rz = s[1] :: Vector3, s[2] :: number, s[3] :: number, s[4] :: number
		local cf = CFrame.new(pos) * CFrame.Angles(math.rad(rx), 0, math.rad(rz)) * CFrame.new(0, h / 2, 0)
		local g = part(
			m,
			"Glass",
			Vector3.new(h * 0.28, h, h * 0.28),
			cf * CFrame.Angles(0, math.rad(45), 0),
			Color3.new(0.7, 0.4, 1),
			Enum.Material.Glass
		)
		g.Transparency = 0.25
		local core = part(
			m,
			"Flame",
			Vector3.new(h * 0.12, h * 0.8, h * 0.12),
			cf,
			Color3.new(0.7, 0.4, 1),
			Enum.Material.Neon
		)
		core.Transparency = 0.35
		main = main or core
	end
	part(
		m,
		"Rocks",
		Vector3.new(1.8, 0.4, 1.6),
		CFrame.new(0, 0.2, 0),
		Color3.fromRGB(50, 48, 52),
		Enum.Material.Slate
	)
	light(main :: Part)
end

-- Mushrooms have a Studio-built model; the fallback is a small crystal cluster.
build.glow_mushrooms = build.glow_crystal

local function fromAssets(kind: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	local lights = folder and folder:FindFirstChild("Lights")
	local model = lights and lights:FindFirstChild(kind)
	if model and model:IsA("Model") then
		return model:Clone()
	end
	return nil
end

local function tint(model: Model, kind: string, palette: Palette, burns: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Flame" then
				d.Color = palette.flame
			elseif d.Name == "Glass" then
				d.Color = palette.glass
			elseif d.Material == Enum.Material.Metal then
				-- real metal has nothing to mirror in a dark room and turns into a black blot
				d.Material, d.Color = Enum.Material.SmoothPlastic, WROUGHT
			end
		elseif d:IsA("ParticleEmitter") then
			if d.Name == "Fire" then
				d.Color = ColorSequence.new(palette.flame:Lerp(Color3.new(1, 1, 1), 0.35), palette.flame)
			elseif d.Name == "Embers" then
				d.Color = ColorSequence.new(palette.flame)
			elseif d.Name == "Smoke" and SMOKELESS[palette.id] then
				d.Enabled = false -- dark smoke muddies cold and magic flames
			end
		elseif d:IsA("Light") and d.Name == "Light" then
			d.Color = palette.light
			d.Brightness = palette.brightness
			local ranged = d :: any -- PointLight and SpotLight both have Range
			ranged.Range = palette.range
			-- only the big fires cast shadows; small lights would cost frames for little look
			local casts = palette.shadows and SHADOW_KINDS[kind] == true
			d.Shadows = casts
			d:SetAttribute("CastsShadow", casts)
			if SMALL_KINDS[kind] then
				ranged.Range = palette.range * 0.6
			elseif RANGE_CAP[kind] then
				ranged.Range = math.min(palette.range * (RANGE_CAP[kind] :: number), 60)
			end
			if d:IsA("SpotLight") then
				d.Brightness = palette.brightness * 1.3 -- spots lose the back half; keep rooms readable
			end
			d:SetAttribute("Flicker", if burns then palette.flicker else palette.flicker * 0.3)
			CollectionService:AddTag(d, "Flicker")
		end
	end
end

-- Place a fixture. `cf` is the mount point; for wall pieces use CFrame.lookAt(wallPoint, wallPoint + facing).
-- Options: noSound (skip the crackle), scale (light range multiplier).
function Lights.place(
	kind: string,
	paletteId: string?,
	cf: CFrame,
	parent: Instance,
	opts: { noSound: boolean?, range: number? }?
): Model
	local palette = Lights.palette(paletteId)
	local model = fromAssets(kind)
	if not model then
		local m = Instance.new("Model")
		local builder = build[kind]
		assert(builder, "unknown light kind " .. kind)
		builder(m)
		m.WorldPivot = CFrame.identity
		model = m
	end
	local m = model :: Model
	m.Name = kind
	-- Wall lights only light their own room: a 180-degree spot from the flame's front face, so they
	-- don't shine back through their own wall into the next room.
	if m:GetAttribute("Mount") == "wall" then
		local old = m:FindFirstChild("Light", true)
		if old and old:IsA("PointLight") then
			local spot = Instance.new("SpotLight")
			spot.Name = "Light"
			spot.Face = Enum.NormalId.Front
			spot.Angle = 180
			spot.Parent = old.Parent
			old:Destroy()
		end
	end
	m:SetAttribute("Palette", palette.id)
	local burns = BURNS[kind] == true and palette.id ~= "moonlight"
	tint(m, kind, palette, burns)
	if opts and opts.range then
		local l = m:FindFirstChild("Light", true)
		if l and l:IsA("Light") then
			(l :: any).Range = math.min(palette.range * opts.range, 60)
		end
	end
	if burns and not (opts and opts.noSound) then
		local f = m:FindFirstChild("Flame", true)
		if f and f:IsA("BasePart") then
			local own = SoundIds.fire_crackle :: { string }?
			local s = Instance.new("Sound")
			s.Name = "Crackle"
			s.SoundId = if own then own[1] else Sounds.fire.id
			s.Volume = Cues.cues.fire_crackle.volume
				* (if kind == "candle_cluster" or kind == "candelabra" then 0.3 else 1)
			s.Looped = true
			s.RollOffMinDistance = 4
			s.RollOffMaxDistance = 28
			s.TimePosition = math.random() * (if own then 8 else 60)
			s.Parent = f
			s:Play()
		end
	end
	m:PivotTo(cf)
	if BURNS[kind] then
		CollectionService:AddTag(m, "LightFixture") -- players can put it out and light it (LightService)
	end
	m.Parent = parent
	return m
end

-- A dim, shadowless, steady fill in the middle of a room so corners no fixture reaches don't go
-- fully black. Cheap: no shadows, no flicker.
function Lights.fill(paletteId: string?, pos: Vector3, parent: Instance): Part
	local palette = Lights.palette(paletteId)
	local p = Instance.new("Part")
	p.Name = "RoomFill"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	local l = Instance.new("PointLight")
	l.Name = "Fill"
	l.Color = palette.light:Lerp(Color3.fromRGB(150, 150, 160), 0.4)
	l.Brightness = 1.6
	l.Range = 30
	l.Shadows = false
	l.Parent = p
	CollectionService:AddTag(p, "RoomFill") -- the client switches off fills far from the camera
	p.Parent = parent
	return p
end

Lights.kinds = table.freeze({
	"wall_torch",
	"wall_sconce_iron",
	"hanging_lantern",
	"candle_cluster",
	"candelabra",
	"brazier_bowl",
	"chandelier",
	"glow_crystal",
	"glow_mushrooms",
})

return table.freeze(Lights)
