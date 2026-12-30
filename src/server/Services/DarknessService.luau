--!strict
-- The closing darkness in the raid (D-049; rules in Core/Darkness, numbers in Data/Raid/darkness.csv). One clock for
-- each dungeon's raid, started by the first player in; a dungeon without rows there (the cellars) stays light. On each floor the light shrinks towards the stairs, or a rope on
-- the last floor. Outside it lamps go out, torches reach half as far, monsters hit harder, and people lose health:
-- slowly at first, faster the longer they stay (Core/RaidTimeline.murkStep, raid_rules.csv).
--
-- Where the circle is now goes out as attributes of the floor's folder (Dark...). Clients draw it (client/Darkness);
-- where it will end is never sent.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Darkness = require(Shared.Core.Darkness)
local RaidTimeline = require(Shared.Core.RaidTimeline)
local Dungeons = require(Shared.Core.Dungeons)
local Db = require(Shared.Data.Db)
local Sounds = require(Shared.Sounds)
local Combatants = require(script.Parent.Combatants)
local ExtractionService = require(script.Parent.ExtractionService)
local LightService = require(script.Parent.LightService)
local RaidPlayers = require(script.Parent.RaidPlayers)

type FloorState = {
	dungeon: Dungeons.Dungeon,
	last: boolean, -- no stairs from here
	layer: number,
	folder: Instance,
	middle: Vector3,
	half: number,
	plan: Darkness.Plan,
	now: Darkness.Now,
	told: string, -- the last change players were told about
	lamps: { { fixture: Model, at: Vector3 } },
}

local DarknessService = {}
local floors: { FloorState } = {}
local startedAt: { [string]: number } = {} -- by dungeon id
local exposure: { [RaidPlayers.RaidPlayer]: number } = {}
local lastStep, lastLamps = 0, 0

local WARN_S = 45 -- a word of warning this long before a floor first starts to close
local LAMPS_EVERY_S = 0.5
local LAMPS_AT_ONCE = 10 -- lamps going out together, so the front rolls on instead of blinking

local function onFloor(f: FloorState, at: Vector3): boolean
	local reach = f.half + 40
	return math.abs(at.X - f.middle.X) <= reach and math.abs(at.Z - f.middle.Z) <= reach
end

local function floorAt(at: Vector3): FloorState?
	for _, f in floors do
		if onFloor(f, at) then
			return f
		end
	end
	return nil
end

-- Is this spot in the dark?
function DarknessService.covers(at: Vector3): boolean
	local f = floorAt(at)
	return f ~= nil and Darkness.covers(f.now.circle, at.X, at.Z)
end

-- How much harder a monster hits where it stands.
function DarknessService.monsterMult(at: Vector3): number
	return if DarknessService.covers(at) then Db.murk.p.monster_damage_mult else 1
end

local function planFloor(dungeon: Dungeons.Dungeon, folder: Instance, layer: number): FloorState?
	local middle, half = folder:GetAttribute("Middle"), folder:GetAttribute("Half")
	local cell = folder:GetAttribute("Cell")
	if typeof(middle) ~= "Vector3" or type(half) ~= "number" or type(cell) ~= "number" then
		return nil -- a map made by hand
	end
	local exits: { Darkness.Exit } = {}
	local kinds: { [string]: string } = { Extraction = "rope_climb", StairsDown = "stairs" }
	for tag, kind in kinds do
		for _, p in CollectionService:GetTagged(tag) do
			if
				p:IsA("BasePart")
				and p:IsDescendantOf(folder)
				and (tag == "StairsDown" or p:GetAttribute("Kind") == kind)
			then
				table.insert(exits, { kind = kind, x = p.Position.X, z = p.Position.Z })
			end
		end
	end
	local plan = Darkness.plan(
		Db.darkness,
		layer,
		{ x = middle.X, z = middle.Z, half = half, cell = cell, exits = exits },
		math.random(1, 1e6)
	)
	local lamps = {}
	for _, inst in CollectionService:GetTagged("LightFixture") do
		if inst:IsA("Model") and inst:IsDescendantOf(folder) then
			table.insert(lamps, { fixture = inst, at = inst:GetPivot().Position })
		end
	end
	return {
		dungeon = dungeon,
		last = not Dungeons.has(dungeon, layer + 1),
		layer = layer,
		folder = folder,
		middle = middle,
		half = half,
		plan = plan,
		now = Darkness.at(plan, 0),
		told = "",
		lamps = lamps,
	}
end

-- The raid begins, for the first player in; the others join the same clock.
function DarknessService.begin(dungeon: Dungeons.Dungeon)
	local all = workspace:FindFirstChild("Map")
	local map = all and all:FindFirstChild(dungeon.id)
	if startedAt[dungeon.id] or not map then
		return
	end
	if next(startedAt) == nil then
		lastStep = time()
	end
	startedAt[dungeon.id] = time()
	for layer = dungeon.first_floor, dungeon.first_floor + dungeon.floors - 1 do
		local closes = false
		for _, row in Db.darkness do
			closes = closes or row.layer == layer
		end
		local folder = closes and map:FindFirstChild("Floor" .. layer)
		local f = folder and planFloor(dungeon, folder, layer)
		if f then
			table.insert(floors, f)
		end
	end
end

-- The raid is over: a new dungeon starts in full light.
function DarknessService.reset(dungeon: Dungeons.Dungeon)
	startedAt[dungeon.id] = nil
	for i = #floors, 1, -1 do
		if floors[i].dungeon.id == dungeon.id then
			table.remove(floors, i)
		end
	end
end

local function toll(f: FloorState, speed: number)
	for _, rp in RaidPlayers.all() do
		local c = rp.combatant
		local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rp.state == "alive" and root and onFloor(f, root.Position) then
			local bell = Instance.new("Sound")
			bell.SoundId = Sounds.liftBell.id
			bell.Volume, bell.PlaybackSpeed = 0.5, speed
			bell.Parent = root
			bell:Play()
			task.delay(6, function()
				bell:Destroy()
			end)
		end
	end
end

local function announce(f: FloorState)
	local now, last = f.now, f.last
	local key, text = "", nil :: string?
	if now.state == "calm" and now.left <= WARN_S then
		key, text = "warn", "The darkness stirs at the edge of this floor. Soon it will close in."
	elseif now.state == "closing" then
		key = "stage" .. now.stage
		text = if now.stage < #f.plan
			then "The darkness is closing in. Stay in the light."
			elseif last then "The last of the light is going out. Climb out now!"
			else "The last of the light is going out. Take the stairs now!"
	elseif now.state == "gone" then
		key, text = "gone", "The darkness has swallowed this floor."
	end
	if text and key ~= f.told then
		f.told = key
		RaidPlayers.tellFloor(f.layer, text)
		toll(f, if now.state == "calm" then 0.8 else 0.55)
	end
end

local function publish(f: FloorState)
	local now, folder = f.now, f.folder
	local c = now.circle
	folder:SetAttribute("DarkState", now.state)
	folder:SetAttribute("DarkLeft", math.ceil(now.left))
	folder:SetAttribute("DarkAt", if c then Vector3.new(c.x, 0, c.z) else nil)
	folder:SetAttribute("DarkRadius", if c then c.r else nil)
end

local function snuff(f: FloorState)
	local circle, n = f.now.circle, 0
	if circle == nil then
		return
	end
	for _, l in f.lamps do
		if n >= LAMPS_AT_ONCE then
			return
		end
		if Darkness.covers(circle, l.at.X, l.at.Z) and l.fixture.Parent and LightService.isLit(l.fixture) then
			LightService.set(l.fixture, false)
			n += 1
		end
	end
end

-- A torch carried in the dark reaches less far.
local function dimTorch(character: Model, dark: boolean)
	local hand = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
	local torch = hand and hand:FindFirstChild("TorchLight")
	if not (torch and torch:IsA("PointLight")) then
		return
	end
	local full = (torch:GetAttribute("Full") :: number?) or torch.Range
	torch:SetAttribute("Full", full)
	torch.Range = if dark then full * Db.murk.p.light_radius_mult else full
end

function DarknessService.step(now: number)
	if next(startedAt) == nil then
		return
	end
	local dt = now - lastStep
	lastStep = now
	for _, f in floors do
		f.now = Darkness.at(f.plan, (now - startedAt[f.dungeon.id]) * Config.DarknessSpeed)
		publish(f)
		announce(f)
	end
	if now - lastLamps >= LAMPS_EVERY_S then
		lastLamps = now
		for _, f in floors do
			snuff(f)
		end
	end
	for _, rp in RaidPlayers.all() do
		local c = rp.combatant
		local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rp.state ~= "alive" or not c or not root then
			exposure[rp] = nil
			continue
		end
		local dark = DarknessService.covers(root.Position)
		local spent, damage = RaidTimeline.murkStep(Db.murk, exposure[rp] or 0, dark, dt)
		exposure[rp] = spent
		if (c.model:GetAttribute("InDark") == true) ~= dark then
			c.model:SetAttribute("InDark", if dark then true else nil)
		end
		dimTorch(c.model, dark)
		if damage > 0 then
			ExtractionService.excuse(rp, damage) -- it doesn't shake anyone off a rope
			Combatants.environmentDamage(c, damage)
		end
	end
end

return DarknessService
