--!strict
-- What each shrine looks like, built from parts in the colours of its floor (D-037). Every kind has its own outline, so
-- it reads from the doorway: a basin, a winged needle, a shield, a fire bowl, and a ring of light between two posts.
-- The model is tagged "Shrine"; ShrineService makes it work and puts out what is named "Glow" when it is spent.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Floors = require(Shared:WaitForChild("Floors"))
local Perils = require(Shared:WaitForChild("Core"):WaitForChild("Perils"))

local ShrineModels = {}

local M = Enum.Material
local UP = CFrame.Angles(0, 0, math.rad(90)) -- stands a cylinder on its end

type Look = { stone: Color3, stoneMaterial: Enum.Material, trim: Color3, trimMaterial: Enum.Material }
local LOOKS: { [string]: Look } = {
	mansion = {
		stone = Color3.fromRGB(206, 198, 218),
		stoneMaterial = M.Marble,
		trim = Color3.fromRGB(226, 184, 96),
		trimMaterial = M.SmoothPlastic,
	},
	dungeon = {
		stone = Color3.fromRGB(128, 138, 142),
		stoneMaterial = M.Slate,
		trim = Color3.fromRGB(122, 84, 52),
		trimMaterial = M.Wood,
	},
	depths = {
		stone = Color3.fromRGB(92, 70, 98),
		stoneMaterial = M.Basalt,
		trim = Color3.fromRGB(116, 208, 232),
		trimMaterial = M.Glass,
	},
}

function ShrineModels.build(parent: Instance, shrine: Perils.Shrine, at: Vector3, layer: number): Model
	local look = LOOKS[Floors[layer].style] or LOOKS.mansion
	local color = Color3.fromHex(shrine.color_hex)
	local model = Instance.new("Model")
	model.Name = shrine.name
	local base = CFrame.new(at)

	local function piece(
		name: string,
		size: Vector3,
		cf: CFrame,
		tone: Color3,
		material: Enum.Material,
		solid: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size, p.CFrame = size, base * cf
		p.Color, p.Material = tone, material
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		local hard = solid == true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = hard, hard, false, hard
		p.Parent = model
		return p
	end
	-- a round slab or post, `wide` across
	local function round(wide: number, tall: number, y: number, trim: boolean?, solid: boolean?): Part
		local p = piece(
			if trim then "Trim" else "Stone",
			Vector3.new(tall, wide, wide),
			CFrame.new(0, y + tall / 2, 0) * UP,
			if trim then look.trim else look.stone,
			if trim then look.trimMaterial else look.stoneMaterial,
			solid
		)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local function stone(size: Vector3, cf: CFrame, solid: boolean?): Part
		return piece("Stone", size, cf, look.stone, look.stoneMaterial, solid)
	end
	local function trim(size: Vector3, cf: CFrame): Part
		return piece("Trim", size, cf, look.trim, look.trimMaterial)
	end
	local function glow(size: Vector3, cf: CFrame, shape: Enum.PartType?): Part
		local p = piece("Glow", size, cf, color, M.Neon)
		if shape then
			p.Shape = shape
		end
		return p
	end
	local function motes(p: BasePart, rate: number, size: number, speed: number, fire: boolean?)
		local e = Instance.new("ParticleEmitter")
		e.Texture = if fire
			then "rbxasset://textures/particles/fire_main.dds"
			else "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(color)
		e.Size = NumberSequence.new(size, 0.1)
		e.Transparency = NumberSequence.new(0.2, 1)
		e.Lifetime = NumberRange.new(0.8, if fire then 1.1 else 2.2)
		e.Speed = NumberRange.new(speed * 0.6, speed)
		e.SpreadAngle = Vector2.new(18, 18)
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = rate
		e.LightEmission = 0.9
		e.Parent = p
	end

	-- two low steps, the same for all of them
	round(8.4, 0.25, 0, false, true)
	round(6.6, 0.25, 0.25, false, true)
	round(6.7, 0.1, 0.42, true)
	local lamp: BasePart

	if shrine.kind == "heal" then
		-- a wide basin on a waisted foot, full to the brim
		round(2.6, 0.5, 0.5, false, true)
		round(1.5, 1.5, 1, false, true)
		round(2, 0.25, 1.6, true)
		round(3.4, 0.5, 2.3, false, true)
		round(4.6, 0.6, 2.8, false, true)
		round(4.8, 0.18, 3.28, true)
		local water = round(4.1, 0.12, 3.38)
		water.Name, water.Color, water.Material = "Glow", color, M.Neon
		for i = 1, 6 do
			local a = i / 6 * 2 * math.pi
			glow(
				Vector3.one * 0.35,
				CFrame.new(math.cos(a) * 2.3, 3.1, math.sin(a) * 2.3),
				Enum.PartType.Ball
			)
		end
		lamp = glow(Vector3.new(1.6, 0.2, 1.6), CFrame.new(0, 3.5, 0))
		lamp.Transparency = 1
		motes(lamp, 9, 0.35, 2.4)
	elseif shrine.kind == "swift" then
		-- a needle with three pairs of swept wings
		stone(Vector3.new(2.2, 0.7, 2.2), CFrame.new(0, 0.85, 0), true)
		stone(Vector3.new(1.3, 5.6, 1.3), CFrame.new(0, 4, 0) * CFrame.Angles(0, math.rad(45), 0), true)
		trim(Vector3.new(1.5, 0.25, 1.5), CFrame.new(0, 1.8, 0) * CFrame.Angles(0, math.rad(45), 0))
		for i = 0, 2 do
			for _, side in { -1, 1 } do
				local wing = trim(
					Vector3.new(2.5 - i * 0.55, 0.42, 0.18),
					CFrame.new(side * (1.55 - i * 0.2), 3 + i * 1.05, 0)
						* CFrame.Angles(0, 0, side * math.rad(34 + i * 6))
				)
				wing.CastShadow = true
			end
		end
		lamp = glow(Vector3.one * 1.1, CFrame.new(0, 7.8, 0), Enum.PartType.Ball)
		motes(lamp, 12, 0.3, 5)
	elseif shrine.kind == "ward" then
		-- a shield taller than a man, planted upright
		stone(Vector3.new(4, 0.8, 2), CFrame.new(0, 0.9, 0), true)
		trim(Vector3.new(4.2, 0.2, 2.2), CFrame.new(0, 1.35, 0))
		for _, s in { { 4, 0.7, false }, { 3.5, 0.9, true } } do
			local wide, deep, inner = s[1] :: number, s[2] :: number, s[3] :: boolean
			local tone = if inner then look.stone else look.trim
			local material = if inner then look.stoneMaterial else look.trimMaterial
			local short = if inner then 0.45 else 0
			piece("Shield", Vector3.new(wide, 3.2 - short, deep), CFrame.new(0, 5, 0), tone, material, true)
			-- its point: two halves of a wedge each
			for _, side in { -1, 1 } do
				local w = Instance.new("WedgePart")
				w.Name = "Shield"
				w.Anchored = true
				w.Size = Vector3.new(deep, 2.2 - short, wide / 2)
				w.Color, w.Material = tone, material
				w.CFrame = base
					* CFrame.new(side * wide / 4, 3.4 - (2.2 - short) / 2 + short / 2, 0)
					* CFrame.Angles(0, side * math.rad(90), 0)
					* CFrame.Angles(0, 0, math.rad(180))
				w.CanTouch = false
				w.Parent = model
			end
		end
		glow(Vector3.new(0.5, 2.8, 1.1), CFrame.new(0, 4.7, 0))
		glow(Vector3.new(2.1, 0.5, 1.1), CFrame.new(0, 5.1, 0))
		lamp = glow(Vector3.new(2, 0.2, 0.6), CFrame.new(0, 6.9, 0))
		lamp.Transparency = 1
		motes(lamp, 6, 0.3, 1.8)
	elseif shrine.kind == "embers" then
		-- a fire bowl held up by three claws
		round(1.4, 2.2, 0.5, false, true)
		for i = 1, 3 do
			local a = i / 3 * 2 * math.pi
			trim(
				Vector3.new(0.45, 3.3, 0.45),
				CFrame.Angles(0, a, 0) * CFrame.new(0, 2.2, -1.3) * CFrame.Angles(math.rad(20), 0, 0)
			)
		end
		round(3, 0.5, 2.7, false, true)
		round(4, 0.7, 3.2, false, true)
		round(4.2, 0.2, 3.75, true)
		for i = 1, 9 do
			local a = i * 2.4
			local r = 0.35 * math.sqrt(i)
			glow(
				Vector3.new(0.7, 0.5, 0.6),
				CFrame.new(math.cos(a) * r, 3.95, math.sin(a) * r) * CFrame.Angles(a, a * 2, a)
			)
		end
		lamp = glow(Vector3.new(2, 0.2, 2), CFrame.new(0, 4.1, 0))
		lamp.Transparency = 1
		motes(lamp, 34, 1.7, 5, true)
	else
		-- two posts and a ring of light, with a slab to stand before
		stone(Vector3.new(5.6, 0.7, 2.2), CFrame.new(0, 0.85, 0), true)
		trim(Vector3.new(5.8, 0.18, 2.4), CFrame.new(0, 1.24, 0))
		for _, side in { -1, 1 } do
			stone(Vector3.new(0.9, 6.4, 0.9), CFrame.new(side * 2.6, 4.2, 0), true)
			trim(Vector3.new(1.2, 0.35, 1.2), CFrame.new(side * 2.6, 7.4, 0))
			trim(Vector3.new(1.2, 0.35, 1.2), CFrame.new(side * 2.6, 1.6, 0))
			glow(Vector3.one * 0.8, CFrame.new(side * 2.6, 8, 0), Enum.PartType.Ball)
		end
		for i = 1, 14 do
			local a = i / 14 * 2 * math.pi
			glow(
				Vector3.new(0.95, 0.26, 0.26),
				CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, 2, 0)
			)
		end
		local veil =
			glow(Vector3.new(0.12, 3.8, 3.8), CFrame.new(0, 4.4, 0) * CFrame.Angles(0, math.rad(90), 0))
		veil.Shape = Enum.PartType.Cylinder
		veil.Transparency = 0.72
		lamp = glow(Vector3.new(3, 0.2, 0.6), CFrame.new(0, 3, 0))
		lamp.Transparency = 1
		motes(lamp, 14, 0.4, 2)
	end

	local l = Instance.new("PointLight")
	l.Name = "Light"
	l.Color, l.Range, l.Brightness, l.Shadows = color, 22, 4, false
	l.Parent = lamp

	-- where the prompt sits, and what the service finds the shrine by
	local spot = piece("Spot", Vector3.one, CFrame.new(0, 3, 0), color, M.SmoothPlastic)
	spot.Transparency = 1
	model.PrimaryPart = spot
	model:SetAttribute("Shrine", shrine.id)
	model:SetAttribute("Layer", layer)
	model.Parent = parent
	CollectionService:AddTag(model, "Shrine")
	return model
end

return ShrineModels
