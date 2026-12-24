--!strict
-- The Town Square (D-033, SPEC_R2_PLAYTEST_ADDITIONS §6): where players arrive after a raid and leave
-- from for the next one. First version: a greybox cavern plaza in the same place as the dungeon, far
-- from it, so it works unpublished. The raid gate works; the other stalls say what they will become.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lights = require(Shared.Lights)

local TownSquare = {}

local ORIGIN = Vector3.new(0, 0, 4000) -- well beyond the dungeon and every streaming radius
local SIZE = 120 -- plaza width and depth, studs
local HEIGHT = 40
local STONE = Color3.fromRGB(92, 86, 78)
local WOOD = Color3.fromRGB(90, 62, 40)

local town: Model? = nil
local spawnAt = CFrame.new(ORIGIN + Vector3.new(0, 3, 30))

-- Called when a player uses the raid gate.
TownSquare.onEnterRaid = nil :: ((Player) -> ())?
-- Called for a stall that isn't built yet, or the stash: (player, stall id).
TownSquare.onStall = nil :: ((Player, string) -> ())?

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sign(parent: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 44)
	gui.StudsOffset = Vector3.new(0, parent.Size.Y / 2 + 2.5, 0)
	gui.MaxDistance = 70
	gui.AlwaysOnTop = false
	gui.Parent = parent
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Merriweather
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(240, 220, 180)
	l.TextStrokeTransparency = 0.4
	l.Text = text
	l.Parent = gui
end

local function prompt(
	parent: BasePart,
	action: string,
	object: string,
	key: Enum.KeyCode,
	onUse: (Player) -> ()
)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = key
	pp.HoldDuration = 0.3
	pp.MaxActivationDistance = 12
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	pp.Triggered:Connect(onUse)
end

-- A market stall: counter, canopy posts and a roof, with a sign and a prompt.
local function stall(parent: Instance, id: string, title: string, at: Vector3, facing: Vector3, cloth: Color3)
	local cf = CFrame.lookAt(at, at + facing)
	local counter =
		part(parent, title, Vector3.new(10, 3.5, 3), cf * CFrame.new(0, 1.75, 0), WOOD, Enum.Material.Wood)
	for _, x in { -4.6, 4.6 } do
		part(parent, "Post", Vector3.new(0.6, 9, 0.6), cf * CFrame.new(x, 4.5, 2.5), WOOD, Enum.Material.Wood)
	end
	part(
		parent,
		"Canopy",
		Vector3.new(11, 0.4, 6),
		cf * CFrame.new(0, 9.2, 1.2) * CFrame.Angles(math.rad(-12), 0, 0),
		cloth,
		Enum.Material.Fabric
	)
	sign(counter, title)
	prompt(counter, title, "Town", Enum.KeyCode.F, function(player)
		if TownSquare.onStall then
			TownSquare.onStall(player, id)
		end
	end)
	Lights.place("hanging_lantern", "hearth", cf * CFrame.new(3.5, 8.6, 1.5), parent, { noSound = true })
end

function TownSquare.build(): Model
	if town then
		return town
	end
	local m = Instance.new("Model")
	m.Name = "Town"
	-- floor, a cavern roof and walls: the town lives in a great hall carved under the Lanternhold
	part(
		m,
		"Floor",
		Vector3.new(SIZE, 2, SIZE),
		CFrame.new(ORIGIN - Vector3.new(0, 1, 0)),
		STONE,
		Enum.Material.Cobblestone
	)
	part(
		m,
		"Roof",
		Vector3.new(SIZE, 2, SIZE),
		CFrame.new(ORIGIN + Vector3.new(0, HEIGHT, 0)),
		Color3.fromRGB(50, 46, 42),
		Enum.Material.Rock
	)
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local pos = ORIGIN + side * (SIZE / 2) + Vector3.new(0, HEIGHT / 2, 0)
		local size = if side.X ~= 0 then Vector3.new(2, HEIGHT, SIZE) else Vector3.new(SIZE, HEIGHT, 2)
		part(m, "Wall", size, CFrame.new(pos), Color3.fromRGB(70, 64, 58), Enum.Material.Rock)
		-- torches along every wall
		for i = -2, 2 do
			local along = Vector3.new(side.Z, 0, side.X) * (i * SIZE / 5)
			local at = ORIGIN + side * (SIZE / 2 - 1.2) + along + Vector3.new(0, 9, 0)
			Lights.place("wall_torch", "ember", CFrame.lookAt(at, at - side), m, { noSound = i ~= 0 })
		end
	end

	-- the fountain in the middle
	part(
		m,
		"FountainBasin",
		Vector3.new(16, 2.5, 16),
		CFrame.new(ORIGIN + Vector3.new(0, 1.25, 0)),
		STONE,
		Enum.Material.Limestone
	)
	local water = part(
		m,
		"Water",
		Vector3.new(14, 0.4, 14),
		CFrame.new(ORIGIN + Vector3.new(0, 2.4, 0)),
		Color3.fromRGB(40, 70, 90),
		Enum.Material.Glass
	)
	water.Transparency = 0.3
	water.CanCollide = false
	part(
		m,
		"FountainPillar",
		Vector3.new(2.5, 9, 2.5),
		CFrame.new(ORIGIN + Vector3.new(0, 4.5, 0)),
		STONE,
		Enum.Material.Limestone
	)
	Lights.place("brazier_bowl", "hearth", CFrame.new(ORIGIN + Vector3.new(0, 9, 0)), m)
	Lights.place(
		"chandelier",
		"candle",
		CFrame.new(ORIGIN + Vector3.new(0, HEIGHT - 1, 0)),
		m,
		{ noSound = true }
	)

	-- stalls around the plaza, facing the fountain
	local stalls = {
		{ "stash", "Stash", Vector3.new(-30, 0, -30), Color3.fromRGB(70, 70, 90) },
		{ "merchant", "Merchant", Vector3.new(0, 0, -40), Color3.fromRGB(120, 40, 36) },
		{ "crafter", "Crafter", Vector3.new(30, 0, -30), Color3.fromRGB(60, 90, 50) },
		{ "smith", "Smith", Vector3.new(40, 0, 0), Color3.fromRGB(60, 56, 52) },
		{ "party", "Party Board", Vector3.new(-40, 0, 0), Color3.fromRGB(110, 90, 40) },
	}
	for _, s in stalls do
		local at = ORIGIN + (s[3] :: Vector3)
		stall(m, s[1] :: string, s[2] :: string, at, ORIGIN - at, s[4] :: Color3)
		Lights.fill("hearth", at + Vector3.new(0, 7, 0), m)
	end
	Lights.fill("hearth", ORIGIN + Vector3.new(0, 12, 0), m)

	-- the raid gate: a heavy stone arch over the stairs down
	local gateAt = ORIGIN + Vector3.new(0, 0, SIZE / 2 - 8)
	for _, x in { -6, 6 } do
		part(
			m,
			"GatePillar",
			Vector3.new(3, 16, 3),
			CFrame.new(gateAt + Vector3.new(x, 8, 0)),
			STONE,
			Enum.Material.Limestone
		)
	end
	local arch = part(
		m,
		"GateArch",
		Vector3.new(15, 3, 3),
		CFrame.new(gateAt + Vector3.new(0, 17.5, 0)),
		STONE,
		Enum.Material.Limestone
	)
	local door = part(
		m,
		"RaidGate",
		Vector3.new(9, 14, 0.6),
		CFrame.new(gateAt + Vector3.new(0, 7, 0.8)),
		Color3.fromRGB(12, 10, 10),
		Enum.Material.Slate
	)
	door.CanCollide = false
	sign(arch, "Raid Gate: the Sunken Abbey") -- above the arch, which would hide it
	prompt(door, "Enter the dungeon", "Raid Gate", Enum.KeyCode.G, function(player)
		if TownSquare.onEnterRaid then
			TownSquare.onEnterRaid(player)
		end
	end)
	for _, x in { -8.5, 8.5 } do
		Lights.place("brazier_bowl", "bloodfire", CFrame.new(gateAt + Vector3.new(x, 0, -3)), m)
	end
	Lights.fill("ember", gateAt + Vector3.new(0, 8, -6), m)

	-- to one side, so the fountain's pillar doesn't hide the merchant
	spawnAt = CFrame.lookAt(ORIGIN + Vector3.new(13, 3, 22), ORIGIN + Vector3.new(0, 3, 0))
	m.Parent = workspace
	town = m
	return m
end

-- Where arriving players stand: in front of the fountain, spread out a little.
function TownSquare.arrival(): CFrame
	local a = math.random() * math.pi * 2
	return spawnAt + Vector3.new(math.cos(a) * 4, 0, math.sin(a) * 4)
end

return TownSquare
