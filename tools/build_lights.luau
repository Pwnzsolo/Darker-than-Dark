-- Builds the light fixtures in assets/lights/*.rbxm. Run from the repo root: lune run tools/build_lights
--
-- Everything is made from plain parts, lights and Roblox's built-in particle textures (D-023: no uploads).
-- Conventions, so game code can place and recolour any fixture:
--   * PrimaryPart "Mount" is the point that touches the wall, floor, ceiling or table; the pivot is there.
--     Wall fixtures face -Z into the room. Attribute "Mount" says which surface.
--   * Parts to tint are named "Flame" (Neon) or "Glass" (see-through). One PointLight named "Light".
--   * ParticleEmitters are named "Fire", "Embers" or "Smoke". Fire and Embers need tinting too.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Instance, Enum = roblox.Instance, roblox.Enum
local Vector3, Vector2, CFrame, Color3 = roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Color3
local ColorSequence, ColorSequenceKeypoint = roblox.ColorSequence, roblox.ColorSequenceKeypoint
local NumberSequence, NumberSequenceKeypoint = roblox.NumberSequence, roblox.NumberSequenceKeypoint
local NumberRange = roblox.NumberRange

local OUT = "assets/lights"
local MAX_PARTS = 40

local rgb = Color3.fromRGB
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

-- Default look: warm orange fire.
local CORE = rgb(255, 205, 120)
local FLAME = rgb(255, 130, 40)
local TIP = rgb(150, 35, 10)
local LIGHT = rgb(255, 170, 110)
-- Default crystal and mushroom look: cold cyan.
local COLD = rgb(70, 175, 235)
local COLD_LIGHT = rgb(120, 200, 255)

local IRON = rgb(44, 42, 42)
local WOOD = rgb(96, 66, 42)
local CLOTH = rgb(58, 44, 34)
local WAX = rgb(214, 200, 168)
local COAL = rgb(30, 26, 26)
local ROCK = rgb(74, 74, 80)

local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon

local function part(parent, name, size, cf, color, mat, class)
	local p = Instance.new(class or "Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false -- fixtures sit next to their own light and would throw huge shadows
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Parent = parent
	return p
end

-- An upright cylinder.
local function post(parent, name, h, d, cf, color, mat)
	local p = part(parent, name, V(h, d, d), cf * A(0, 0, rad(90)), color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function sphere(p)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
end

local function upFor(dir)
	return if math.abs(dir.Unit.Y) > 0.99 then V(1, 0, 0) else V(0, 1, 0)
end

-- A square bar from a to b.
local function bar(parent, a, b, thick)
	local d = b - a
	return part(
		parent,
		"Bar",
		V(thick, thick, d.Magnitude),
		CFrame.lookAt((a + b) / 2, b, upFor(d)),
		IRON,
		METAL
	)
end

local function around(i, n, r, y)
	local a = i / n * math.pi * 2
	return V(math.cos(a) * r, y, math.sin(a) * r)
end

-- A flat ring of bars.
local function ring(parent, y, radius, thick, sides)
	for i = 1, sides do
		bar(parent, around(i - 1, sides, radius, y), around(i, sides, radius, y), thick)
	end
end

local function chain(m, a, b, links)
	local step = (b - a) / links
	local look = CFrame.lookAt(V(0, 0, 0), step, upFor(step))
	for i = 1, links do
		local twist = A(0, 0, if i % 2 == 0 then rad(90) else 0)
		local mid = a + step * (i - 0.5)
		part(m, "Link", V(0.2, 0.06, step.Magnitude * 1.15), C(mid) * look * twist, IRON, METAL)
	end
end

local function light(parent, range, brightness, shadows, color)
	local l = Instance.new("PointLight")
	l.Name = "Light"
	l.Color = color or LIGHT
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows
	l.Parent = parent
end

-- A flame whose base sits at `at`. Scale 1 is a hand torch; candles are about 0.26. Candles are mostly a
-- bright teardrop; bigger fires are mostly particles around a small dim core, or they look like glowing eggs.
local function flame(parent, at, scale)
	local small = scale < 0.5
	local size = if small then V(0.36, 0.7, 0.36) else V(0.24, 0.4, 0.24)
	local lift = if small then 0.3 else 0.16
	local core = part(
		parent,
		"Flame",
		size * scale,
		C(at + V(0, lift * scale, 0)),
		if small then CORE else FLAME,
		NEON
	)
	core.Transparency = if small then 0 else 0.35
	sphere(core)
	local a = Instance.new("Attachment")
	a.Name = "FireOrigin"
	a.Position = V(0, (if small then -0.2 else -0.1) * scale, 0)
	a.Parent = core
	local key = NumberSequenceKeypoint.new
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fire"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, CORE),
		ColorSequenceKeypoint.new(0.35, FLAME),
		ColorSequenceKeypoint.new(1, TIP),
	})
	if small then
		e.Size = NumberSequence.new({ key(0, 0.55 * scale), key(0.3, 0.8 * scale), key(1, 0.1 * scale) })
		e.Transparency = NumberSequence.new({ key(0, 0.5), key(0.2, 0.15), key(1, 1) })
		e.Speed = NumberRange.new(1.6 * scale, 2.6 * scale)
		e.Rate = 12
		e.LightEmission = 0.8
	else
		e.Size = NumberSequence.new({ key(0, 0.6 * scale), key(0.25, 0.95 * scale), key(1, 0.12 * scale) })
		e.Transparency = NumberSequence.new({ key(0, 0.35), key(0.15, 0), key(0.6, 0.3), key(1, 1) })
		e.Speed = NumberRange.new(1.8 * scale, 2.9 * scale)
		e.Rate = 45
		e.LightEmission = 0.6
		e.Brightness = 2.5
		e.ZOffset = 0.3
	end
	e.Lifetime = NumberRange.new(0.45, 0.8)
	e.SpreadAngle = Vector2.new(9, 9)
	e.Rotation = NumberRange.new(-25, 25)
	e.RotSpeed = NumberRange.new(-50, 50)
	e.LightInfluence = 0
	e.LockedToPart = true
	e.Parent = a
	return core
end

local function embers(parent)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Embers"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(CORE, FLAME)
	e.Size = NumberSequence.new(0.12, 0.03)
	e.Lifetime = NumberRange.new(0.8, 1.8)
	e.Speed = NumberRange.new(2, 4)
	e.SpreadAngle = Vector2.new(22, 22)
	e.Drag = 0.6
	e.Rate = 6
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Parent = parent
end

-- Invisible part that carries a light standing in for several flames.
local function heart(m, name, at)
	local p = part(m, name, V(0.2, 0.2, 0.2), C(at), CORE, NEON)
	p.Transparency = 1
	return p
end

local function candle(m, at, h, d)
	post(m, "Wax", h, d, C(at + V(0, h / 2, 0)), WAX, Enum.Material.SmoothPlastic)
	return flame(m, at + V(0, h, 0), 0.26)
end

local BUILD = {}

-- A wrapped torch in an iron cage, leaning out of a wall bracket.
BUILD.wall_torch = {
	"wall",
	function(m)
		part(m, "Plate", V(0.55, 1.5, 0.12), C(0, 0, -0.06), IRON, METAL)
		bar(m, V(0, -0.35, -0.1), V(0, -0.1, -0.62), 0.12)
		local lean = C(0, 0.15, -0.68) * A(rad(-18), 0, 0)
		post(m, "Handle", 1.9, 0.24, lean, WOOD, Enum.Material.Wood)
		post(m, "Collar", 0.16, 0.42, lean * C(0, -0.25, 0), IRON, METAL)
		post(m, "Collar", 0.12, 0.46, lean * C(0, 0.52, 0), IRON, METAL)
		post(m, "Wrap", 0.5, 0.4, lean * C(0, 0.82, 0), CLOTH, Enum.Material.Fabric)
		for i = 0, 3 do
			local low, high =
				lean * C(around(i + 0.5, 4, 0.22, 0.55)), lean * C(around(i + 0.5, 4, 0.36, 1.25))
			bar(m, low.Position, high.Position, 0.06)
		end
		light(flame(m, (lean * C(0, 1.05, 0)).Position, 1), 20, 1.3, true)
	end,
}

-- An iron cup of burning oil on a curved wall arm.
BUILD.wall_sconce_iron = {
	"wall",
	function(m)
		part(m, "Plate", V(0.7, 1.3, 0.12), C(0, 0, -0.06), IRON, METAL)
		part(m, "Plate", V(0.4, 1.7, 0.1), C(0, 0, -0.06), IRON, METAL)
		bar(m, V(0, -0.5, -0.1), V(0, -0.6, -0.6), 0.14)
		bar(m, V(0, -0.6, -0.55), V(0, -0.1, -0.95), 0.14)
		bar(m, V(0, 0.15, -0.1), V(0, 0.15, -0.6), 0.08)
		post(m, "Cup", 0.2, 0.45, C(0, -0.05, -0.95), IRON, METAL)
		post(m, "Cup", 0.26, 0.75, C(0, 0.14, -0.95), IRON, METAL)
		post(m, "Rim", 0.08, 0.86, C(0, 0.29, -0.95), IRON, METAL)
		for i = 0, 3 do
			bar(m, V(0, 0.3, -0.95) + around(i, 4, 0.38, 0), V(0, 0.62, -0.95) + around(i, 4, 0.47, 0), 0.07)
		end
		light(flame(m, V(0, 0.3, -0.95), 0.95), 19, 1.2, true)
	end,
}

-- A caged glass lantern on a chain.
BUILD.hanging_lantern = {
	"ceiling",
	function(m)
		post(m, "Plate", 0.12, 0.6, C(0, -0.06, 0), IRON, METAL)
		chain(m, V(0, -0.1, 0), V(0, -3, 0), 9)
		post(m, "Cap", 0.3, 0.4, C(0, -3.1, 0), IRON, METAL)
		post(m, "Cap", 0.16, 1.3, C(0, -3.3, 0), IRON, METAL)
		post(m, "Base", 0.16, 1.2, C(0, -5, 0), IRON, METAL)
		for i = 0, 5 do
			bar(m, around(i, 6, 0.52, -5), around(i, 6, 0.52, -3.3), 0.08)
		end
		ring(m, -4.15, 0.54, 0.07, 6)
		local glass = post(m, "Glass", 1.55, 0.92, C(0, -4.15, 0), CORE, Enum.Material.SmoothPlastic)
		glass.Transparency = 0.8
		light(flame(m, V(0, -4.85, 0), 0.9), 22, 1.3, true)
	end,
}

-- Five half-melted candles, for floors, tables and shelves.
BUILD.candle_cluster = {
	"table",
	function(m)
		local tallest = candle(m, V(0, 0, 0), 0.85, 0.26)
		candle(m, V(0.36, 0, 0.12), 0.5, 0.22)
		candle(m, V(-0.3, 0, 0.2), 0.62, 0.24)
		candle(m, V(0.1, 0, -0.36), 0.32, 0.26)
		candle(m, V(-0.26, 0, -0.24), 0.2, 0.22)
		for _, s in { { 0, 0, 0.7 }, { 0.32, 0.1, 0.5 }, { -0.28, 0.08, 0.6 }, { 0.05, -0.32, 0.55 } } do
			post(m, "WaxPool", 0.05, s[3], C(s[1], 0.025, s[2]), WAX, Enum.Material.SmoothPlastic)
		end
		light(tallest, 11, 0.9, false)
	end,
}

-- A tall iron stand with five candles.
BUILD.candelabra = {
	"floor",
	function(m)
		post(m, "Foot", 0.14, 1.5, C(0, 0.07, 0), IRON, METAL)
		post(m, "Foot", 0.14, 0.9, C(0, 0.2, 0), IRON, METAL)
		post(m, "Stem", 4.2, 0.16, C(0, 2.2, 0), IRON, METAL)
		post(m, "Knot", 0.2, 0.36, C(0, 2.3, 0), IRON, METAL)
		post(m, "Dish", 0.08, 0.5, C(0, 4.34, 0), IRON, METAL)
		for _, arm in { { 0.65, 4 }, { 1.25, 3.7 } } do
			for _, s in { -1, 1 } do
				local x, y = arm[1] * s, arm[2]
				bar(m, V(0, y - 0.55, 0), V(x, y - 0.25, 0), 0.09)
				bar(m, V(x, y - 0.29, 0), V(x, y, 0), 0.09)
				post(m, "Dish", 0.08, 0.46, C(x, y, 0), IRON, METAL)
				candle(m, V(x, y + 0.04, 0), 0.5, 0.19)
			end
		end
		light(candle(m, V(0, 4.38, 0), 0.6, 0.2), 18, 1.1, true)
	end,
}

-- An iron bowl of burning coals on three legs. The only fixture that blocks movement.
BUILD.brazier_bowl = {
	"floor",
	function(m)
		for i = 0, 2 do
			bar(m, around(i, 3, 1.15, 0), around(i, 3, 0.55, 2.3), 0.18)
		end
		ring(m, 0.9, 0.9, 0.1, 9)
		post(m, "Bowl", 0.35, 1.5, C(0, 2.2, 0), IRON, Enum.Material.CorrodedMetal)
		post(m, "Bowl", 0.4, 2.1, C(0, 2.55, 0), IRON, Enum.Material.CorrodedMetal)
		post(m, "Rim", 0.14, 2.35, C(0, 2.8, 0), IRON, METAL)
		for i = 0, 7 do
			local a, r, hot = i * 2.4, 0.25 + (i % 3) * 0.24, i % 2 == 0
			local cf = C(math.cos(a) * r, 2.93, math.sin(a) * r) * A(i, i * 2, i * 3)
			part(
				m,
				if hot then "Flame" else "Coal",
				V(0.42, 0.3, 0.38),
				cf,
				if hot then FLAME else COAL,
				if hot then NEON else Enum.Material.Slate
			)
		end
		local main = flame(m, V(0, 2.95, 0), 1.9)
		flame(m, V(0.45, 2.9, 0.2), 1.1)
		flame(m, V(-0.35, 2.9, -0.35), 1.2)
		embers(main)
		light(main, 26, 1.8, true)
		local hit = post(m, "Collision", 3, 2, C(0, 1.5, 0), IRON, METAL)
		hit.Transparency = 1
		hit.CanCollide = true
	end,
}

-- An iron wheel of six candles hung on chains.
BUILD.chandelier = {
	"ceiling",
	function(m)
		local y, r = -4.5, 2.3
		post(m, "Plate", 0.14, 0.8, C(0, -0.07, 0), IRON, METAL)
		bar(m, V(0, -0.1, 0), V(0, -1.6, 0), 0.1)
		for i = 0, 2 do
			bar(m, V(0, -1.6, 0), around(i, 3, r, y), 0.07)
		end
		ring(m, y, r, 0.2, 12)
		bar(m, V(-r, y, 0), V(r, y, 0), 0.14)
		bar(m, V(0, y, -r), V(0, y, r), 0.14)
		for i = 0, 5 do
			local p = around(i + 0.5, 6, r, y + 0.1)
			post(m, "Dish", 0.08, 0.55, C(p), IRON, METAL)
			candle(m, p + V(0, 0.04, 0), 0.5, 0.24)
		end
		light(heart(m, "Flame", V(0, y + 0.8, 0)), 30, 1.6, true)
	end,
}

-- A cluster of glowing shards breaking through the floor.
BUILD.glow_crystal = {
	"floor",
	function(m)
		local main
		for i, s in
			{
				{ 0, 0, 2.6, 0.62, 4, 0 },
				{ 0.6, 0.15, 1.8, 0.48, -6, -24 },
				{ -0.55, 0.25, 1.5, 0.44, 10, 26 },
				{ 0.1, -0.6, 1.3, 0.4, -28, -4 },
				{ -0.3, 0.65, 0.95, 0.32, 30, 14 },
				{ 0.85, -0.4, 0.8, 0.28, -20, -36 },
			}
		do
			local h, w = s[3], s[4]
			local cf = C(s[1], -0.15, s[2]) * A(rad(s[5]), rad(i * 37), rad(s[6]))
			local body = part(m, "Glass", V(w, h, w), cf * C(0, h / 2, 0), COLD, NEON)
			body.Transparency = 0.2
			main = main or body
			for _, turn in { 0, 180 } do -- two wedges make the point
				local at = cf * C(0, h + w * 0.45, 0) * A(0, rad(turn), 0) * C(0, 0, -w / 4)
				local tip = part(m, "Glass", V(w, w * 0.9, w / 2), at, COLD, NEON, "WedgePart")
				tip.Transparency = 0.2
			end
		end
		for i = 0, 5 do
			local cf = C(around(i, 6, 0.95, 0.1)) * A(i, i * 2, i)
			part(m, "Rock", V(0.7, 0.45, 0.6), cf, ROCK, Enum.Material.Slate)
		end
		light(main, 18, 1.2, false, COLD_LIGHT)
	end,
}

-- A patch of glowing mushrooms, for damp or overgrown areas.
BUILD.glow_mushrooms = {
	"floor",
	function(m)
		local main
		for i, s in
			{
				{ 0, 0, 1.3, 1.05 },
				{ 0.75, 0.25, 0.8, 0.75 },
				{ -0.65, 0.35, 0.95, 0.8 },
				{ 0.2, -0.75, 0.6, 0.6 },
				{ -0.55, -0.5, 0.42, 0.46 },
				{ 0.95, -0.5, 0.34, 0.38 },
			}
		do
			local h, w = s[3], s[4]
			local cf = C(s[1], 0, s[2]) * A(rad((i % 3 - 1) * 7), 0, rad((i % 2 * 2 - 1) * 6))
			post(
				m,
				"Stalk",
				h,
				w * 0.22,
				cf * C(0, h / 2, 0),
				rgb(196, 188, 170),
				Enum.Material.SmoothPlastic
			)
			local cap = part(m, "Glass", V(w, w * 0.62, w), cf * C(0, h, 0), COLD, NEON)
			cap.Transparency = 0.1
			sphere(cap)
			main = main or cap
		end
		light(main, 13, 0.9, false, COLD_LIGHT)
	end,
}

for name, def in BUILD do
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Mount", def[1])
	local mount = part(m, "Mount", V(0.1, 0.1, 0.1), CFrame.new(), IRON, METAL)
	mount.Transparency = 1
	m.PrimaryPart = mount
	def[2](m)

	local parts, lights = 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d.ClassName == "PointLight" then
			lights += 1
		end
	end
	assert(parts <= MAX_PARTS, name .. " has too many parts: " .. parts)
	assert(lights == 1, name .. " must have exactly one light, has " .. lights)
	fs.writeFile(`{OUT}/{name}.rbxm`, roblox.serializeModel({ m }))
	print(`{name}: {parts} parts, mounts on {def[1]}`)
end
