--!strict
-- Worn armour shows on the character (playtest note: "gear has no physical appearance when worn").
-- Each equipped armour piece becomes shells welded over the matching R15 body parts, in the shape of
-- those parts, so any avatar works. Built on the server, so everyone sees the same gear.
-- Hats and bulky clothes are hidden under armour, hair under anything worn on the head; all of it comes back
-- when the piece is removed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Db = require(ReplicatedStorage:WaitForChild("Shared").Data.Db)

local WornGear = {}

local LOOK: { [string]: { color: Color3, material: Enum.Material, grow: number } } = {
	cloth = { color = Color3.fromRGB(158, 140, 110), material = Enum.Material.Fabric, grow = 0.12 },
	leather = { color = Color3.fromRGB(80, 52, 34), material = Enum.Material.Leather, grow = 0.16 },
	mail = { color = Color3.fromRGB(140, 142, 150), material = Enum.Material.DiamondPlate, grow = 0.2 },
	plate = { color = Color3.fromRGB(98, 100, 108), material = Enum.Material.Metal, grow = 0.26 },
}

local LEATHER_BELT = { color = Color3.fromRGB(62, 40, 26), material = Enum.Material.Leather }

-- Body parts each slot covers. `long` robes and mail also cover the upper legs.
local COVER: { [string]: { string } } = {
	head = { "Head" },
	chest = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" },
	hands = { "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm" },
	legs = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" },
	feet = { "LeftFoot", "RightFoot" },
}
-- What each character wears now. Kept here, not in an attribute: Server Authority caps those at 50 characters.
local worn: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
local LIGHT_HANDS = { LeftHand = true, RightHand = true } -- cloth and leather gloves stop at the wrist
local LONG_CHEST = { arm_robe = true, arm_hauberk = true } -- skirts over the thighs

type Form = "body" | "round" | "box"

-- One piece of armour welded to a body part. "body" copies the body part's own shape a little larger,
-- so it fits any avatar; "round" is an ellipsoid (caps and hoods); "box" is a plain block.
local function shell(
	folder: Folder,
	body: BasePart,
	form: Form,
	size: Vector3,
	offset: CFrame,
	look: any,
	name: string
): BasePart
	local p: BasePart
	if form == "body" and body:IsA("MeshPart") then
		local copy = body:Clone()
		copy:ClearAllChildren()
		copy.TextureID = ""
		copy.Transparency = 0
		copy.Anchored = false
		p = copy
	else
		local block = Instance.new("Part")
		block.TopSurface = Enum.SurfaceType.Smooth
		block.BottomSurface = Enum.SurfaceType.Smooth
		if form ~= "box" then
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = block
		end
		p = block
	end
	p.Name = name
	p.Size = size
	p.Color = look.color
	p.Material = look.material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.CFrame = body.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = body, p
	w.C0 = offset
	w.Parent = p
	p.Parent = folder
	return p
end

local function headPiece(folder: Folder, head: BasePart, t: any, look: any)
	local s = head.Size
	local g = look.grow
	if t.family == "plate" then
		-- a closed round helm with a dark eye slit: a thin dark disc pushed slightly out of the front
		local size = Vector3.new(s.X + g + 0.04, s.Y * 1.06, s.Z + g + 0.02)
		shell(folder, head, "round", size, CFrame.new(0, 0.04, 0), look, "Helm")
		local slit = shell(
			folder,
			head,
			"round",
			Vector3.new(size.X * 0.92, 0.1, size.Z),
			CFrame.new(0, s.Y * 0.1, -0.04),
			{ color = Color3.fromRGB(10, 10, 12), material = Enum.Material.SmoothPlastic },
			"Slit"
		)
		slit.CastShadow = false
	elseif t.id == "arm_leather_cap" then
		-- a rounded crown with a narrow brim, above the eyes
		shell(
			folder,
			head,
			"round",
			Vector3.new(s.X + g + 0.24, s.Y * 0.62, s.Z + g + 0.16),
			CFrame.new(0, s.Y * 0.3, 0),
			look,
			"Cap"
		)
		shell(
			folder,
			head,
			"round",
			Vector3.new(s.X + g + 0.44, 0.12, s.Z + g + 0.4),
			CFrame.new(0, s.Y * 0.24, 0),
			look,
			"Brim"
		)
	else
		-- hood or coif: top, back and sides, face left open
		shell(
			folder,
			head,
			"round",
			Vector3.new(s.X + g + 0.2, s.Y * 0.66, s.Z + g + 0.14),
			CFrame.new(0, s.Y * 0.28, 0.02),
			look,
			"Crown"
		)
		shell(
			folder,
			head,
			"round",
			Vector3.new(s.X + g + 0.2, s.Y * 1.15, s.Z * 0.8),
			CFrame.new(0, 0, s.Z * 0.24),
			look,
			"Back"
		)
	end
end

-- Avatar accessories that would poke through each slot's armour. They come back when it is taken off.
local HIDES: { [string]: { [Enum.AccessoryType]: boolean } } = {
	head = { [Enum.AccessoryType.Hat] = true },
	chest = {
		[Enum.AccessoryType.Jacket] = true,
		[Enum.AccessoryType.Sweater] = true,
		[Enum.AccessoryType.Shirt] = true,
		[Enum.AccessoryType.TShirt] = true,
	},
	legs = {
		[Enum.AccessoryType.Pants] = true,
		[Enum.AccessoryType.Shorts] = true,
		[Enum.AccessoryType.DressSkirt] = true,
	},
	feet = { [Enum.AccessoryType.LeftShoe] = true, [Enum.AccessoryType.RightShoe] = true },
}

local function hideUnder(character: Model, covered: { [string]: boolean }, hairToo: boolean)
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") then
			local kind = acc.AccessoryType
			local hide = hairToo and kind == Enum.AccessoryType.Hair
			for slot, kinds in HIDES do
				if covered[slot] and kinds[kind] then
					hide = true
				end
			end
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				if hide and handle:GetAttribute("WornGearWas") == nil then
					handle:SetAttribute("WornGearWas", handle.Transparency)
					handle.Transparency = 1
				elseif not hide and handle:GetAttribute("WornGearWas") ~= nil then
					handle.Transparency = handle:GetAttribute("WornGearWas") :: number
					handle:SetAttribute("WornGearWas", nil)
				end
			end
		end
	end
end
-- Rebuild the character's worn gear from what is equipped. Cheap enough to run on every change.
function WornGear.apply(character: Model, equipped: { [string]: any })
	local key = {}
	for slot in COVER do
		local it = equipped[slot]
		table.insert(key, slot .. "=" .. (if it then it.templateId else ""))
	end
	table.sort(key)
	local sig = table.concat(key, ";")
	if worn[character] == sig then
		return
	end
	worn[character] = sig
	-- for the wearer's own first-person arms (client/ViewModel)
	for slot, name in { hands = "WornHands", chest = "WornChest" } :: { [string]: string } do
		local it = equipped[slot]
		character:SetAttribute(name, if it then it.templateId else nil)
	end
	local old = character:FindFirstChild("WornGear")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "WornGear"
	local covered: { [string]: boolean } = {}
	local helmet = false
	for slot, parts in COVER do
		local it = equipped[slot]
		local t = it and Db.items.templates[it.templateId]
		local look = t and LOOK[t.family]
		if t and look then
			covered[slot] = true
			if slot == "head" then
				local head = character:FindFirstChild("Head")
				if head and head:IsA("BasePart") then
					headPiece(folder, head, t, look)
					helmet = true -- hair pokes through caps as well as helms
				end
			else
				for _, name in parts do
					local body = character:FindFirstChild(name)
					local light = t.family == "cloth" or t.family == "leather"
					if
						body
						and body:IsA("BasePart")
						and (slot ~= "hands" or not light or LIGHT_HANDS[name])
					then
						local g = look.grow
						shell(
							folder,
							body,
							"body",
							body.Size + Vector3.new(g, g * 0.5, g),
							CFrame.identity,
							look,
							name
						)
					end
				end
				if slot == "chest" then
					-- a belt at the waist
					local waist = character:FindFirstChild("LowerTorso")
					if waist and waist:IsA("BasePart") then
						local g = look.grow + 0.08
						shell(
							folder,
							waist,
							"body",
							Vector3.new(waist.Size.X + g, 0.22, waist.Size.Z + g + 0.16),
							CFrame.new(0, waist.Size.Y * 0.2, 0),
							LEATHER_BELT,
							"Belt"
						)
					end
				end
				if slot == "chest" and t.family == "plate" then
					-- shoulder plates
					for _, name in { "LeftUpperArm", "RightUpperArm" } do
						local arm = character:FindFirstChild(name)
						if arm and arm:IsA("BasePart") then
							local s = arm.Size
							shell(
								folder,
								arm,
								"round",
								Vector3.new(s.X + 0.55, s.Y * 0.6, s.Z + 0.5),
								CFrame.new(0, s.Y * 0.3, 0),
								look,
								"Pauldron"
							)
						end
					end
				end
				if slot == "chest" and LONG_CHEST[t.id] then
					for _, name in { "LeftUpperLeg", "RightUpperLeg" } do
						local body = character:FindFirstChild(name)
						if body and body:IsA("BasePart") then
							local g = look.grow + 0.08
							local s = body.Size
							shell(
								folder,
								body,
								"body",
								Vector3.new(s.X + g, s.Y * 0.7, s.Z + g),
								CFrame.new(0, s.Y * 0.15, 0),
								look,
								"Skirt"
							)
						end
					end
				end
			end
		end
	end
	hideUnder(character, covered, helmet)
	folder.Parent = character
end

return WornGear
