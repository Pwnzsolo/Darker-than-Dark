--!strict
-- The floor bosses (D-049): carries out what Core/Boss decides. MonsterService owns the body, its ordinary blows and
-- its walking, as for any monster; this file does the special moves, the circles on the floor, waking, starting over
-- and what happens when it falls. Clients show it all (client/BossUi, through the BossFx remote).
-- What sweeps over the floor (D-070: lanes, rings, the beam, pools of lava) is judged every step, not every thought:
-- a roll or a jump has to count at the moment it passes.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Boss = require(Shared.Core.Boss)
local BossHazard = require(Shared.Core.BossHazard)
local Combat = require(Shared.Core.Combat)
local Impact = require(Shared.Core.Impact)
local Config = require(Shared.Config)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local ProjectileService = require(script.Parent.ProjectileService)
local RaidPlayers = require(script.Parent.RaidPlayers)

type Spawn = (enemyId: string, at: Vector3, made: (Model) -> ()) -> ()
type Combatant = Combatants.Combatant
type State = {
	row: any,
	layer: number,
	brain: Boss.Brain,
	arena: Boss.Arena,
	minions: { Model },
	spawn: Spawn,
	toldAt: number, -- when the floor last heard it wake
	copies: { Model }, -- false ones of it (mirror)
	hearts: { Model }, -- crystals that feed its shell
	struck: boolean, -- its last rush hit somebody
	seen: { [Player]: number }, -- who has been in this fight, and when last
	players: number,
	rush: Rush?,
	waves: { Wave },
	beam: Beam?,
	pools: { Pool },
	mult: number, -- how much harder it hits here (the darkness)
}
type Rush = { from: any, to: any, radius: number, move: any, at: number, hit: { [Combatant]: boolean } }
type Wave = { pos: any, move: any, at: number, r: number, hit: { [Combatant]: boolean } }
type Beam = { pos: any, from: number, to: number, move: any, at: number, burned: { [Combatant]: number } }
type Pool = { pos: any, radius: number, ends: number, burned: { [Combatant]: number } }

local BossService = {}
local S = Config.StudsPerMetre
local states: { [Model]: State } = {}
local fx = Net.get("BossFx")

local WALL_GAP = 2 -- RoomHalf (Greybox) stops this many studs short of the walls: whoever hugs one is still inside
local TELL_EVERY_S = 60
local POOL_EVERY_S = 0.5
local HEART_COVER_M = 1.2 -- a crystal is this wide to hide behind, from its middle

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
		copies = {},
		hearts = {},
		struck = false,
		seen = {},
		players = 1,
		rush = nil,
		waves = {},
		beam = nil,
		pools = {},
		mult = 1,
	}
	model:SetAttribute("Boss", row.name)
	model:SetAttribute("MaxHealth", row.health)
	CollectionService:AddTag(model, "Boss")
	model.Destroying:Connect(function()
		states[model] = nil
	end)
	return brain
end

-- How much of a blow from there it feels: nothing from outside its hall, little behind its shell, more while it is
-- helpless, and less for each player in the fight.
function BossService.takenMult(model: Model, from: Vector3): number
	local s = states[model]
	if not s then
		return 1
	end
	return if Boss.inside(s.arena, toMetres(from))
		then Boss.takenMult(s.brain, Db.ai, time(), s.players)
		else 0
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

local function bell(model: Model, faster: number)
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		Audio.play("boss_bell", root, 1, faster)
	end
end

local function standing(list: { Model }): number
	for i = #list, 1, -1 do
		local c = Combatants.get(list[i])
		if not c or c.fighter.dead then
			table.remove(list, i)
		end
	end
	return #list
end

local function clear(list: { Model })
	for _, m in table.clone(list) do
		local root = m:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			BossService.vanish(root.Position)
		end
		m:Destroy()
	end
	table.clear(list)
end

local function each(s: State, visit: (Combatant, BasePart, any) -> ())
	local here: { { any } } = {}
	for _, c in Combatants.all() do
		local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c.fighter.team ~= "monsters" and not c.fighter.dead and root then
			local at = toMetres(root.Position)
			if Boss.inside(s.arena, at) then
				table.insert(here, { c, root, at })
			end
		end
	end
	for _, h in here do -- a blow can remove somebody from the list above
		visit(h[1], h[2], h[3])
	end
end

-- One of its special blows: a guard in front holds it, a roll's safe part passes through it. One that lands can fell.
local function strike(
	s: State,
	by: Combatant,
	c: Combatant,
	damage: number,
	knock: number,
	now: number
): string
	local ms = now * 1000
	local result = Combatants.strike(by, c, damage * s.mult, { breaksGuard = false, parry = false }, ms)
	if result == "hit" and knock > 0 then
		local happened = Impact.hold(
			c.fighter,
			Db.combat,
			Db.abilities.p,
			"knockdown",
			knock,
			c.weight or 1,
			c.player ~= nil,
			ms
		)
		if happened then
			Combatants.tell(if happened == "knockdown" then "downed" else "staggered", c, by)
		end
	end
	return result
end

-- Something solid of the hall (a pillar) between it and somebody.
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
sight.RespectCanCollide = true
local function covered(s: State, from: any, to: any, height: number): boolean
	local hearts = {}
	for _, m in s.hearts do
		local root = m:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(hearts, toMetres(root.Position))
		end
	end
	if BossHazard.covered(from, to, hearts, HEART_COVER_M) then
		return true
	end
	local bodies: { Instance } = {}
	for m in Combatants.all() do
		table.insert(bodies, m)
	end
	sight.FilterDescendantsInstances = bodies
	local a = Vector3.new(from.x * S, height, from.z * S)
	return workspace:Raycast(a, Vector3.new(to.x * S, height, to.z * S) - a, sight) ~= nil
end

-- Everything of its that sweeps over the floor, every step.
local function sweep(model: Model, s: State, by: Combatant, now: number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local feet = s.arena.centre.y * S
	local rush = s.rush
	if rush then
		local t = math.clamp((now - rush.at) / rush.move.time_s, 0, 1)
		local at = BossHazard.along(rush.from, rush.to, t)
		local way = Vector3.new(rush.to.x - rush.from.x, 0, rush.to.z - rush.from.z)
		local spot = Vector3.new(at.x * S, root.Position.Y, at.z * S)
		root.CFrame = if way.Magnitude > 0.01 then CFrame.lookAt(spot, spot + way) else CFrame.new(spot)
		root.AssemblyLinearVelocity = Vector3.zero
		each(s, function(c, _, p)
			if not rush.hit[c] and BossHazard.fromLine(p, rush.from, at) <= rush.radius then
				rush.hit[c] = true
				local result = strike(s, by, c, rush.move.damage, rush.move.knock_s, now)
				s.struck = s.struck or result == "hit" or result == "killed"
			end
		end)
		if t >= 1 then
			s.rush = nil
		end
	end
	for i = #s.waves, 1, -1 do
		local w = s.waves[i]
		if now >= w.at then
			local reach = w.move.radius_m
			local r1 = math.min(reach, (now - w.at) / w.move.time_s * reach)
			each(s, function(c, cRoot, p)
				local hum = c.model:FindFirstChildOfClass("Humanoid")
				local up = cRoot.Position.Y - cRoot.Size.Y / 2 - (if hum then hum.HipHeight else 2) - feet
				local d = math.sqrt((p.x - w.pos.x) ^ 2 + (p.z - w.pos.z) ^ 2)
				if
					not w.hit[c]
					and up < Db.ai.boss_wave_jump_m * S
					and BossHazard.swept(d, w.r, r1, Db.ai.boss_wave_width_m)
				then
					w.hit[c] = true
					strike(s, by, c, w.move.damage, w.move.knock_s, now)
				end
			end)
			w.r = r1
			if r1 >= reach then
				table.remove(s.waves, i)
			end
		end
	end
	local beam = s.beam
	if beam then
		local t = (now - beam.at) / beam.move.time_s
		local tip =
			BossHazard.beamEnd(beam.pos, BossHazard.beamAngle(beam.from, beam.to, t), Db.ai.boss_beam_m)
		local flat = Vector3.new(tip.x - beam.pos.x, 0, tip.z - beam.pos.z)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		each(s, function(c, cRoot, p)
			local last = beam.burned[c]
			if
				(last == nil or now - last >= Db.ai.boss_beam_every_s)
				and BossHazard.fromLine(p, beam.pos, tip) <= beam.move.radius_m
				and not covered(s, beam.pos, p, cRoot.Position.Y)
			then
				beam.burned[c] = now
				strike(s, by, c, beam.move.damage, beam.move.knock_s, now)
			end
		end)
		if t >= 1 then
			s.beam = nil
		end
	end
	for i = #s.pools, 1, -1 do
		local pool = s.pools[i]
		if now >= pool.ends then
			table.remove(s.pools, i)
			continue
		end
		each(s, function(c, _, p)
			local d = math.sqrt((p.x - pool.pos.x) ^ 2 + (p.z - pool.pos.z) ^ 2)
			if d <= pool.radius and now - (pool.burned[c] or 0) >= POOL_EVERY_S then
				pool.burned[c] = now
				Combatants.scorch(c, by, Db.ai.boss_pool_dps * POOL_EVERY_S * s.mult, now * 1000)
			end
		end)
	end
end

-- After every simulation step (Main).
function BossService.step(now: number)
	for model, s in table.clone(states) do
		local c = Combatants.get(model)
		if c and not c.fighter.dead and model:FindFirstChild("HumanoidRootPart") then
			sweep(model, s, c, now)
		end
	end
end

-- Where a false one of it stood goes off a moment later.
local function burst(s: State, at: Vector3)
	local now = time()
	local blast = Boss.copyBroken(s.brain, toMetres(at), now)
	if blast then
		local floor = Vector3.new(at.X, s.arena.centre.y * S, at.Z)
		fx:FireAllClients("mark", floor, blast.radius * S, blast.at - now, s.row.id)
	end
end

-- A false one of it was broken (MonsterService).
function BossService.broken(copy: Model, at: Vector3)
	for _, s in states do
		local i = table.find(s.copies, copy)
		if i then
			table.remove(s.copies, i)
			burst(s, at)
		end
	end
end

-- Everything it called or left lying about goes with it.
local function clearAll(model: Model, s: State)
	for _, list in { s.minions, s.copies, s.hearts } do
		clear(list)
	end
	s.rush, s.beam = nil, nil
	table.clear(s.waves)
	table.clear(s.pools)
	table.clear(s.seen)
	for _, name in { "Hiding", "Shell", "ExposedUntil" } do
		model:SetAttribute(name, nil)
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
	s.mult = mult
	-- how many are in this fight, counting whoever just fell or stepped out
	for _, other in Combatants.all() do
		local oRoot = other.player and other.model:FindFirstChild("HumanoidRootPart")
		if oRoot and oRoot:IsA("BasePart") and not other.fighter.dead then
			if Boss.inside(s.arena, toMetres(oRoot.Position)) then
				s.seen[other.player :: Player] = now
			end
		end
	end
	s.players = 0
	for player, at in table.clone(s.seen) do
		if now - at > Db.ai.boss_party_hold_s then
			s.seen[player] = nil
		else
			s.players += 1
		end
	end
	local intent = Boss.step(s.brain, Db.ai, now, pos, {
		health = f.health / f.maxHealth,
		players = players,
		minions = standing(s.minions),
		busy = f.phase ~= "idle",
		struck = s.struck,
		copies = standing(s.copies),
		hearts = standing(s.hearts),
	})
	local feet = s.arena.centre.y * S -- the floor of its hall
	-- the real one and the false ones all stand alike
	local function faceMiddle(who: Model)
		local at = who:FindFirstChild("HumanoidRootPart")
		if at and at:IsA("BasePart") then
			local c0 = s.arena.centre
			at.CFrame = CFrame.lookAt(at.Position, Vector3.new(c0.x * S, at.Position.Y, c0.z * S))
		end
	end
	local function onFloor(v: any): Vector3
		return Vector3.new(v.x * S, feet, v.z * S)
	end

	-- what its body shows (client WeaponVisuals and BossLimbs)
	local cast = s.brain.cast
	model:SetAttribute(
		"Act",
		if intent.state == "cast" and cast then "cast_" .. cast.move.kind else intent.state
	)
	if intent.woke then
		model:SetAttribute("Awake", true)
		bell(model, 1)
		fx:FireAllClients("wake", model)
		if now - s.toldAt >= TELL_EVERY_S then
			s.toldAt = now
			RaidPlayers.tellFloor(s.layer, `{s.row.name} is awake. The whole floor heard it.`)
		end
	end
	if intent.raged then
		bell(model, 1.4)
		fx:FireAllClients("rage", model)
	end
	if intent.casting then
		fx:FireAllClients("cast", model, intent.casting.name, intent.casting.cast_s, intent.casting.move)
		Noise.emit(root.Position, Db.ai.hit_noise_m, model)
	end
	for _, m in intent.marks do
		fx:FireAllClients("mark", onFloor(m.pos), m.radius * S, m.at - now, s.row.id)
	end
	for _, b in intent.blasts do
		fx:FireAllClients("blast", onFloor(b.pos), b.radius * S, s.row.id)
		each(s, function(other, _, at)
			local dx, dz = at.x - b.pos.x, at.z - b.pos.z
			if dx * dx + dz * dz <= b.radius * b.radius then
				strike(s, c, other, b.damage, b.knock, now)
			end
		end)
		if b.linger > 0 then
			table.insert(s.pools, { pos = b.pos, radius = b.radius, ends = now + b.linger, burned = {} })
			fx:FireAllClients("pool", onFloor(b.pos), b.radius * S, b.linger)
		end
		if b.drop then
			s.spawn(b.drop, onFloor(b.pos), function(minion)
				table.insert(s.minions, minion)
			end)
		end
	end
	local lane = intent.lane
	if lane then
		s.struck = false
		fx:FireAllClients(
			"lane",
			onFloor(lane.from),
			onFloor(lane.to),
			lane.radius * S,
			lane.at - now,
			s.row.id
		)
	end
	local rush = intent.rush
	if rush then
		s.rush = {
			from = rush.from,
			to = rush.to,
			radius = rush.move.radius_m,
			move = rush.move,
			at = now,
			hit = {},
		}
		fx:FireAllClients("rush", model, onFloor(rush.to), rush.move.time_s)
	end
	local wave = intent.wave
	if wave then
		for i = 1, if s.brain.raging then 2 else wave.count do
			local at = now + (i - 1) * Db.ai.boss_wave_gap_s
			table.insert(s.waves, { pos = pos, move = wave, at = at, r = 0, hit = {} })
			fx:FireAllClients("wave", onFloor(pos), wave.radius_m * S, wave.time_s, at - now, s.row.id)
		end
	end
	local aim = intent.aim
	if aim then
		fx:FireAllClients("aim", model, aim.from, aim.to, aim.move.cast_s, aim.move.radius_m * S)
	end
	local beam = intent.beam
	if beam then
		s.beam = { pos = pos, from = beam.from, to = beam.to, move = beam.move, at = now, burned = {} }
		fx:FireAllClients("beam", model, beam.from, beam.to, beam.move.time_s, beam.move.radius_m * S)
	end
	local spot = intent.blinkTo
	if spot then
		local to = Vector3.new(spot.x * S, root.Position.Y, spot.z * S)
		fx:FireAllClients("blink", root.Position, to)
		model:PivotTo(root.CFrame.Rotation + to)
	end
	local mirror = intent.mirror
	if mirror then
		c.statuses = {} -- an old burn would give it away at once
		c.burn = nil
		for _, at in mirror.at do
			fx:FireAllClients("rise", onFloor(at))
			s.spawn(mirror.move.ref, onFloor(at), function(copy)
				if s.brain.mirror then
					faceMiddle(copy)
					table.insert(s.copies, copy)
				else
					copy:Destroy()
				end
			end)
		end
		faceMiddle(model)
		model:SetAttribute("Hiding", true)
	end
	if intent.unmask then
		model:SetAttribute("Hiding", nil)
		if intent.unmask == "missed" then -- every false one goes off at once
			for _, copy in s.copies do
				local at = copy:FindFirstChild("HumanoidRootPart")
				if at and at:IsA("BasePart") then
					burst(s, at.Position)
				end
			end
		end
		clear(s.copies)
	end
	local shell = intent.shell
	if shell then
		model:SetAttribute("Shell", true)
		for _, at in shell.at do
			s.spawn(shell.move.ref, onFloor(at), function(heart)
				if s.brain.shell then
					table.insert(s.hearts, heart)
					fx:FireAllClients("heart", model, heart)
				else
					heart:Destroy()
				end
			end)
		end
	end
	if intent.shellEnds then
		model:SetAttribute("Shell", nil)
		clear(s.hearts)
		fx:FireAllClients("shatter", model, intent.shellEnds == "broken")
	end
	if intent.exposed then
		s.rush, s.beam = nil, nil
		Combat.stagger(f, Db.combat, intent.exposed * 1000, now * 1000)
		model:SetAttribute("ExposedUntil", workspace:GetServerTimeNow() + intent.exposed)
		fx:FireAllClients("exposed", model, intent.exposed)
		Noise.emit(root.Position, Db.ai.hit_noise_m, model)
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
		clearAll(model, s)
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
	clearAll(model, s)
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
