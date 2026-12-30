--!strict
-- The floor bosses (D-049): carries out what Core/Boss decides. MonsterService owns the body, its ordinary blows and
-- its walking, as for any monster; this file does the special moves, the circles on the floor, waking, starting over
-- and what happens when it falls. Clients show it all (client/BossUi, through the BossFx remote).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Boss = require(Shared.Core.Boss)
local Config = require(Shared.Config)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Sounds = require(Shared.Sounds)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local ProjectileService = require(script.Parent.ProjectileService)
local RaidPlayers = require(script.Parent.RaidPlayers)

type Spawn = (enemyId: string, at: Vector3, made: (Model) -> ()) -> ()
type State = {
	row: any,
	layer: number,
	brain: Boss.Brain,
	arena: Boss.Arena,
	minions: { Model },
	spawn: Spawn,
	toldAt: number, -- when the floor last heard it wake
}

local BossService = {}
local S = Config.StudsPerMetre
local states: { [Model]: State } = {}
local fx = Net.get("BossFx")

local WALL_GAP = 2 -- RoomHalf (Greybox) stops this many studs short of the walls: whoever hugs one is still inside
local TELL_EVERY_S = 60

local function toMetres(v: Vector3): any
	return { x = v.X / S, y = v.Y / S, z = v.Z / S }
end

-- A boss's body has been made. `spawn` puts one of its helpers into the world.
function BossService.add(
	model: Model,
	row: any,
	layer: number,
	centre: Vector3,
	half: Vector3,
	seed: number,
	spawn: Spawn
): Boss.Brain
	local arena: Boss.Arena = {
		centre = toMetres(centre),
		half = toMetres(half + Vector3.new(WALL_GAP, 0, WALL_GAP)),
	}
	local brain = Boss.new(arena, Boss.moves(Db.bossMoves, row.id), seed)
	states[model] = {
		row = row,
		layer = layer,
		brain = brain,
		arena = arena,
		minions = {},
		spawn = spawn,
		toldAt = -math.huge,
	}
	model:SetAttribute("Boss", row.name)
	model:SetAttribute("MaxHealth", row.health)
	CollectionService:AddTag(model, "Boss")
	model.Destroying:Connect(function()
		states[model] = nil
	end)
	return brain
end

-- Blows from outside its hall do nothing: nobody wears it down from the doorway.
function BossService.outOfReach(model: Model, from: Vector3): boolean
	local s = states[model]
	return s ~= nil and not Boss.inside(s.arena, toMetres(from))
end

-- One of its helpers is beaten: it goes up in smoke, without loot.
function BossService.vanish(at: Vector3)
	fx:FireAllClients("rise", at)
end

local function bell(model: Model, speed: number)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local x = Instance.new("Sound")
	x.SoundId, x.Volume, x.PlaybackSpeed = Sounds.liftBell.id, 1, speed
	x.RollOffMinDistance, x.RollOffMaxDistance = 30, 500
	x.Parent = root
	x:Play()
	task.delay(8, function()
		x:Destroy()
	end)
end

local function alive(s: State): number
	for i = #s.minions, 1, -1 do
		local c = Combatants.get(s.minions[i])
		if not c or c.fighter.dead then
			table.remove(s.minions, i)
		end
	end
	return #s.minions
end

-- One of its circles goes off: a guard in front holds it, a roll's safe part passes through it.
local function strike(s: State, by: Combatants.Combatant, blast: Boss.Blast, mult: number, now: number)
	local hit: { Combatants.Combatant } = {}
	for _, c in Combatants.all() do
		local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c.fighter.team ~= "monsters" and not c.fighter.dead and root then
			local at = toMetres(root.Position)
			local dx, dz = at.x - blast.pos.x, at.z - blast.pos.z
			if dx * dx + dz * dz <= blast.radius * blast.radius and Boss.inside(s.arena, at) then
				table.insert(hit, c)
			end
		end
	end
	for _, c in hit do
		Combatants.strike(by, c, blast.damage * mult, { breaksGuard = false, parry = false }, now * 1000)
	end
end

-- One thought. `players` are those it can notice, in metres; `mult` is how much harder it hits here (the darkness).
-- Returns what MonsterService carries out: walking and ordinary blows.
function BossService.think(
	model: Model,
	c: Combatants.Combatant,
	now: number,
	pos: any,
	players: { any },
	mult: number
): any
	local s = states[model]
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (s and root) then
		return { state = "asleep", stop = true }
	end
	local f = c.fighter
	local intent = Boss.step(s.brain, Db.ai, now, pos, {
		health = f.health / f.maxHealth,
		players = players,
		minions = alive(s),
		busy = f.phase ~= "idle",
	})
	local feet = s.arena.centre.y * S -- the floor of its hall
	local function onFloor(v: any): Vector3
		return Vector3.new(v.x * S, feet, v.z * S)
	end

	if intent.woke then
		model:SetAttribute("Awake", true)
		bell(model, 0.5)
		fx:FireAllClients("wake", model)
		if now - s.toldAt >= TELL_EVERY_S then
			s.toldAt = now
			RaidPlayers.tellFloor(s.layer, `{s.row.name} is awake. The whole floor heard it.`)
		end
	end
	if intent.raged then
		bell(model, 0.7)
		fx:FireAllClients("rage", model)
	end
	if intent.casting then
		fx:FireAllClients("cast", model, intent.casting.name, intent.casting.cast_s)
		Noise.emit(root.Position, Db.ai.hit_noise_m, model)
	end
	for _, m in intent.marks do
		fx:FireAllClients("mark", onFloor(m.pos), m.radius * S, m.at - now, s.row.id)
	end
	for _, b in intent.blasts do
		fx:FireAllClients("blast", onFloor(b.pos), b.radius * S, s.row.id)
		strike(s, c, b, mult, now)
	end
	local spot = intent.blinkTo
	if spot then
		local to = Vector3.new(spot.x * S, root.Position.Y, spot.z * S)
		fx:FireAllClients("blink", root.Position, to)
		model:PivotTo(root.CFrame.Rotation + to)
	end
	local ring = intent.ring
	if ring then
		local skip: { Instance } = { model }
		for _, other in Combatants.all() do
			if other.fighter.team == "monsters" then
				table.insert(skip, other.model)
			end
		end
		-- from chest height of a player, not of the boss
		local from = Vector3.new(root.Position.X, feet + 3, root.Position.Z)
		for i = 1, ring.count do
			local a = i / ring.count * 2 * math.pi
			local dir = Vector3.new(math.cos(a), 0.05, math.sin(a))
			ProjectileService.fire(
				c,
				ring.ref,
				from + dir * 2,
				dir,
				ring.damage * mult,
				skip,
				nil,
				nil,
				nil,
				14
			)
		end
	end
	local call = intent.summon
	if call then
		for _, at in call.at do
			fx:FireAllClients("rise", onFloor(at))
			s.spawn(call.enemy, onFloor(at), function(minion)
				table.insert(s.minions, minion)
			end)
		end
	end
	if intent.reset then
		f.health = f.maxHealth
		model:SetAttribute("Awake", nil)
		for _, minion in s.minions do
			minion:Destroy()
		end
		table.clear(s.minions)
	end
	return intent
end

-- It is beaten: its hoard opens, and everyone on the floor knows there is something worth taking.
function BossService.fell(model: Model)
	local s = states[model]
	if not s then
		return
	end
	states[model] = nil
	for _, chest in CollectionService:GetTagged("LootContainer") do
		if chest:GetAttribute("Sealed") == s.row.id then
			chest:SetAttribute("Sealed", nil)
			local body = if chest:IsA("Model") then chest.PrimaryPart else nil
			if body then
				local glow = Instance.new("PointLight")
				glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 206, 110), 18, 2
				glow.Shadows = false
				glow.Parent = body
			end
		end
	end
	RaidPlayers.tellFloor(s.layer, `{s.row.name} has fallen. The hoard is open.`)
end

return BossService
