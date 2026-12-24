--!strict
-- Worn armour shows on the character (playtest note: "gear has no physical appearance when worn").
-- Each equipped armour piece becomes shells welded over the matching R15 body parts, sized from the
-- body parts so any avatar shape works. Built on the server, so everyone sees the same gear.
-- Hats and hair are hidden under helmets and hoods and come back when the head piece is removed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Db = require(ReplicatedStorage:WaitForChild("Shared").Data.Db)

local WornGear = {}

local LOOK: { [string]: { color: Color3, material: Enum.Material, grow: number } } = {
	cloth = { color = Color3.fromRGB(112, 100, 82), material = Enum.Material.Fabric, grow = 0.12 },
	leather = { color = Color3.fromRGB(104, 68, 42), material = Enum.Material.Leather, grow = 0.16 },
	mail = { color = Color3.fromRGB(140, 142, 150), material = Enum.Material.DiamondPlate, grow = 0.2 },
	plate = { color = Color3.fromRGB(176, 178, 186), material = Enum.Material.Metal, grow = 0.26 },
}

-- Body parts each slot covers. `long` robes and mail also cover the upper legs.
local COVER: { [string]: { string } } = {
	head = { "Head" },
	chest = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" },
	hands = { "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm" },
	legs = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" },
	feet = { "LeftFoot", "RightFoot" },
}
local LIGHT_HANDS = { LeftHand = true, RightHand = true } -- cloth and leather gloves stop at the wrist
local LONG_CHEST = { arm_robe = true, arm_hauberk = true } -- skirts over the thighs

local function shell(folder: Folder, body: BasePart, size: Vector3, offset: CFrame, look: any, name: string)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = look.color
	p.Material = look.material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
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
		-- a closed helm with a dark eye slit
		shell(folder, head, s + Vector3.new(g, g, g), CFrame.new(0, 0.05, 0), look, "Helm")
		local slit = shell(
			folder,
			head,
			Vector3.new(s.X * 0.7, s.Y * 0.12, 0.05),
			CFrame.new(0, s.Y * 0.08, -(s.Z + g) / 2 - 0.02),
			{ color = Color3.fromRGB(10, 10, 12), material = Enum.Material.SmoothPlastic },
			"Slit"
		)
		slit.CastShadow = false
	elseif t.id == "arm_leather_cap" then
		-- covers the top half only
		shell(
			folder,
			head,
			Vector3.new(s.X + g, s.Y * 0.5, s.Z + g),
			CFrame.new(0, s.Y * 0.3, 0),
			look,
			"Cap"
		)
	else
		-- hood or coif: top, sides and back, face left open
		shell(
			folder,
			head,
			Vector3.new(s.X + g, s.Y * 0.45, s.Z + g),
			CFrame.new(0, s.Y * 0.32, 0),
			look,
			"Crown"
		)
		shell(
			folder,
			head,
			Vector3.new(s.X + g, s.Y + g, s.Z * 0.45),
			CFrame.new(0, 0, s.Z * 0.3),
			look,
			"Back"
		)
		for _, x in { -1, 1 } do
			shell(
				folder,
				head,
				Vector3.new(g / 2 + 0.05, s.Y * 0.9, s.Z * 0.9),
				CFrame.new(x * (s.X + g / 2) / 2, -0.05, 0),
				look,
				"Side"
			)
		end
	end
end

local function hideHair(character: Model, hide: boolean)
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") then
			local kind = acc.AccessoryType
			if kind == Enum.AccessoryType.Hat or kind == Enum.AccessoryType.Hair then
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
	if character:GetAttribute("WornGear") == sig then
		return
	end
	character:SetAttribute("WornGear", sig)
	local old = character:FindFirstChild("WornGear")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "WornGear"
	local helmet = false
	for slot, parts in COVER do
		local it = equipped[slot]
		local t = it and Db.items.templates[it.templateId]
		local look = t and LOOK[t.family]
		if t and look then
			if slot == "head" then
				local head = character:FindFirstChild("Head")
				if head and head:IsA("BasePart") then
					headPiece(folder, head, t, look)
					helmet = t.id ~= "arm_leather_cap"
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
							body.Size + Vector3.new(g, g * 0.5, g),
							CFrame.identity,
							look,
							name
						)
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
	hideHair(character, helmet)
	folder.Parent = character
end

return WornGear
