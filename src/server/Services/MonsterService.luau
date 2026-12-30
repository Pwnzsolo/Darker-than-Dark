--!strict
-- Monsters in the raid. Map setup: tag a Part "MonsterSpawn" with attributes
--   Enemy (default "en_hollowed"), Count (default 3).
-- Decisions come from the pure brains in Core (Hollowed, Lampwraith, Bonewright); this file gathers
-- what they sense, moves models, starts attacks, and carries out side effects (snuffing lights).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
local Hollowed = require(Shared.Core.Hollowed)
local Lampwraith = require(Shared.Core.Lampwraith)
local Bonewright = require(Shared.Core.Bonewright)
local Creature = require(Shared.Core.Creature)
local Dungeons = require(Shared.Core.Dungeons)
local Impact = require(Shared.Core.Impact)
local Pressure = require(Shared.Core.Pressure)
local Slumber = require(Shared.Core.Slumber)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local LootService = require(script.Parent.LootService)
local RaidPlayers = require(script.Parent.RaidPlayers)
local ProjectileService = require(script.Parent.ProjectileService)
local AbilityService = require(script.Parent.AbilityService)
local LightService = require(script.Parent.LightService)
local BossService = require(script.Parent.BossService)
local DarknessService = require(script.Parent.DarknessService)
local Tracks = require(script.Parent.Tracks)
local Abilities = require(Shared.Core.Abilities)
local MonsterModels = require(script.Parent.Parent.MonsterModels)
local Effects = require(Shared.Core.Effects)

type Monster = {
	model: Model,
	row: any,
	kind: string, -- "hollowed" | "lampwraith" | "bonewright" (every archer and thrower) | "creature" (Core/Creature)
	-- | "boss" (Core/Boss, BossService)
	brain: any,
	combatant: Combatants.Combatant,
	lastAttack: number,
	restUntil: number?, -- Lampwraith: ignores fixtures until then, so the map doesn't go dark too fast
	taunt: { by: Model, until_: number }?, -- a War Cry: only this player exists for it until then (seconds)
	aimAt: Model?, -- Bonewright: who the shot being drawn is for
	home: Vector3, -- where it spawned; idle wandering stays in sight of it (its own room)
	roomCentre: Vector3?, -- its room's floor box, when the map says (Greybox); idle wandering stays inside
	roomHalf: Vector3?,
	chargeTo: Vector3?, -- Demon Brute: where the charge under way is heading
	thoughtAt: number,
	layer: number, -- the floor it lives on
	order: number, -- no two have the same (Core/Pressure)
	prey: Model?, -- the player it was after at the last thought, and how far off they were (metres)
	preyD: number,
	slumber: Slumber.State, -- whether its body stands still to save work
}

local KIND = {
	en_lampwraith = "lampwraith",
	en_bonewright = "bonewright",
	en_goblin_archer = "bonewright",
	en_imp = "bonewright",
	en_goblin = "creature",
	en_ooze_cube = "creature",
	en_ooze_small = "creature",
	en_gnoll = "creature",
	en_troll = "creature",
	en_demon_brute = "creature",
	en_stone_golem = "creature",
	en_geode = "creature",
	en_countess = "boss",
	en_troll_king = "boss",
	en_archfiend = "boss",
	en_mimic = "creature",
	en_mirror = "still", -- what a boss sets up in its hall: it stands there until it is broken
	en_crystal_heart = "still",
}
-- Which of Core/Creature's habits each one has.
local HABIT: { [string]: Creature.Kind } = {
	en_goblin = "goblin",
	en_gnoll = "gnoll",
	en_troll = "troll",
	en_demon_brute = "demon",
	en_stone_golem = "golem",
	en_geode = "geode",
}
local function kindOf(row: any): string
	return (KIND :: { [string]: string })[row.id] or "hollowed"
end

-- Each monster's everyday attack (attacks.csv).
local ATTACK: { [string]: string } = {
	en_werewolf = "werewolf_claws",
	en_vampire = "vampire_claws",
	en_goblin = "goblin_stab",
	en_ooze_cube = "ooze_bump",
	en_ooze_small = "ooze_bump",
	en_gnoll = "gnoll_slash",
	en_troll = "troll_club",
	en_demon_brute = "demon_fists",
	en_stone_golem = "golem_pound",
	en_geode = "geode_bite",
	en_countess = "countess_claws",
	en_troll_king = "troll_king_club",
	en_archfiend = "archfiend_fists",
	en_mimic = "mimic_bite",
}
-- Shooters: the attack and the projectile (projectiles.csv) for one shot and for a volley.
type Shots = { shot: string, volley: string, missile: string, volleyMissile: string }
local ARCHER: Shots = {
	shot = "bonewright_shot",
	volley = "bonewright_volley",
	missile = "arrow",
	volleyMissile = "volley_arrow",
}
local SHOTS: { [string]: Shots } = {
	en_goblin_archer = {
		shot = "goblin_shot",
		volley = "goblin_volley",
		missile = "arrow",
		volleyMissile = "volley_arrow",
	},
	en_imp = {
		shot = "imp_throw",
		volley = "imp_throw",
		missile = "firebolt",
		volleyMissile = "firebolt",
	},
}
local DRAIN = 0.5 -- share of a landed hit's damage a vampire heals

local MonsterService = {}
local monsters: { [Model]: Monster } = {}
local S = Config.StudsPerMetre
local seed = 1
local REACH = Db.ai.lunge_range_m * S + 2 -- how far a blow reaches, in studs
local turns = Pressure.new() -- who of a pack may go for which player now
local built: { [number]: number } = {} -- floor -> how often it was built anew, so nothing old turns up on it

local function toMetres(p: Vector3): Hollowed.Vec
	return { x = p.X / S, y = p.Y / S, z = p.Z / S }
end

local function toStuds(v: Hollowed.Vec): Vector3
	return Vector3.new(v.x * S, v.y * S, v.z * S)
end

-- A curved bow with its string, held across the palm: upright once the arm is raised to shoot
-- (client Poses "draw"). Points are in the hand's space: -Y runs along the fingers, Z along the bow.
local function addBow(model: Model, hand: BasePart)
	local WOOD, STRING = Color3.fromRGB(92, 64, 40), Color3.fromRGB(220, 214, 196)
	local function piece(a: Vector3, b: Vector3, thick: number, color: Color3)
		local p = Instance.new("Part")
		p.Name = "Bow"
		p.Size = Vector3.new(thick, thick, (b - a).Magnitude + 0.05)
		p.Color = color
		p.Material = if color == WOOD then Enum.Material.Wood else Enum.Material.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = hand.CFrame * CFrame.lookAt((a + b) / 2, b, Vector3.xAxis)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hand, p
		weld.Parent = p
		p.Parent = model
	end
	for _, s in { 1, -1 } do
		piece(Vector3.new(0, -0.2, 0), Vector3.new(0, -0.05, 1.1 * s), 0.24, WOOD)
		piece(Vector3.new(0, -0.05, 1.1 * s), Vector3.new(0, 0.55, 2 * s), 0.17, WOOD)
	end
	piece(Vector3.new(0, 0.55, 2), Vector3.new(0, 0.55, -2), 0.05, STRING)
end

local function buildModel(row: any): Model
	local model = MonsterModels.get(row.id)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false -- saved models may be anchored; monsters must move
		end
	end
	if not model:FindFirstChildOfClass("Humanoid") then
		Instance.new("Humanoid").Parent = model
	end
	local rootPart = model:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then
		model.PrimaryPart = rootPart
	end
	model.Name = row.name
	model:SetAttribute("Monster", row.id)
	if row.id == "en_bonewright" or row.id == "en_goblin_archer" then
		local hand = model:FindFirstChild("LeftHand") or model:FindFirstChild("Left Arm")
		if hand and hand:IsA("BasePart") then
			addBow(model, hand)
		end
	end
	if row.id == "en_lampwraith" then
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(150, 200, 255)
			glow.Range = 9
			glow.Brightness = 0.5
			glow.Shadows = false
			glow.Parent = head
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = hum
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.WalkSpeed = row.move_speed / 100 * S
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	-- they climbed pillars, barrels and players, and got stuck on top
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	if row.id == "en_lampwraith" then
		hum.AutomaticScalingEnabled = false -- scaling resets HipHeight when the model enters the world
		hum.HipHeight += 1.2 -- hovers
	end
	return model
end

-- `second`: every other one of a pack (Core/Creature: the gnoll that circles).
local function spawnOne(
	row: any,
	at: Vector3,
	roomCentre: Vector3?,
	roomHalf: Vector3?,
	layer: number,
	second: boolean?,
	called: boolean? -- by a boss: no loot and no XP, or a fight could be milked for both
): Combatants.Combatant
	local dungeon = Dungeons.ofFloor(Db.dungeonRows, layer)
	local depth = 1
	if dungeon then
		row, depth = Dungeons.enemy(dungeon, row), Dungeons.depth(dungeon, layer)
	end
	local kind = kindOf(row)
	local model = buildModel(row)
	model:PivotTo(CFrame.new(at + Vector3.new(0, if kind == "boss" or kind == "still" then 6 else 3, 0)))
	model.Parent = workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil) -- the server moves monsters
	end)
	seed += 1
	local fighter = Combat.newFighter(
		{ base_health = row.health, resource_max = 100, resource_regen = 25 },
		{ armor = row.armor_phys, team = "monsters" }
	)
	if table.find(string.split(row.weakness, "|"), "head") then
		fighter.zoneMult = { head = 2 }
	elseif row.id == "en_ooze_cube" or row.id == "en_ooze_small" then
		fighter.zoneMult = { head = 1 } -- one lump of jelly: no head to aim for
	end
	local m: Monster
	local c: Combatants.Combatant = {
		model = model,
		fighter = fighter,
		weaponFamily = kindOf(row),
		weaponDamage = row.damage,
		reachStuds = if kind == "boss" then Db.ai.boss_reach_m * S + 3 else REACH,
		player = nil,
		attackHeldSince = nil,
		wantBlock = false,
		swingDir = "overhead",
		checkedWall = true,
		weight = if kind == "still" then 0 else Impact.weight(row.tier, Db.abilities.p),
		onDeath = function(_self, by)
			monsters[model] = nil
			local pos = root.Position
			if called then
				BossService.broken(model, pos)
				BossService.vanish(pos)
				model:Destroy()
				return
			end
			RaidPlayers.credit(by, row.id)
			BossService.fell(model)
			LootService.dropBody(
				row.name,
				pos,
				LootService.rollContainer(row.loot_table, row.source_tier, depth),
				model
			)
			local room, half = roomCentre, roomHalf
			model:Destroy() -- the corpse copy replaces it
			if row.id == "en_ooze_cube" then
				-- a moment later, or the swing that split it would beat both halves too
				local mine = built[layer]
				task.delay(0.5, function()
					for _, x in if mine == built[layer] then { -2, 2 } else {} do
						spawnOne(Db.enemies.en_ooze_small, pos + Vector3.new(x, -2.5, 0), room, half, layer)
					end
				end)
			end
		end,
	}
	if kind == "boss" then
		c.outOfReach = function(_self, from)
			return BossService.outOfReach(model, from)
		end
		c.takenFrom = function(_self, from)
			return BossService.takenMult(model, from)
		end
	elseif kind == "bonewright" then
		c.ranged = true
		-- the arrow leaves when the draw turns active, aimed at the target as it stands then
		c.onActive = function(self, _now)
			local target = m and m.aimAt
			local tRoot = target and target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not tRoot then
				return
			end
			local from = root.Position + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 1.5
			local skip: { Instance } = {}
			for other in monsters do
				table.insert(skip, other)
			end
			local shots = SHOTS[row.id] or ARCHER
			local volley = self.fighter.attack ~= nil
				and self.fighter.attack.id == shots.volley
				and shots.volley ~= shots.shot
			local rowId = if volley then shots.volleyMissile else shots.missile
			local dir = ProjectileService.aim(rowId, from, tRoot.Position)
			local n = if volley then Db.ai.bonewright_volley_arrows else 1
			for i = 1, n do
				local spread = (i - (n + 1) / 2) * math.rad(4)
				ProjectileService.fire(
					self,
					rowId,
					from,
					CFrame.Angles(0, spread, 0):VectorToWorldSpace(dir),
					self.weaponDamage,
					skip
				)
			end
			Noise.emit(root.Position, Db.ai.swing_noise_m, model)
		end
	elseif kind == "lampwraith" then
		-- chilling touch: a landed blow slows the target briefly
		c.onHit = function(_self, target, result)
			if result == "hit" and target.player then
				target.model:SetAttribute("ChillUntil", os.clock() + Db.ai.lampwraith_slow_s)
				target.model:SetAttribute("ChillPct", Db.ai.lampwraith_slow_pct)
			end
		end
	end
	if row.id == "en_stone_golem" then
		c.takenFrom = function(_self, from)
			local look = root.CFrame.LookVector
			return Creature.stoneMult(
				Db.ai,
				{ x = look.X, y = 0, z = look.Z },
				toMetres(root.Position),
				toMetres(from)
			)
		end
	elseif row.id == "en_geode" then
		-- the burst throws shards all round instead of striking
		c.onActive = function(self, _now)
			if not (self.fighter.attack and self.fighter.attack.id == "geode_burst") then
				return
			end
			local skip: { Instance } = {}
			for other in monsters do
				table.insert(skip, other)
			end
			for i = 1, Db.ai.geode_shards do
				local a = i / Db.ai.geode_shards * 2 * math.pi
				local dir = Vector3.new(math.cos(a), 0.05, math.sin(a))
				ProjectileService.fire(
					self,
					"crystal_shard",
					root.Position + dir,
					dir,
					self.weaponDamage,
					skip
				)
			end
		end
	end
	if row.id == "en_vampire" or row.id == "en_countess" then
		c.onHit = function(self: Combatants.Combatant, _target, result)
			if result == "hit" and not self.fighter.dead then
				self.fighter.health =
					math.min(self.fighter.maxHealth, self.fighter.health + self.weaponDamage * DRAIN)
			end
		end
	end
	local function call(enemyId: string, spot: Vector3, made: (Model) -> ())
		local mine = built[layer]
		task.defer(function() -- not while the monsters are being gone through
			if mine == built[layer] then
				made(spawnOne(Db.enemies[enemyId], spot, roomCentre, roomHalf, layer, false, true).model)
			end
		end)
	end
	local brain: any = if kind == "boss"
		then BossService.add(
			model,
			row,
			layer,
			roomCentre or at,
			roomHalf or Vector3.new(30, 0, 30),
			seed,
			call
		)
		elseif kind == "still" then {}
		elseif kind == "lampwraith" then Lampwraith.new(toMetres(at), seed)
		elseif kind == "bonewright" then Bonewright.new(toMetres(at), seed, row)
		elseif kind == "creature" then Creature.new(HABIT[row.id] or "plain", toMetres(at), seed, second)
		else Hollowed.new(toMetres(at), seed)
	m = {
		model = model,
		row = row,
		kind = kind,
		brain = brain,
		combatant = c,
		lastAttack = 0,
		restUntil = nil :: number?,
		taunt = nil :: { by: Model, until_: number }?,
		aimAt = nil :: Model?,
		home = at,
		roomCentre = roomCentre,
		roomHalf = roomHalf,
		chargeTo = nil :: Vector3?,
		thoughtAt = time(),
		layer = layer,
		order = seed,
		prey = nil :: Model?,
		preyD = 0,
		slumber = Slumber.new(),
	}
	monsters[model] = m
	model.Destroying:Connect(function()
		monsters[model] = nil
	end)
	Combatants.add(c)
	return c
end

-- One monster that isn't part of a pack, with its feet at `at` and facing the way that does (ChestService: a mimic).
-- Its floor must be awake.
function MonsterService.place(enemyId: string, at: CFrame, layer: number): Combatants.Combatant
	local c = spawnOne(Db.enemies[enemyId], at.Position, nil, nil, layer)
	local hum = c.model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart
	c.model:PivotTo(at + Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0))
	return c
end

-- A floor's monsters appear when its first visitor does; until then their spawn points wait here.
local awake: { [number]: boolean } = {}
local asleep: { Instance } = {}

local function addSpawn(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local layer = (inst:GetAttribute("Layer") :: number?) or 1
	if not awake[layer] then
		table.insert(asleep, inst)
		return
	end
	local row = Db.enemies[(inst:GetAttribute("Enemy") :: string?) or "en_hollowed"]
	if not row then
		return
	end
	for i = 1, (inst:GetAttribute("Count") :: number?) or 3 do
		local offset = Vector3.new(math.cos(i * 2.1) * 4, 0, math.sin(i * 2.1) * 4)
		spawnOne(
			row,
			inst.Position + offset,
			inst:GetAttribute("RoomCentre") :: Vector3?,
			inst:GetAttribute("RoomHalf") :: Vector3?,
			layer,
			i % 2 == 0
		)
	end
end

function MonsterService.wake(layer: number)
	if awake[layer] then
		return
	end
	awake[layer] = true
	local here, elsewhere = {}, {}
	for _, inst in asleep do
		table.insert(
			if ((inst:GetAttribute("Layer") :: number?) or 1) == layer then here else elsewhere,
			inst
		)
	end
	asleep = elsewhere
	local mine = built[layer]
	task.spawn(function()
		for i, inst in here do
			if mine ~= built[layer] then
				return
			end
			addSpawn(inst)
			if i % 6 == 0 then
				task.wait() -- a whole floor in one frame would be felt
			end
		end
	end)
end

-- Before a dungeon is built anew: its monsters go, and its floors sleep again.
function MonsterService.reset(dungeon: Dungeons.Dungeon)
	for floor = dungeon.first_floor, dungeon.first_floor + dungeon.floors - 1 do
		built[floor] = (built[floor] or 0) + 1
		awake[floor] = nil
	end
	local waiting = asleep
	asleep = {}
	for _, inst in waiting do
		if not Dungeons.has(dungeon, (inst:GetAttribute("Layer") :: number?) or 1) then
			table.insert(asleep, inst)
		end
	end
	for model, m in table.clone(monsters) do
		if Dungeons.has(dungeon, m.layer) then
			monsters[model] = nil
			model:Destroy()
		end
	end
end

local ARMS_LENGTH = 5 -- studs at which even someone hidden is noticed

-- Living player characters and their servants (metres), for the brain's "sight_close" check.
local function nearbyPlayers(): { Hollowed.Target }
	local out = {}
	for _, c in Combatants.all() do
		if (c.player or c.master) and not c.fighter.dead then
			local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local look = root.CFrame.LookVector
				table.insert(out, {
					id = c.model,
					pos = toMetres(root.Position),
					facing = { x = look.X, y = 0, z = look.Z },
				})
			end
		end
	end
	return out
end

-- How bright a carried torch seems to a Lampwraith. Fixtures reach 3.25 (bloodfire wall light) and the torch's real
-- 1.4 lost to all of them, so it never came for the carrier while anything else in sight was lit.
local CARRIED_LIGHT_PULL = 4

-- Lit fixtures (Shared/Lights) a Lampwraith can sense: within its light range and not behind a wall.
local sightRay = RaycastParams.new()
sightRay.FilterType = Enum.RaycastFilterType.Exclude
local function litFixtures(from: Vector3, rangeStuds: number, exclude: { Instance }): { Lampwraith.Fixture }
	local out: { Lampwraith.Fixture } = {}
	for _, inst in CollectionService:GetTagged("Flicker") do
		if inst:IsA("Light") and inst.Name == "Light" and inst.Enabled then
			local p = inst.Parent
			if p and p:IsA("BasePart") then
				local d = (p.Position - from).Magnitude
				if d <= rangeStuds then
					local fixture = inst:FindFirstAncestorOfClass("Model")
					local filter = table.clone(exclude)
					if fixture then
						table.insert(filter, fixture)
					end
					sightRay.FilterDescendantsInstances = filter
					local hit = workspace:Raycast(from, p.Position - from, sightRay)
					table.insert(out, {
						id = inst,
						pos = toMetres(p.Position),
						brightness = inst.Brightness,
						visible = hit == nil,
					})
				end
			end
		end
	end
	return out
end

-- Put out a fixture. Players can light it again.
local function snuffFixture(light: Light)
	local fixture = light:FindFirstAncestorOfClass("Model")
	if fixture then
		LightService.set(fixture, false)
	end
end

local function turnTo(root: BasePart, target: Model)
	local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if tRoot then
		local flat = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
end

-- Think at a few Hz; movement and attacks then play out in the simulation step.
-- Walls between a monster and a point: solid world parts only (characters and arrows ignored).
local wallRay = RaycastParams.new()
wallRay.FilterType = Enum.RaycastFilterType.Exclude
wallRay.RespectCanCollide = true

local EYE = Vector3.new(0, 1.5, 0)
local function walled(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, wallRay) ~= nil
end

-- What this monster can hear: a noise through a wall carries only `wall_muffle` of its radius, so
-- monsters in the next room don't come running at every footstep.
local function heardBy(root: BasePart, noises: { any }): { any }
	local out = {}
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	for _, n in noises do
		local at = toStuds(n.pos) + Vector3.new(0, 1.5, 0)
		local d = (at - eye).Magnitude / S
		if d <= n.radius then
			if walled(eye, at) then
				local r = n.radius * Db.ai.wall_muffle
				if d <= r then
					table.insert(out, { pos = n.pos, radius = r, at = n.at, source = n.source })
				end
			else
				table.insert(out, n)
			end
		end
	end
	return out
end

-- Players this monster could notice up close: only those it can actually see. Smoke, a wall of fire and a hidden
-- Rogue fool it.
local function seenBy(root: BasePart, players: { Hollowed.Target }): { Hollowed.Target }
	local out = {}
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	for _, t in players do
		local tRoot = (t.id :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if not tRoot then
			continue
		end
		local d = (tRoot.Position - root.Position).Magnitude
		local c = Combatants.get(t.id :: Model)
		local hidden = d > ARMS_LENGTH and c ~= nil and c.caster ~= nil and Abilities.hidden(c.caster)
		local near = d <= Db.ai.sight_close_m * S + 2
		if
			not hidden
			and not (near and walled(eye, tRoot.Position))
			and not AbilityService.hides(eye, tRoot.Position)
		then
			table.insert(out, t)
		end
	end
	return out
end

-- Players who just came through the raid gate: monsters ignore them and their noise for a moment.
local function arriving(character: any): boolean
	if typeof(character) ~= "Instance" then
		return false
	end
	local at = (character :: Instance):GetAttribute("ArrivedAt") :: number?
	return at ~= nil and time() - at < Db.ai.arrival_grace_s
end

-- A Demon Brute's charge: it stands while it winds up, then runs in a straight line. A wall stuns it.
local function charge(m: Monster, root: BasePart, hum: Humanoid, now: number): boolean
	local to = m.chargeTo
	local f = m.combatant.fighter
	if not to then
		return false
	elseif f.phase == "windup" then
		hum:MoveTo(root.Position)
		return false
	elseif f.phase ~= "active" then
		m.chargeTo = nil
		return false
	end
	local way = Vector3.new(to.X - root.Position.X, 0, to.Z - root.Position.Z)
	if way.Magnitude > 1 and walled(root.Position, root.Position + way.Unit * 5) then
		m.chargeTo = nil
		Combat.stagger(f, Db.combat, Db.ai.demon_stun_s * 1000, now * 1000)
		Noise.emit(root.Position, Db.ai.hit_noise_m, m.model)
		hum:MoveTo(root.Position)
		return false
	end
	hum:MoveTo(to)
	return true
end

-- Whoever it was fighting is dead, a servant or a player: it turns on the next one it can see (Hollowed.lost). It
-- used to stand there for give_up_s, striking at the empty spot and deaf to everyone else.
local function moveOn(m: Monster, root: BasePart, players: { Hollowed.Target }, now: number)
	local brain = if m.kind == "creature" then m.brain.walker else m.brain
	if m.kind ~= "hollowed" and m.kind ~= "creature" and m.kind ~= "bonewright" then
		return -- the others choose anew at every thought
	elseif brain.target == nil or brain.state == "wander" or brain.state == "investigate" then
		return
	end
	local target = brain.target :: Model
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	local c = Combatants.get(target)
	if c and not c.fighter.dead then
		if brain.watching then
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not tRoot or walled(eye, tRoot.Position) then
				brain.watching = nil -- out of sight: it goes to where it last saw them, and listens
			end
		end
		return
	end
	local seen: { Hollowed.Target } = {}
	for _, t in players do
		if not walled(eye, toStuds(t.pos)) then
			table.insert(seen, t)
		end
	end
	local pos = toMetres(root.Position)
	if m.kind == "bonewright" then
		Bonewright.lost(brain, Db.ai, now, pos, seen)
	else
		Hollowed.lost(brain, Db.ai, now, pos, seen)
	end
end

-- The player a melee monster is chasing, if it is one: servants look after themselves.
local function preyOf(m: Monster, state: string): Model?
	if state ~= "chase" or (m.kind ~= "hollowed" and m.kind ~= "creature") then
		return nil -- shooters, ghosts and bosses keep their own time, and so does a goblin that runs or a gnoll that circles
	end
	local target = if m.kind == "creature" then m.brain.walker.target else m.brain.target
	local c = if target then Combatants.get(target :: Model) else nil
	return if c and c.player and not c.fighter.dead then c.model else nil
end

-- A pack takes turns at each player (Core/Pressure).
local function shareTurns()
	local list: { Pressure.One } = {}
	local rowOf: { [any]: Pressure.Row? } = {}
	for model, m in monsters do
		if m.prey and not m.combatant.resting and not m.combatant.fighter.dead then
			rowOf[model] = Db.pressure[m.layer]
			table.insert(list, {
				id = model,
				order = m.order,
				target = m.prey,
				d = m.preyD,
				elite = m.row.tier == "elite",
				busy = m.combatant.fighter.phase ~= "idle" and m.combatant.fighter.phase ~= "stagger",
			})
		end
	end
	Pressure.assign(turns, function(one)
		return rowOf[one.id]
	end, list)
end

-- A body nobody needs is anchored, and its Humanoid stops working things out: together they are nearly all it costs.
local function rest(m: Monster, root: BasePart, hum: Humanoid, now: number, senses: Slumber.Senses)
	local was = m.slumber.asleep
	local settled = math.abs(root.AssemblyLinearVelocity.Y) < 1
	local asleep = Slumber.step(m.slumber, Db.ai, now, senses, settled)
	if asleep == was then
		return
	end
	if asleep then
		hum:MoveTo(root.Position)
		hum.EvaluateStateMachine = false
		root.Anchored = true
	else
		root.Anchored = false
		hum.EvaluateStateMachine = true
		pcall(function()
			root:SetNetworkOwner(nil) -- being anchored made it forget
		end)
	end
end

function MonsterService.think(now: number)
	shareTurns()
	local allNoises = {}
	for _, n in Noise.recentMetres() do
		if not arriving(n.source) then
			table.insert(allNoises, n)
		end
	end
	local allPlayers = {}
	for _, t in nearbyPlayers() do
		if not arriving(t.id) then
			table.insert(allPlayers, t)
		end
	end
	local ignore: { Instance } = {}
	for _, c in Combatants.all() do
		table.insert(ignore, c.model)
	end
	local arrows = workspace:FindFirstChild("Projectiles")
	if arrows then
		table.insert(ignore, arrows)
	end
	wallRay.FilterDescendantsInstances = ignore
	local visited: { [number]: boolean } = {}
	for _, c in Combatants.all() do
		if c.player then
			visited[(c.player:GetAttribute("Floor") :: number?) or 1] = true
		end
	end
	-- floors are big: a monster far from every player rests, whatever it was doing
	local people: { Vector3 } = {}
	for _, t in nearbyPlayers() do
		table.insert(people, toStuds(t.pos))
	end
	local reach = Db.ai.rest_range_m * S
	-- how far off the nearest of them is (studs), and whether one near enough to matter has a clear line to it
	local seenReach = Db.ai.still_seen_m * S
	local function nearest(at: Vector3): number
		local best = math.huge
		for _, p in people do
			best = math.min(best, (p - at).Magnitude)
		end
		return best
	end
	local function inView(at: Vector3): boolean
		for _, p in people do
			if (p - at).Magnitude <= seenReach and not walled(p + EYE, at + EYE) then
				return true
			end
		end
		return false
	end
	for model, m in monsters do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = model:FindFirstChildOfClass("Humanoid")
		local off = if root and visited[m.layer] then nearest(root.Position) else math.huge
		local active = off < reach
		m.combatant.resting = not active
		if not active and root and hum and not m.combatant.fighter.dead then
			local calm = m.combatant.fighter.phase == "idle"
			rest(m, root, hum, now, { calm = calm, nearest = off / S, seen = false })
		end
		if active and root and hum and not m.combatant.fighter.dead then
			local pos = toMetres(root.Position)
			local noises = heardBy(root, allNoises)
			local players = seenBy(root, allPlayers)
			local sensed: { Hollowed.Target } = {} -- for what sees light through walls: all but the hidden
			for _, t in allPlayers do
				local c = Combatants.get(t.id :: Model)
				if not (c and c.caster and Abilities.hidden(c.caster)) then
					table.insert(sensed, t)
				end
			end
			local taunt = m.taunt
			local caller = taunt and Combatants.get(taunt.by)
			if taunt and now < taunt.until_ and caller and not caller.fighter.dead then
				local by = taunt.by
				-- it hears the taunter wherever they go, and nobody else
				local function only(list: { Hollowed.Target }): { Hollowed.Target }
					local out = {}
					for _, t in list do
						if t.id == by then
							table.insert(out, t)
						end
					end
					return out
				end
				players = only(players)
				sensed = only(sensed)
				local at = sensed[1]
				noises = {}
				if at then
					table.insert(noises, { pos = at.pos, radius = 60, at = now, source = by })
				end
			end
			moveOn(m, root, players, now)
			local intent: any
			local mult = DarknessService.monsterMult(root.Position)
			m.combatant.weaponDamage = m.row.damage * mult
			if m.kind == "boss" then
				intent = BossService.think(model, m.combatant, now, pos, sensed, mult)
			elseif m.kind == "still" then
				intent = { state = "still", stop = true }
			elseif m.kind == "lampwraith" then
				-- what it senses: lights players carry (behind walls or not) and lit fixtures
				local targets = {}
				for _, t in sensed do -- it senses carried light through walls
					local character = t.id :: Model
					local tRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local lit = character:GetAttribute("TorchLit") == true
					local visible = true
					if tRoot then
						sightRay.FilterDescendantsInstances = { model, character }
						visible = workspace:Raycast(root.Position, tRoot.Position - root.Position, sightRay)
							== nil
					end
					table.insert(targets, {
						id = character,
						pos = t.pos,
						light = if lit then CARRIED_LIGHT_PULL else nil,
						visible = visible,
					})
				end
				local fixtures = if now < (m.restUntil or 0)
					then {}
					else litFixtures(root.Position, Db.ai.lampwraith_light_range_m * S, { model })
				intent = Lampwraith.step(m.brain, Db.ai, now, pos, noises, targets, fixtures)
				local snuffed = intent.snuff
				if typeof(snuffed) == "Instance" then
					local inst = snuffed :: Instance
					if inst:IsA("Light") then
						snuffFixture(inst)
						m.restUntil = now + Db.ai.lampwraith_rest_s
					elseif inst:IsA("Model") then
						RaidPlayers.snuff(inst, Db.ai.lampwraith_relight_s)
					end
				end
			elseif m.kind == "bonewright" then
				-- it sees a player in line of sight who is close or carries a lit torch
				-- (arrows pass through other monsters, so those don't block its view either)
				local targets = {}
				local seeThrough: { Instance } = {}
				for other in monsters do
					table.insert(seeThrough, other)
				end
				for _, t in players do
					local character = t.id :: Model
					local tRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local visible = false
					if tRoot then
						local near = (tRoot.Position - root.Position).Magnitude
							<= Db.ai.bonewright_retreat_m * S
						if near or character:GetAttribute("TorchLit") == true then
							local filter = table.clone(seeThrough)
							table.insert(filter, character)
							sightRay.FilterDescendantsInstances = filter
							visible = workspace:Raycast(
								root.Position,
								tRoot.Position - root.Position,
								sightRay
							) == nil
						end
					end
					table.insert(targets, { id = character, pos = t.pos, visible = visible })
				end
				intent = Bonewright.step(m.brain, Db.ai, now, pos, noises, targets)
				if intent.rattle then
					-- the rattle calls Hollowed to the player it spotted, not to the archer
					local spotted = m.brain.goal
					Noise.emit(
						if spotted then toStuds(spotted) else root.Position,
						Db.ai.bonewright_rattle_m,
						model
					)
				end
			elseif m.kind == "creature" then
				local f = m.combatant.fighter
				intent = Creature.step(
					m.brain,
					Db.ai,
					now,
					pos,
					noises,
					players :: any,
					f.health / f.maxHealth,
					f.phase ~= "idle"
				)
				if intent.heal > 0 then
					f.health = math.min(f.maxHealth, f.health + intent.heal * (now - m.thoughtAt))
				end
			else
				intent = Hollowed.step(m.brain, Db.ai, now, pos, noises, players)
			end
			m.thoughtAt = now
			local calm = m.combatant.fighter.phase == "idle"
				and intent.attack == nil
				and (intent.state == "wander" or (intent.state == "asleep" and not intent.moveTo))
			local close = off / S <= Db.ai.still_near_m
			rest(m, root, hum, now, {
				calm = calm,
				nearest = off / S,
				seen = calm and not close and inView(root.Position),
			})
			if m.slumber.asleep then
				m.prey = nil
				continue
			end
			-- a blow of its own (a charge, a burst) waits for nobody
			local press = Db.pressure[m.layer]
			local special = intent.attackId ~= nil
			local prey = if press and not special then preyOf(m, intent.state) else nil
			local pRoot = prey and prey:FindFirstChild("HumanoidRootPart") :: BasePart?
			m.prey = if pRoot then prey else nil
			if prey and pRoot then
				local at = toMetres(pRoot.Position)
				m.preyD = Hollowed.dist(pos, at)
				if m.preyD <= Pressure.HOLD_M and not Pressure.may(turns, model, prey) then
					intent.attack = nil
					intent.moveTo = Pressure.hold(pos, at)
					intent.stop = intent.moveTo == nil
					if intent.stop and m.combatant.fighter.phase == "idle" then
						turnTo(root, prey) -- it waits, but it watches
					end
				end
			end
			local mf = m.combatant.fighter
			Tracks.step(model, root.Position, mf.health < mf.maxHealth * 0.4, false)
			-- idle wandering never leaves the room it spawned in (no drifting into entrance rooms)
			if intent.moveTo and intent.state == "wander" then
				local to = toStuds(intent.moveTo)
				local c, h = m.roomCentre, m.roomHalf
				if c and h then
					-- keep the spot inside its own room's walls
					local x = math.clamp(to.X, c.X - h.X, c.X + h.X)
					local z = math.clamp(to.Z, c.Z - h.Z, c.Z + h.Z)
					intent.moveTo = toMetres(Vector3.new(x, to.Y, z))
				else
					local up = Vector3.new(0, 2, 0)
					if walled(m.home + up, Vector3.new(to.X, m.home.Y, to.Z) + up) then
						intent.moveTo = nil
					end
				end
			end
			if intent.moveTo then
				local to = toStuds(intent.moveTo)
				hum:MoveTo(to)
			elseif intent.stop then
				hum:MoveTo(root.Position)
			end
			local f = m.combatant.fighter
			local charging = charge(m, root, hum, now)
			if m.aimAt and f.phase == "windup" and not intent.moveTo and not m.chargeTo then
				turnTo(root, m.aimAt) -- a standing archer keeps facing its target while it draws
			end
			hum.WalkSpeed = (m.row.move_speed / 100 * S)
				* (if intent.state == "wander" then 0.5 else 1)
				* Effects.modifiers(m.combatant.statuses or {}, now * 1000).speed
				* (if charging then Db.ai.demon_charge_speed else 1)
				* (if m.kind == "boss" then intent.speedMult or 1 else 1)
			local striking = f.phase == "windup" or f.phase == "active"
			if press and striking and not charging and (m.kind == "hollowed" or m.kind == "creature") then
				hum.WalkSpeed *= press.strike_speed
			end
			if f.phase == "stagger" then -- reeling or on the floor: it goes nowhere
				hum:MoveTo(root.Position)
				hum.WalkSpeed = 0
			end
			-- the archer's brain spaces its own shots
			local rested = m.kind == "bonewright"
				or (intent.attackId ~= nil and m.kind == "creature")
				or now - m.lastAttack >= m.row.attack_interval_s
			if
				intent.attack
				and f.phase == "idle"
				and rested
				and (not (press and prey) or Pressure.blow(turns, press, now, model, prey))
			then
				turnTo(root, intent.attack :: Model)
				local attackId = intent.attackId or ATTACK[m.row.id] or "hollowed_swipe"
				local shots = SHOTS[m.row.id]
				if shots then -- the archer's brain names its own two attacks
					attackId = if attackId == ARCHER.volley then shots.volley else shots.shot
				end
				m.combatant.ranged = m.kind == "bonewright" or attackId == "geode_burst"
				local slower = if press and m.kind ~= "boss" and not special then press.windup_mult else 1
				if Combatants.attackWith(m.combatant, attackId, "overhead", now * 1000, slower) then
					if m.kind ~= "boss" then
						m.combatant.reachStuds = REACH * (if press and prey then press.reach_mult else 1)
					end
					m.lastAttack = now
					m.aimAt = intent.attack :: Model
					m.chargeTo = if intent.chargeTo then toStuds(intent.chargeTo) else nil
				end
			end
		end
	end
end

-- War Cry and Standfast: the monster forgets its target and goes for the player who called, if it can see
-- them.
local function taunted(model: Model, by: Model, seconds: number)
	local m = monsters[model]
	local caller = Combatants.get(by)
	if m and caller and Combatants.clear(m.combatant, caller) then
		by:SetAttribute("ArrivedAt", nil) -- whoever calls them has given up the quiet moment after arriving
		m.taunt = { by = by, until_ = time() + seconds }
		if m.kind ~= "lampwraith" and m.brain.target ~= by then
			m.brain.state, m.brain.target = "wander", nil
		end
	end
end

function MonsterService.start()
	AbilityService.onTaunt = taunted
	for _, s in CollectionService:GetTagged("MonsterSpawn") do
		task.spawn(addSpawn, s)
	end
	CollectionService:GetInstanceAddedSignal("MonsterSpawn"):Connect(addSpawn)
end

return MonsterService
