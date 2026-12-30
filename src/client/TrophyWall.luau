--!strict
-- What stands on the trophy wall in the village. The wall itself is the server's (TownSquare); every client puts the
-- trophies on it: first the player's own, and with the prompt those of the next player in the village. The player
-- attribute Trophies says who has which (Core/Trophies.mask).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trophies = require(Shared.Core.Trophies)
local Db = require(Shared.Data.Db)

local TrophyWall = {}

local GOLD = Color3.fromRGB(255, 204, 92)
local SHADOW = Color3.fromRGB(38, 30, 46)
local TALL, WIDE = 2.7, 2.5 -- room on a shelf, studs

local player = Players.LocalPlayer
local shown: Player = player
local shelves: { [BasePart]: { Instance } } = {}

-- The bare mesh for a look such as "bust:en_troll" or "prop:d_banner"; a plain cup if it isn't there.
local function model(look: string): BasePart
	local kind, name = string.match(look, "^(%a+):(.+)$")
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(if kind == "bust" then "Monsters" else "Props")
	local source = folder and name and folder:FindFirstChild(name)
	if source and kind == "bust" then
		source = source:FindFirstChild("Head") or source:FindFirstChildWhichIsA("MeshPart", true)
	end
	if source and source:IsA("BasePart") then
		local p = source:Clone()
		for _, d in p:GetChildren() do
			if not d:IsA("SurfaceAppearance") then
				d:Destroy() -- joints and attachments of the monster it came from
			end
		end
		return p
	end
	local cup = Instance.new("Part")
	cup.Shape = Enum.PartType.Ball
	cup.Size = Vector3.one * 1.6
	cup.Color = GOLD
	return cup
end

local function paint(p: BasePart, color: Color3, material: Enum.Material)
	p.Color, p.Material = color, material
	for _, d in p:GetChildren() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	if p:IsA("MeshPart") then
		p.TextureID = ""
	end
end

local function label(shelf: BasePart, plate: BasePart, name: string, hint: string, won: boolean): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "Plaque"
	g.Face = Enum.NormalId.Front
	g.Adornee = plate
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.Parent = shelf
	local function line(text: string, y: number, h: number, color: Color3)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position, l.Size = UDim2.fromScale(0.03, y), UDim2.fromScale(0.94, h)
		l.Font = Enum.Font.BuilderSansBold
		l.TextScaled, l.TextWrapped = true, true
		l.TextColor3, l.Text = color, text
		l.Parent = g
	end
	line(name, 0.03, 0.42, if won then Color3.fromRGB(255, 232, 170) else Color3.fromRGB(176, 164, 186))
	line(hint, 0.47, 0.5, Color3.fromRGB(210, 200, 214))
	return g
end

local function clear(shelf: BasePart)
	for _, inst in shelves[shelf] or {} do
		inst:Destroy()
	end
	shelves[shelf] = {}
end

local function fill(shelf: BasePart)
	clear(shelf)
	local i = shelf:GetAttribute("Index") :: number
	local row = Db.trophies[i]
	if not row then
		return
	end
	local mine = shelves[shelf]
	-- the shelf's front looks away from the wall, as trophies do
	local plate = Instance.new("Part")
	plate.Name = "Plate"
	plate.Anchored, plate.CanCollide, plate.CanQuery = true, false, false
	plate.Size = Vector3.new(shelf.Size.X, 1.05, 0.12)
	plate.CFrame = shelf.CFrame * CFrame.new(0, -0.5, -shelf.Size.Z / 2 - 0.05)
	plate.Color, plate.Material = Color3.fromRGB(58, 38, 40), Enum.Material.SmoothPlastic
	plate.Parent = shelf
	table.insert(mine, plate)
	local won = Trophies.has((shown:GetAttribute("Trophies") :: number?) or 0, i)
	table.insert(mine, label(shelf, plate, row.name, row.hint, won))
	local p = model(row.look)
	p.Name = "Trophy"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	local s = p.Size
	p.Size = s * math.min(TALL / s.Y, WIDE / s.X, 1.8 / s.Z)
	p.CFrame = shelf.CFrame * CFrame.new(0, shelf.Size.Y / 2 + p.Size.Y / 2, 0)
	if not won then
		paint(p, SHADOW, Enum.Material.SmoothPlastic) -- a dark shape to wonder about
		p.Transparency = 0.35
	elseif row.finish == "gold" then
		paint(p, GOLD, Enum.Material.Metal)
	end
	if won then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 220, 150), 5, 1, false
		l.Parent = p
	end
	p.Parent = shelf
	table.insert(mine, p)
end

local function title()
	local mask = (shown:GetAttribute("Trophies") :: number?) or 0
	local n = 0
	for i in Db.trophies do
		n += if Trophies.has(mask, i) then 1 else 0
	end
	local whose = if shown == player then "Your trophies" else shown.DisplayName .. "'s trophies"
	for _, board in CollectionService:GetTagged("TrophyTitle") do
		local l = board:FindFirstChildWhichIsA("TextLabel", true)
		if l then
			l.Text = `{whose}  {n} of {#Db.trophies}`
		end
	end
end

local function draw()
	for shelf in shelves do
		fill(shelf)
	end
	title()
end

local function nextPlayer()
	local all = Players:GetPlayers()
	table.sort(all, function(a: Player, b: Player)
		return a.UserId < b.UserId
	end)
	local at = table.find(all, shown) or 0
	for step = 1, #all do
		local p = all[(at + step - 1) % #all + 1]
		if p == player or p:GetAttribute("Place") == "town" then
			shown = p
			break
		end
	end
	draw()
end

local function each(tag: string, fn: (BasePart) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
		fn(inst :: BasePart)
	end)
	for _, inst in CollectionService:GetTagged(tag) do
		task.spawn(fn, inst :: BasePart)
	end
end

function TrophyWall.start()
	each("TrophyShelf", function(shelf)
		shelves[shelf] = {}
		fill(shelf)
	end)
	CollectionService:GetInstanceRemovedSignal("TrophyShelf"):Connect(function(shelf)
		shelves[shelf :: BasePart] = nil -- streamed out, trophies and all
	end)
	each("TrophyTitle", function(board)
		board:WaitForChild("SurfaceGui", 10)
		title()
	end)
	each("TrophyReach", function(reach)
		local pp = Instance.new("ProximityPrompt")
		pp.ActionText, pp.ObjectText = "See the next player's", "Trophy Wall"
		pp.KeyboardKeyCode = Enum.KeyCode.F
		pp.HoldDuration = 0.2
		pp.MaxActivationDistance = 14
		pp.RequiresLineOfSight = false
		pp.Parent = reach
		pp.Triggered:Connect(nextPlayer)
	end)
	local function watch(p: Player)
		p:GetAttributeChangedSignal("Trophies"):Connect(function()
			if p == shown then
				draw()
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		if p == shown then
			shown = player
			draw()
		end
	end)
end

return TrophyWall
