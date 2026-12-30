--!strict
-- A pair of door leaves in every doorway. Map setup: a Part tagged "Doorway" on the floor in the middle of the opening,
-- X along the wall, with attributes Width, Height and Style (Floors.style). F (or a tap on the door) opens and closes
-- it; holding G locks or unlocks it, from either side. Only players use doors; monsters never do.
-- The rules are in Core/Door.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Door = require(Shared.Core.Door)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Audio = require(Shared.Audio)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local AbilityService = require(script.Parent.AbilityService)
local RaidPlayers = require(script.Parent.RaidPlayers)

type Leaf = { slab: BasePart, hinge: CFrame, side: number, wide: number }
type Site = {
	spot: BasePart,
	model: Model,
	door: Door.Door,
	leaves: { Leaf },
	bar: BasePart, -- lies across both leaves while it is locked
	use: ProximityPrompt,
	lock: ProximityPrompt,
	busyUntil: number, -- still swinging
}

local DoorService = {}
local sites: { [BasePart]: Site } = {}

local THICK = 0.5
local SWING_S = 0.35
local OPEN_ANGLE = math.rad(94)
local UNDER = 0.1 -- gap at the floor

type Look = { slab: Color3, material: Enum.Material, trim: Color3, trimMaterial: Enum.Material }
local C, M = Color3.fromRGB, Enum.Material
local LOOKS: { [string]: Look } = {
	mansion = {
		slab = C(112, 66, 50),
		material = M.Wood,
		trim = C(226, 184, 96),
		trimMaterial = M.SmoothPlastic,
	},
	dungeon = { slab = C(116, 82, 54), material = M.WoodPlanks, trim = C(74, 80, 92), trimMaterial = M.Metal },
	depths = { slab = C(72, 52, 70), material = M.Basalt, trim = C(255, 140, 72), trimMaterial = M.Neon },
}

-- Trim on a leaf: rides along with the slab.
local function trim(
	slab: BasePart,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material
)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CastShadow = false
	p.CFrame = slab.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = slab, p, at
	weld.Parent = p
	p.Parent = slab
	return p
end

local function leaf(
	model: Model,
	spot: BasePart,
	side: number,
	wide: number,
	tall: number,
	style: string
): Leaf
	local look = LOOKS[style] or LOOKS.mansion
	local floor = spot.CFrame * CFrame.new(0, -spot.Size.Y / 2, 0)
	local hinge = floor * CFrame.new(side * wide, UNDER + tall / 2, 0)
	local slab = Instance.new("Part")
	slab.Name = "Leaf"
	slab.Anchored = true
	slab.Size = Vector3.new(wide - 0.04, tall, THICK)
	slab.Color, slab.Material = look.slab, look.material
	slab.CFrame = hinge * CFrame.new(-side * wide / 2, 0, 0)
	slab.CanTouch = false
	slab.Parent = model
	local edge = -side * (wide / 2 - 0.55) -- where the two leaves meet
	if style == "dungeon" then
		for _, y in { -tall * 0.32, tall * 0.32 } do
			trim(
				slab,
				"Band",
				Vector3.new(wide * 0.9, 0.6, THICK + 0.16),
				CFrame.new(0, y, 0),
				look.trim,
				look.trimMaterial
			)
		end
	elseif style == "depths" then
		-- a glowing crack down the stone
		trim(
			slab,
			"Crack",
			Vector3.new(0.14, tall * 0.62, THICK + 0.06),
			CFrame.Angles(0, 0, side * 0.14),
			look.trim,
			look.trimMaterial
		)
	else
		local panel = look.slab:Lerp(Color3.new(0, 0, 0), 0.22)
		for _, y in { -tall * 0.24, tall * 0.24 } do
			trim(
				slab,
				"Panel",
				Vector3.new(wide * 0.62, tall * 0.36, THICK + 0.14),
				CFrame.new(0, y, 0),
				panel,
				look.material
			)
		end
	end
	local knob = trim(
		slab,
		"Knob",
		Vector3.new(0.42, 0.42, THICK + 0.7),
		CFrame.new(edge, -tall * 0.1, 0),
		if style == "dungeon" then C(60, 64, 74) else C(240, 196, 96),
		M.Metal
	)
	knob.CastShadow = false
	return { slab = slab, hinge = hinge, side = side, wide = wide }
end

local function label(site: Site)
	local d = site.door
	site.use.ActionText = if d.open then "Close" else "Open"
	site.use.Enabled = not d.locked
	site.lock.ActionText = if d.locked then "Unlock" else "Lock"
	site.lock.Enabled = not d.open and not d.barred
	site.bar.Transparency = if d.locked then 0 else 1
	site.bar.Color = if d.barred then Color3.fromRGB(255, 176, 72) else Color3.fromRGB(150, 156, 170)
	site.model:SetAttribute("Open", d.open)
	site.model:SetAttribute("Locked", d.locked)
end

-- Swing the leaves to match the door. They open away from `from`.
local function swing(site: Site, from: Vector3?)
	local open = site.door.open
	local away = 1
	if from then
		away = if site.spot.CFrame:PointToObjectSpace(from).Z > 0 then 1 else -1
	end
	site.busyUntil = time() + SWING_S
	for _, l in site.leaves do
		-- open leaves are out of everyone's way: bodies and arrows pass
		l.slab.CanCollide = not open
		l.slab.CanQuery = not open
		local turn = if open then l.side * away * OPEN_ANGLE else 0
		local goal = l.hinge * CFrame.Angles(0, turn, 0) * CFrame.new(-l.side * l.wide / 2, 0, 0)
		TweenService:Create(l.slab, TweenInfo.new(SWING_S, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
	end
	Audio.play(if open then "door_open" else "door_close", site.spot)
	label(site)
end

-- Somebody standing in the opening? A Necromancer's servants don't count: the door shuts on them, and they come out of
-- the floor beside their master (`shutOn`). They follow so close that no door behind their master could be shut else.
local function blocked(site: Site): (boolean, { Combatants.Combatant })
	local half = (site.spot:GetAttribute("Width") :: number) / 2 + 0.6
	local dead: { Combatants.Combatant } = {}
	for _, c in Combatants.all() do
		local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and not c.fighter.dead then
			local p = site.spot.CFrame:PointToObjectSpace(root.Position)
			if math.abs(p.X) < half and math.abs(p.Z) < 1.8 and math.abs(p.Y) < 12 then
				if not c.master then
					return true, {}
				end
				table.insert(dead, c)
			end
		end
	end
	return false, dead
end

local function shutOn(dead: { Combatants.Combatant })
	local servants = AbilityService.servants
	if servants and #dead > 0 then
		task.delay(SWING_S, function() -- once the leaves are where they will be
			for _, c in dead do
				servants.fetch(c)
			end
		end)
	end
end

-- The player may use this door: alive, free to move and near it.
local function user(player: Player, site: Site): (RaidPlayers.RaidPlayer?, BasePart?)
	local rp = RaidPlayers.get(player)
	local c = rp and rp.combatant
	local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (rp and c and root) or rp.state ~= "alive" or c.model:GetAttribute("Climbing") then
		return nil, nil
	end
	local flat = (root.Position - site.spot.Position) * Vector3.new(1, 0, 1)
	if flat.Magnitude > Config.DoorReach + 3 then
		return nil, nil
	end
	return rp, root
end

local function useDoor(player: Player, site: Site)
	local rp, root = user(player, site)
	if not rp or not root or time() < site.busyUntil then
		return
	end
	local dead: { Combatants.Combatant } = {}
	if site.door.open then
		local somebody
		somebody, dead = blocked(site)
		if somebody then
			RaidPlayers.notify(player, "Something is in the doorway.")
			return
		end
	end
	if not Door.use(site.door) then
		RaidPlayers.notify(player, if site.door.barred then "It's barred." else "It's locked.")
		return
	end
	swing(site, root.Position)
	shutOn(dead)
	Noise.emit(site.spot.Position, Db.ai.door_noise_m, (rp.combatant :: Combatants.Combatant).model)
end

local function turnLock(player: Player, site: Site)
	if user(player, site) and time() >= site.busyUntil and Door.turnLock(site.door) then
		Audio.play("door_lock", site.spot)
		label(site)
	end
end

-- Bar the Door: the nearest one within some studs, for some seconds. Without `seconds` it only asks. Returns why not.
local function bar(at: Vector3, studs: number, seconds: number?): string?
	local best: Site?, bestD = nil, studs
	for _, site in sites do
		local p = site.spot.CFrame:PointToObjectSpace(at)
		local half = (site.spot:GetAttribute("Width") :: number) / 2
		local d = Vector3.new(math.max(0, math.abs(p.X) - half), 0, p.Z).Magnitude
		if d <= bestD and math.abs(p.Y) < 12 then
			best, bestD = site, d
		end
	end
	local site = best
	if not site then
		return "There is no door here to bar."
	elseif site.door.barred then
		return "It's barred already."
	elseif site.door.open and blocked(site) then
		return "Something is in the doorway."
	elseif seconds then
		local wasOpen = site.door.open
		Door.bar(site.door)
		if wasOpen then
			local _, dead = blocked(site)
			swing(site)
			shutOn(dead)
		else
			label(site)
		end
		Audio.play("door_lock", site.spot, 1.2, 0.8)
		task.delay(seconds, function()
			if sites[site.spot] == site then
				Door.unbar(site.door)
				Audio.play("door_lock", site.spot)
				label(site)
			end
		end)
	end
	return nil
end

local function prompt(
	site: { spot: BasePart },
	key: Enum.KeyCode,
	pad: Enum.KeyCode,
	hold: number,
	up: number
)
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText = "Door"
	pp.KeyboardKeyCode, pp.GamepadKeyCode = key, pad
	pp.HoldDuration = hold
	pp.MaxActivationDistance = Config.DoorReach
	pp.RequiresLineOfSight = false
	pp.UIOffset = Vector2.new(0, up)
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(0, 4, 0) -- handle height, not on the floor
	at.Parent = site.spot
	pp.Parent = at
	return pp
end

local function add(inst: Instance)
	if not inst:IsA("BasePart") or sites[inst] then
		return
	end
	local spot = inst :: BasePart
	local width = spot:GetAttribute("Width") :: number
	local tall = (spot:GetAttribute("Height") :: number) - UNDER
	local style = (spot:GetAttribute("Style") :: string?) or "mansion"
	local model = Instance.new("Model")
	model.Name = "Door"
	local leaves =
		{ leaf(model, spot, -1, width / 2, tall, style), leaf(model, spot, 1, width / 2, tall, style) }
	local bar = Instance.new("Part")
	bar.Name = "Bar"
	bar.Anchored = true
	bar.CanCollide, bar.CanQuery, bar.CanTouch, bar.CastShadow = false, false, false, false
	bar.Size = Vector3.new(math.min(width * 0.6, 6), 0.55, THICK + 0.9)
	bar.Color, bar.Material = Color3.fromRGB(150, 156, 170), Enum.Material.Metal
	bar.CFrame = spot.CFrame * CFrame.new(0, tall * 0.5, 0)
	bar.Parent = model
	model.Parent = spot.Parent

	local site: Site = {
		spot = spot,
		model = model,
		door = Door.new(),
		leaves = leaves,
		bar = bar,
		use = prompt({ spot = spot }, Enum.KeyCode.F, Enum.KeyCode.ButtonX, 0, 0),
		lock = prompt({ spot = spot }, Enum.KeyCode.G, Enum.KeyCode.DPadDown, Config.DoorLockS, 78),
		busyUntil = 0,
	}
	sites[spot] = site
	-- the prompt's timer runs on the player's own device, so the server times the hold as well
	local began: { [Player]: number } = {}
	site.lock.PromptButtonHoldBegan:Connect(function(player)
		began[player] = time()
	end)
	site.use.Triggered:Connect(function(player)
		useDoor(player, site)
	end)
	site.lock.Triggered:Connect(function(player)
		local since = began[player]
		began[player] = nil
		if since and time() - since >= Config.DoorLockS - 0.4 then
			turnLock(player, site)
		end
	end)
	spot.Destroying:Connect(function()
		sites[spot] = nil
	end)
	label(site)
end

-- A tap on a door on a touch screen. Returns true if `inst` is a door.
function DoorService.tapped(player: Player, inst: Instance): boolean
	local site = sites[inst :: any]
	if site then
		useDoor(player, site)
	end
	return site ~= nil
end

function DoorService.start()
	AbilityService.barDoor = bar
	for _, inst in CollectionService:GetTagged("Doorway") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("Doorway"):Connect(add)
end

return DoorService
