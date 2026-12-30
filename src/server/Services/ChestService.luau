--!strict
-- What is wrong with a chest (Core/Perils): darts, fire, a bell, or teeth. LootService owns what is inside; this decides
-- what happens before anyone sees it.
--   * Searching a trapped chest clicks first. The harm comes `fuse_s` later, so a roll or a step aside answers it, and a
--     raised guard stops darts. Then the chest opens, with loot from one floor deeper.
--   * Holding G for a few seconds looks the chest over: a trap is taken apart, and a mimic is caught unawares.
--   * Hitting a chest, or shooting it, sets off whatever is wrong with it.
-- The answer never leaves the server. What clients can see are the marks a careful player looks for.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
local Dodge = require(Shared.Core.Dodge)
local Dungeons = require(Shared.Core.Dungeons)
local Effects = require(Shared.Core.Effects)
local Perils = require(Shared.Core.Perils)
local Rng = require(Shared.Core.Rng)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Sounds = require(Shared.Sounds)
local Combatants = require(script.Parent.Combatants)
local LootService = require(script.Parent.LootService)
local MonsterService = require(script.Parent.MonsterService)
local Noise = require(script.Parent.Noise)
local ProjectileService = require(script.Parent.ProjectileService)
local RaidPlayers = require(script.Parent.RaidPlayers)

type Chest = {
	model: Model,
	body: BasePart,
	peril: Perils.Peril, -- "none" once it is over
	layer: number,
	busy: boolean, -- something is about to happen
	look: ProximityPrompt?,
	marks: { Instance }, -- what gives a trap away
	breathesAt: number,
}

local ChestService = {}
local S = Config.StudsPerMetre
local chests: { [Instance]: Chest } = {} -- by body and by model
local asleep: { [Chest]: boolean } = {} -- mimics nobody has woken
local swings: { Combatants.Combatant } = {}
local fx = Net.get("Peril")
local rng = Rng.new(Random.new():NextInteger(1, 2 ^ 31 - 1)) -- never from the map's seed, which clients know

local CAUGHT_MS = 1100 -- how long a mimic that was found out reels
local BELL_RINGS, BELL_EVERY_S = 4, 1.1
local BREATH_S = NumberRange.new(5, 9)
local BREATH_STUDS = 45 -- nobody further away could see it

local ordinary = Db.chestPerils[1] :: Perils.Peril
for _, p in Db.chestPerils do
	if p.id == "none" then
		ordinary = p
	end
end

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

local function rootOf(c: Combatants.Combatant): BasePart?
	return c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function sound(at: Instance, s: any, speed: number, volume: number, studs: number)
	local snd = Instance.new("Sound")
	snd.SoundId, snd.Volume, snd.PlaybackSpeed = s.id, volume, speed
	snd.RollOffMaxDistance = studs
	snd.Parent = at
	snd:Play()
	task.delay(6, function()
		snd:Destroy()
	end)
end

-- Marks ------------------------------------------------------------------------------------------

local function mark(chest: Chest, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = "Detail"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.Color, p.Material = size, color, material
	p.CFrame = chest.body.CFrame * at
	p.Parent = chest.model
	table.insert(chest.marks, p)
	return p
end

local function addMarks(chest: Chest)
	local size, id = chest.body.Size, chest.peril.id
	local front = -size.Z / 2 - 0.06
	if id == "darts" then
		-- a row of small holes under the lock
		for i = -2, 2 do
			mark(
				chest,
				Vector3.new(0.16, 0.16, 0.06),
				CFrame.new(i * 0.42, -size.Y * 0.12, front),
				Color3.fromRGB(20, 14, 22),
				Enum.Material.SmoothPlastic
			)
		end
	elseif id == "fire" then
		-- soot along the lid's edge
		mark(
			chest,
			Vector3.new(size.X * 0.7, 0.16, 0.05),
			CFrame.new(0, size.Y * 0.36, front + 0.02),
			Color3.fromRGB(36, 26, 26),
			Enum.Material.Slate
		)
	elseif id == "alarm" then
		-- a little brass bell at the side
		mark(
			chest,
			Vector3.new(0.12, 0.5, 0.12),
			CFrame.new(size.X / 2 + 0.16, size.Y * 0.34, 0),
			Color3.fromRGB(60, 50, 46),
			Enum.Material.Metal
		)
		local bell = mark(
			chest,
			Vector3.one * 0.42,
			CFrame.new(size.X / 2 + 0.16, size.Y * 0.1, 0),
			Color3.fromRGB(214, 160, 70),
			Enum.Material.Metal
		)
		bell.Shape = Enum.PartType.Ball
	end
end

-- A sleeping mimic's lid lifts a finger's width now and then.
local function breathe(chest: Chest)
	local size = chest.body.Size
	local hinge = chest.body.CFrame * CFrame.new(0, size.Y / 2, size.Z / 2)
	local turn = hinge * CFrame.Angles(math.rad(4), 0, 0) * hinge:Inverse()
	local info = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true)
	for _, p in chest.model:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Lid" or p.Name == "LidBand") then
			TweenService:Create(p, info, { CFrame = turn * p.CFrame }):Play()
		end
	end
end

-- What happens -------------------------------------------------------------------------------------

-- It is an ordinary chest from now on.
local function over(chest: Chest)
	LootService.enrich(chest.body, chest.peril.layer_bonus)
	chest.peril = ordinary
	chest.busy = false
	for _, m in chest.marks do
		m:Destroy()
	end
	chest.marks = {}
	if chest.look then
		chest.look:Destroy()
		chest.look = nil
	end
end

-- Hurt everyone the trap reaches, whoever they are: monsters and rivals too.
local function harm(chest: Chest, reached: (BasePart) -> boolean)
	local p, now = chest.peril, time() * 1000
	local from = chest.body.Position + Vector3.new(0, 1.5, 0)
	local bodies: { Instance } = { chest.model }
	for model in Combatants.all() do
		table.insert(bodies, model)
	end
	ray.FilterDescendantsInstances = bodies
	for _, c in table.clone(Combatants.all()) do
		local root = rootOf(c)
		if
			root
			and not c.fighter.dead
			and reached(root)
			and not (c.dodge and Dodge.invulnerable(c.dodge, Db.combat, now))
			and workspace:Raycast(from, root.Position - from, ray) == nil
		then
			local guarded = p.id == "darts" and c.fighter.blocking and Combatants.inFront(root, chest.body)
			if guarded then
				Combatants.tell("blocked", c, c)
			else
				Combatants.scorch(c, nil, p.damage, now)
				if not c.fighter.dead and c.statuses and p.over_time > 0 then
					local stat = if p.id == "fire" then "burn_per_s" else "poison_per_s"
					c.burnedBy = nil
					Effects.give(c.statuses, "chest_trap", stat, p.over_time, p.over_time_s, now)
				end
			end
		end
	end
end

local function goOff(chest: Chest)
	local p, body = chest.peril, chest.body
	local reach = p.reach_m * S
	fx:FireAllClients(p.id, body.CFrame, reach)
	if p.id == "darts" then
		sound(body, Sounds.swingLight, 1.6, 0.9, 90)
		harm(chest, function(root)
			local at = body.CFrame:PointToObjectSpace(root.Position)
			return math.abs(at.Y) < 7 and Perils.inDarts(p, (-at.Z - body.Size.Z / 2) / S, at.X / S)
		end)
	elseif p.id == "fire" then
		sound(body, Sounds.fire, 1.5, 1.2, 120)
		harm(chest, function(root)
			return (root.Position - body.Position).Magnitude <= reach
		end)
	elseif p.id == "alarm" then
		task.spawn(function()
			for _ = 1, BELL_RINGS do
				if not body.Parent then
					return
				end
				sound(body, Sounds.liftBell, 1.7, 0.9, 260)
				Noise.emit(body.Position, p.reach_m)
				task.wait(BELL_EVERY_S)
			end
		end)
	end
end

-- The click, the moment to get away, the harm; then whoever searched it sees what is inside.
local function spring(chest: Chest, by: Player?)
	chest.busy = true
	sound(chest.body, Sounds.lock, 1.5, 0.9, 60)
	fx:FireAllClients("click", chest.body.CFrame, chest.peril.reach_m * S)
	task.delay(chest.peril.fuse_s, function()
		if not chest.body.Parent then
			return
		end
		goOff(chest)
		over(chest)
		if by and by.Parent then
			LootService.open(chest.body, by)
		end
	end)
end

-- The chest gets up. It bites whoever opened it at once; one that was found out reels first.
local function wake(chest: Chest, by: Combatants.Combatant?, bites: boolean)
	chest.busy = true
	asleep[chest] = nil
	local body = chest.body
	local floor = body.Position - Vector3.new(0, body.Size.Y / 2, 0)
	local way = body.CFrame.LookVector
	local target = by and rootOf(by)
	if target then
		local to = (target.Position - floor) * Vector3.new(1, 0, 1)
		way = if to.Magnitude > 0.5 then to.Unit else way
	end
	local color, small, layer = body.Color, body.Size.X < 4, chest.layer
	chest.model:Destroy()
	local mimic = MonsterService.place("en_mimic", CFrame.lookAt(floor, floor + way), layer)
	for _, p in mimic.model:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Wood" then
			p.Color = color
		end
	end
	if small then
		mimic.model:ScaleTo(0.8)
	end
	local now = time() * 1000
	local root = rootOf(mimic)
	if root then
		sound(root, Sounds.swingHeavy, 0.6, 1, 120)
		if target and by then
			Noise.emit(target.Position, 12, by.model) -- it knows who touched it
		end
	end
	if bites then
		Combatants.attackWith(mimic, "mimic_bite", "overhead", now)
	else
		Combat.stagger(mimic.fighter, Db.combat, CAUGHT_MS, now)
	end
end

local function disturb(chest: Chest, by: Combatants.Combatant)
	if chest.busy or chest.peril.id == "none" then
		return
	elseif chest.peril.id == "mimic" then
		wake(chest, by, false)
	else
		spring(chest, nil)
	end
end

local FOUND: { [string]: string } = {
	darts = "Dart holes! You jam the spring. It's safe now.",
	fire = "It would have gone up in flames. You pull the fuse. It's safe now.",
	alarm = "There's a bell inside. You stuff it with cloth. It's safe now.",
	none = "Nothing wrong with this one.",
}

local function lookOver(chest: Chest, player: Player)
	local rp = RaidPlayers.get(player)
	local c = rp and rp.combatant
	local root = c and rootOf(c)
	if not (rp and c and root) or rp.state ~= "alive" or chest.busy then
		return
	elseif (root.Position - chest.body.Position).Magnitude > Config.LootRange then
		return
	elseif chest.peril.id == "mimic" then
		RaidPlayers.notify(player, "It's breathing!")
		wake(chest, c, false)
		return
	end
	RaidPlayers.notify(player, FOUND[chest.peril.id])
	if chest.peril.id ~= "none" then
		sound(chest.body, Sounds.lock, 0.9, 0.6, 40)
		fx:FireAllClients("disarmed", chest.body.CFrame, 0)
	end
	over(chest)
end

-- Setup --------------------------------------------------------------------------------------------

local function add(inst: Instance)
	local model = inst
	local body = if model:IsA("Model") then model.PrimaryPart else nil
	if not (model:IsA("Model") and body) or chests[model] or model:GetAttribute("Plain") then
		return
	end
	local chest: Chest = {
		model = model,
		body = body,
		peril = Perils.chest(
			rng,
			Db.chestPerils,
			model:GetAttribute("SourceTier") == "container_large",
			model:GetAttribute("Safe") == true
		),
		layer = Dungeons.floorAt(body.Position.X, Config.FloorApart), -- the floor a mimic belongs to
		busy = false,
		look = nil,
		marks = {},
		breathesAt = 0,
	}
	chests[model], chests[body] = chest, chest
	if chest.peril.id == "mimic" then
		asleep[chest] = true
	end
	addMarks(chest)

	local at = Instance.new("Attachment") -- a prompt of its own, above the one that opens it
	at.Position = Vector3.new(0, 1, 0)
	at.Parent = body
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Look it over"
	pp.ObjectText = (model:GetAttribute("Title") :: string?) or "Chest"
	pp.KeyboardKeyCode, pp.GamepadKeyCode = Enum.KeyCode.G, Enum.KeyCode.DPadDown
	pp.HoldDuration = Config.ChestCheckS
	pp.MaxActivationDistance = Config.LootRange - 2
	pp.RequiresLineOfSight = false
	pp.UIOffset = Vector2.new(0, 78)
	pp.Parent = at
	chest.look = pp
	-- the prompt's timer runs on the player's own device, so the server times the hold as well
	local began: { [Player]: number } = {}
	pp.PromptButtonHoldBegan:Connect(function(player)
		began[player] = time()
	end)
	pp.Triggered:Connect(function(player)
		local since = began[player]
		began[player] = nil
		if since and time() - since >= Config.ChestCheckS - 0.4 then
			lookOver(chest, player)
		end
	end)
	model.Destroying:Connect(function()
		chests[model], chests[body] = nil, nil
		asleep[chest] = nil
	end)
end

-- Outside the simulation step: chests that were struck, and mimics that breathe.
function ChestService.step(now: number)
	local struck = swings
	swings = {}
	for _, c in struck do
		local root = rootOf(c)
		if root and not c.fighter.dead then
			local box = root.CFrame * CFrame.new(0, 0, -c.reachStuds / 2)
			for key, chest in table.clone(chests) do
				if key == chest.body and (chest.body.Position - root.Position).Magnitude < 14 then
					local p = box:PointToObjectSpace(chest.body.Position)
					local pad = chest.body.Size.X / 3
					if
						math.abs(p.X) <= 2.25 + pad
						and math.abs(p.Y) <= 5
						and math.abs(p.Z) <= c.reachStuds / 2 + pad
					then
						disturb(chest, c)
					end
				end
			end
		end
	end
	for chest in asleep do
		if now >= chest.breathesAt then
			local first = chest.breathesAt == 0
			chest.breathesAt = now + math.random() * (BREATH_S.Max - BREATH_S.Min) + BREATH_S.Min
			local near = false
			for _, rp in RaidPlayers.all() do
				local root = rp.combatant and rootOf(rp.combatant)
				near = near
					or (root ~= nil and (root.Position - chest.body.Position).Magnitude < BREATH_STUDS)
			end
			if near and not first then
				breathe(chest)
			end
		end
	end
end

function ChestService.start()
	LootService.onSearch = function(body: BasePart, player: Player): boolean
		local chest = chests[body]
		if chest == nil then
			return true
		elseif chest.busy then
			return false
		elseif chest.peril.id == "none" then
			if chest.look then
				chest.look:Destroy() -- nothing left to look for
				chest.look = nil
			end
			return true
		end
		local rp = RaidPlayers.get(player)
		local c = rp and rp.combatant
		local root = c and rootOf(c)
		if not (rp and c and root) or rp.state ~= "alive" then
			return false
		elseif (root.Position - body.Position).Magnitude > Config.LootRange then
			return false
		elseif chest.peril.id == "mimic" then
			wake(chest, c, true)
		else
			spring(chest, player)
		end
		return false
	end
	Combatants.onSwing = function(c: Combatants.Combatant)
		table.insert(swings, c)
	end
	ProjectileService.onWorldHit = function(part: BasePart, shooter: Combatants.Combatant)
		local chest = part.Parent and chests[part.Parent]
		if chest then
			disturb(chest, shooter)
		end
	end
	for _, inst in CollectionService:GetTagged("LootContainer") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("LootContainer"):Connect(add)
end

return ChestService
