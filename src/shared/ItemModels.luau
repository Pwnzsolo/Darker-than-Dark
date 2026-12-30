--!strict
-- Procedural item models built from parts, so every item has a recognisable look without uploaded
-- assets (D-023). Used for inventory icons (in ViewportFrames) and for weapons held in hand.
-- Each model has its pivot where a hand holds it, with its longest side along +Y.
local ItemModels = {}

local IRON = Color3.fromRGB(150, 150, 158)
local STEEL = Color3.fromRGB(190, 192, 200)
local WOOD = Color3.fromRGB(96, 66, 42)
local LEATHER = Color3.fromRGB(110, 72, 44)
local CLOTH = Color3.fromRGB(120, 110, 92)
local GOLD = Color3.fromRGB(212, 170, 60)
local BONE = Color3.fromRGB(222, 212, 186)

type Spec = {
	shape: Enum.PartType?,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	neon: boolean?,
	name: string?,
	clear: number?, -- how see-through
}

local function p(
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Spec
	return { size = size, cf = cf, color = color, material = material, shape = shape }
end

local C = CFrame.new
local A = CFrame.Angles
local R90 = math.rad(90)

-- `long`: how far the handle runs below the middle of the hand that holds it.
local function blade(len: number, width: number, metal: Color3, long: number): { Spec }
	return {
		p(Vector3.new(width, len, 0.12), C(0, len / 2 + 0.55, 0), metal, Enum.Material.Metal),
		p(Vector3.new(width * 3.2, 0.16, 0.25), C(0, 0.5, 0), IRON, Enum.Material.Metal),
		p(
			Vector3.new(long + 0.5, 0.25, 0.25), -- a cylinder's length is its X
			C(0, (0.5 - long) / 2, 0) * A(0, 0, R90),
			LEATHER,
			Enum.Material.Leather,
			Enum.PartType.Cylinder
		),
		p(
			Vector3.new(0.36, 0.36, 0.36),
			C(0, -long - 0.08, 0),
			IRON,
			Enum.Material.Metal,
			Enum.PartType.Ball
		),
	}
end

local function haft(len: number): Spec
	return p(Vector3.new(0.2, len, 0.2), C(0, len / 2 - 0.4, 0), WOOD, Enum.Material.Wood)
end

-- Where a bow's string is tied: the upper end, from the grip. The arrow flies towards +X.
ItemModels.BOW_TIP = Vector3.new(-0.38, 1.55, 0)

-- A piece of a bow from one point to another, in the plane the string is in.
local function limb(x0: number, y0: number, x1: number, y1: number, thick: number): Spec
	local way = Vector3.new(x1 - x0, y1 - y0, 0)
	return p(
		Vector3.new(thick, way.Magnitude, thick * 1.3),
		C((x0 + x1) / 2, (y0 + y1) / 2, 0) * A(0, 0, math.atan2(-way.X, way.Y)),
		WOOD,
		Enum.Material.Wood
	)
end

local function flame(size: number, cf: CFrame, glow: boolean?): Spec
	return {
		size = Vector3.one * size,
		cf = cf,
		color = if glow then Color3.fromRGB(255, 96, 24) else Color3.fromRGB(255, 190, 90),
		clear = if glow then 0.55 else nil,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		name = "Flame",
	}
end

local function bottle(drink: Color3): { Spec }
	return {
		p(Vector3.new(0.7, 0.7, 0.7), C(0, -0.2, 0), drink, Enum.Material.Glass, Enum.PartType.Ball),
		p(Vector3.new(0.22, 0.5, 0.22), C(0, 0.35, 0), Color3.fromRGB(200, 200, 210), Enum.Material.Glass),
	}
end

local BUILDERS: { [string]: (any) -> { Spec } } = {
	sword = function()
		return blade(3, 0.3, STEEL, 0.52)
	end,
	sword_2h = function()
		return blade(4.2, 0.36, STEEL, 1.35)
	end,
	dagger = function()
		return blade(1.4, 0.24, STEEL, 0.5)
	end,
	axe = function()
		return { haft(3), p(Vector3.new(1, 0.9, 0.12), C(0.45, 2.3, 0), IRON, Enum.Material.Metal) }
	end,
	mace = function()
		return {
			haft(2.6),
			p(Vector3.new(0.7, 0.7, 0.7), C(0, 2.3, 0), IRON, Enum.Material.Metal, Enum.PartType.Ball),
		}
	end,
	mace_2h = function()
		return { haft(4), p(Vector3.new(1.2, 0.9, 0.9), C(0, 3.7, 0), IRON, Enum.Material.Metal) }
	end,
	staff = function()
		return {
			haft(4.4),
			p(
				Vector3.new(0.5, 0.5, 0.5),
				C(0, 4.2, 0),
				Color3.fromRGB(120, 160, 255),
				Enum.Material.Neon,
				Enum.PartType.Ball
			),
		}
	end,
	focus = function()
		return {
			p(
				Vector3.new(0.9, 0.9, 0.9),
				C(0, 0, 0),
				Color3.fromRGB(150, 120, 255),
				Enum.Material.Glass,
				Enum.PartType.Ball
			),
		}
	end,
	bow = function()
		return {
			p(Vector3.new(0.2, 0.7, 0.26), C(0, 0, 0), LEATHER, Enum.Material.Leather),
			limb(0.02, 0.3, 0.02, 0.95, 0.17),
			limb(0.02, 0.92, -0.18, 1.32, 0.14),
			limb(-0.17, 1.28, -0.4, 1.6, 0.11),
			limb(0.02, -0.3, 0.02, -0.95, 0.17),
			limb(0.02, -0.92, -0.18, -1.32, 0.14),
			limb(-0.17, -1.28, -0.4, -1.6, 0.11),
			-- the string in two halves, which the archer's own view pulls back (client/ViewModel)
			{
				size = Vector3.new(0.05, ItemModels.BOW_TIP.Y, 0.05),
				cf = C(ItemModels.BOW_TIP.X, ItemModels.BOW_TIP.Y / 2, 0),
				color = CLOTH,
				name = "StringUp",
			},
			{
				size = Vector3.new(0.05, ItemModels.BOW_TIP.Y, 0.05),
				cf = C(ItemModels.BOW_TIP.X, -ItemModels.BOW_TIP.Y / 2, 0),
				color = CLOTH,
				name = "StringDown",
			},
		}
	end,
	crossbow = function()
		return {
			p(Vector3.new(0.25, 2, 0.25), C(0, 0.5, 0), WOOD, Enum.Material.Wood),
			p(Vector3.new(1.6, 0.14, 0.14), C(0, 1.25, 0), IRON, Enum.Material.Metal),
		}
	end,
	-- shields face -Z, with the hand behind them
	shield = function()
		return {
			p(Vector3.new(2.7, 3.2, 0.15), C(0, 0, 0), WOOD, Enum.Material.Wood),
			p(Vector3.new(0.5, 0.5, 0.25), C(0, 0, -0.05), IRON, Enum.Material.Metal, Enum.PartType.Ball),
		}
	end,
	shield_light = function()
		return {
			p(
				Vector3.new(0.2, 2.1, 2.1),
				C(0, 0, 0) * A(0, R90, 0),
				IRON,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			),
		}
	end,
	-- an open book; the reader is on +Z, the hand under its spine
	tome = function()
		local red, page = Color3.fromRGB(90, 30, 30), Color3.fromRGB(226, 214, 184)
		local out = { p(Vector3.new(0.16, 1.4, 0.14), C(0, 0.75, -0.06), red, Enum.Material.Leather) }
		for _, side in { 1, -1 } do
			local half = C(0, 0.75, 0) * A(0, math.rad(-18 * side), 0)
			table.insert(
				out,
				p(Vector3.new(1, 1.4, 0.07), half * C(0.5 * side, 0, 0), red, Enum.Material.Leather)
			)
			table.insert(out, p(Vector3.new(0.9, 1.26, 0.12), half * C(0.46 * side, 0, 0.08), page))
			for line = 0, 4 do
				table.insert(
					out,
					p(
						Vector3.new(if line == 4 then 0.35 else 0.66, 0.05, 0.02),
						half * C(0.46 * side, 0.4 - line * 0.2, 0.14),
						Color3.fromRGB(110, 84, 62)
					)
				)
			end
		end
		return out
	end,
	-- armour by slot
	head = function(t)
		return {
			p(Vector3.new(1.3, 1.1, 1.3), C(0, 0, 0), t.color, t.material, Enum.PartType.Ball),
			p(Vector3.new(1.4, 0.2, 1.4), C(0, -0.4, 0), t.color, t.material),
		}
	end,
	chest = function(t)
		return {
			p(Vector3.new(1.8, 2, 0.9), C(0, 0, 0), t.color, t.material),
			p(Vector3.new(2.4, 0.5, 0.9), C(0, 0.8, 0), t.color, t.material),
		}
	end,
	hands = function(t)
		return {
			p(Vector3.new(0.6, 0.9, 0.4), C(-0.4, 0, 0), t.color, t.material),
			p(Vector3.new(0.6, 0.9, 0.4), C(0.4, 0, 0), t.color, t.material),
		}
	end,
	legs = function(t)
		return {
			p(Vector3.new(0.6, 2, 0.6), C(-0.38, 0, 0), t.color, t.material),
			p(Vector3.new(0.6, 2, 0.6), C(0.38, 0, 0), t.color, t.material),
		}
	end,
	feet = function(t)
		return {
			p(Vector3.new(0.5, 0.5, 1.1), C(-0.35, 0, 0), t.color, t.material),
			p(Vector3.new(0.5, 0.5, 1.1), C(0.35, 0, 0), t.color, t.material),
		}
	end,
	bag = function()
		return {
			p(Vector3.new(1.4, 1.5, 0.8), C(0, 0, 0), LEATHER, Enum.Material.Fabric),
			p(Vector3.new(1.5, 0.3, 0.9), C(0, 0.75, 0), Color3.fromRGB(80, 50, 30), Enum.Material.Fabric),
		}
	end,
	jewelry = function(t)
		return {
			p(
				Vector3.new(0.15, 1, 1),
				C(0, 0, 0) * A(0, 0, R90),
				t.color,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			),
		}
	end,
	-- utility and loot by template id or family
	light = function(t)
		if t.id == "use_lantern" then -- hangs from its ring, which is in the hand
			local out = {
				p(Vector3.new(0.5, 0.07, 0.07), C(0, 0, 0), IRON, Enum.Material.Metal),
				p(Vector3.new(0.07, 0.45, 0.07), C(0.23, -0.2, 0), IRON, Enum.Material.Metal),
				p(Vector3.new(0.07, 0.45, 0.07), C(-0.23, -0.2, 0), IRON, Enum.Material.Metal),
				p(Vector3.new(0.72, 0.12, 0.72), C(0, -0.45, 0), IRON, Enum.Material.Metal),
				p(Vector3.new(0.72, 0.12, 0.72), C(0, -1.3, 0), IRON, Enum.Material.Metal),
				flame(0.36, C(0, -0.88, 0)),
			}
			for _, x in { 0.3, -0.3 } do
				for _, z in { 0.3, -0.3 } do
					table.insert(
						out,
						p(Vector3.new(0.07, 0.75, 0.07), C(x, -0.88, z), IRON, Enum.Material.Metal)
					)
				end
			end
			return out
		end
		return {
			haft(1.6),
			p(Vector3.new(0.34, 0.45, 0.34), C(0, 1.25, 0), Color3.fromRGB(58, 44, 34), Enum.Material.Fabric),
			flame(0.28, C(0, 1.58, 0)),
			flame(0.17, C(0.02, 1.76, 0)),
			flame(0.52, C(0, 1.62, 0), true), -- the red glow round the bright middle
			flame(0.36, C(0.05, 1.9, 0), true),
			flame(0.22, C(-0.02, 2.14, 0), true),
			flame(0.12, C(0.03, 2.3, 0), true),
		}
	end,
	heal = function(t)
		if t.id == "use_bandage" then
			return {
				p(
					Vector3.new(0.7, 0.9, 0.7),
					C(0, 0, 0) * A(0, 0, R90),
					Color3.fromRGB(236, 231, 218),
					Enum.Material.SmoothPlastic,
					Enum.PartType.Cylinder
				),
			}
		end
		return bottle(Color3.fromRGB(200, 40, 50))
	end,
	potion = function(t)
		return bottle(
			if t.id == "use_antidote" then Color3.fromRGB(130, 70, 190) else Color3.fromRGB(80, 180, 60)
		)
	end,
	fuel = function()
		return { p(Vector3.new(0.6, 0.9, 0.6), C(0, 0, 0), Color3.fromRGB(140, 110, 40), Enum.Material.Glass) }
	end,
	tool = function()
		return { p(Vector3.new(0.1, 1.2, 0.1), C(0, 0, 0) * A(0, 0, math.rad(20)), IRON, Enum.Material.Metal) }
	end,
	key = function()
		return {
			p(Vector3.new(0.15, 1.2, 0.15), C(0, 0, 0), GOLD, Enum.Material.Metal),
			p(
				Vector3.new(0.5, 0.15, 0.5),
				C(0, 0.6, 0) * A(R90, 0, 0),
				GOLD,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			),
			p(Vector3.new(0.35, 0.15, 0.1), C(0.2, -0.45, 0), GOLD, Enum.Material.Metal),
		}
	end,
	ammo = function()
		return {
			p(Vector3.new(0.08, 1.6, 0.08), C(-0.15, 0, 0), WOOD, Enum.Material.Wood),
			p(Vector3.new(0.08, 1.6, 0.08), C(0.15, 0, 0), WOOD, Enum.Material.Wood),
			p(Vector3.new(0.2, 0.25, 0.08), C(-0.15, 0.85, 0), IRON, Enum.Material.Metal),
			p(Vector3.new(0.2, 0.25, 0.08), C(0.15, 0.85, 0), IRON, Enum.Material.Metal),
		}
	end,
	currency = function()
		return {
			p(
				Vector3.new(0.2, 0.8, 0.8),
				C(0, -0.2, 0) * A(0, 0, R90),
				GOLD,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			),
			p(
				Vector3.new(0.2, 0.8, 0.8),
				C(0.1, 0.05, 0.1) * A(0, 0, R90),
				GOLD,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			),
		}
	end,
	valuable = function(t)
		if t.id == "val_saints_bone" then
			return { p(Vector3.new(0.25, 1, 0.25), C(0, 0, 0), BONE, Enum.Material.Marble) }
		elseif t.id == "val_murk_crystal" then
			return {
				p(
					Vector3.new(0.6, 1.2, 0.6),
					C(0, 0, 0) * A(0, math.rad(45), math.rad(10)),
					Color3.fromRGB(90, 60, 160),
					Enum.Material.Neon
				),
			}
		elseif t.id == "val_candlestick" then
			return {
				p(
					Vector3.new(0.5, 0.15, 0.5),
					C(0, -0.6, 0),
					STEEL,
					Enum.Material.Metal,
					Enum.PartType.Cylinder
				),
				p(Vector3.new(0.15, 1.2, 0.15), C(0, 0, 0), STEEL, Enum.Material.Metal),
				p(Vector3.new(0.2, 0.4, 0.2), C(0, 0.75, 0), BONE),
			}
		end
		return {
			p(Vector3.new(1.2, 1, 0.8), C(0, 0, 0), GOLD, Enum.Material.Metal),
			p(Vector3.new(1.3, 0.25, 0.9), C(0, 0.6, 0), GOLD, Enum.Material.Metal),
		}
	end,
}

BUILDERS.ammo_special, BUILDERS.bow_heavy = BUILDERS.ammo, BUILDERS.bow

local ARMOR_LOOK = {
	cloth = { color = CLOTH, material = Enum.Material.Fabric },
	leather = { color = LEATHER, material = Enum.Material.Leather },
	mail = { color = IRON, material = Enum.Material.DiamondPlate },
	plate = { color = STEEL, material = Enum.Material.Metal },
}

-- What the left hand carries: a shield or a book, or else a burning torch or lantern.
function ItemModels.offhandOf(character: Model): string?
	return (character:GetAttribute("OffhandTemplate") or character:GetAttribute("TorchTemplate")) :: string?
end

function ItemModels.isShield(t: any): boolean
	return t.family == "shield" or t.family == "shield_light"
end

function ItemModels.known(t: any): boolean -- false: it would be a plain box
	return (ARMOR_LOOK[t.family] or BUILDERS[t.family] or BUILDERS[t.slot]) ~= nil
end

local function specsFor(t: any): { Spec }
	local look = ARMOR_LOOK[t.family]
	if look and BUILDERS[t.slot] then
		return BUILDERS[t.slot]({ color = look.color, material = look.material, id = t.id })
	end
	if t.family == "jewelry" then
		return BUILDERS.jewelry({ color = if t.slot == "neck" then STEEL else GOLD, id = t.id })
	end
	local b = BUILDERS[t.family] or BUILDERS[t.slot]
	if b then
		return b(t)
	end
	return { p(Vector3.new(1, 1, 1), C(0, 0, 0), IRON) }
end

-- Items that use a free Creator Store model from ReplicatedStorage.Assets (D-025, assets/ASSETS.md).
-- Those models are pivoted at the grip with the blade along +Y, like the procedural ones.
local ASSET_FOR = {
	wpn_arming_sword = "Sword",
	off_heater_shield = "ShieldHeater",
	off_buckler = "ShieldRound",
}

local function fromAssets(t: any): Model?
	local name = ASSET_FOR[t.id]
	local folder = name and game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local source = folder and folder:FindFirstChild(name :: string)
	if not source or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	model.Name = t.id
	local handle = model:FindFirstChild("Handle", true)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy() -- assets are script-free; this is a second guard
		end
	end
	if handle and handle:IsA("BasePart") then
		model.PrimaryPart = handle
	end
	return model
end

-- Build a model for an item template. Parts are anchored, non-colliding and massless.
function ItemModels.build(t: any): Model
	local asset = fromAssets(t)
	if asset then
		return asset
	end
	local model = Instance.new("Model")
	model.Name = t.id
	local root: BasePart? = nil
	for i, s in specsFor(t) do
		local part = Instance.new("Part")
		part.Name = if i == 1 then "Main" else s.name or "Part" .. i
		if s.shape then
			part.Shape = s.shape
		end
		part.Size = s.size
		part.CFrame = s.cf
		part.Color = s.color
		part.Material = s.material or Enum.Material.SmoothPlastic
		part.Transparency = s.clear or 0
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Anchored = true
		part.CastShadow = false
		part.Parent = model
		if not root then
			root = part
			-- the grip is at the origin, not in the middle of the first part, which may be the blade
			part.PivotOffset = s.cf:Inverse()
		end
	end
	model.PrimaryPart = root
	return model
end

return ItemModels
