--!strict
-- The dead that fight for a Necromancer. Core/Servant decides where each one goes and whom it strikes; this makes
-- them, moves them, and lets them fall apart when their time is up or their master is gone. Raising, bursting and
-- sending them comes from AbilityService.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Core.Abilities)
local Combat = require(Shared.Core.Combat)
local Dungeons = require(Shared.Core.Dungeons)
local Effects = require(Shared.Core.Effects)
local Servant = require(Shared.Core.Servant)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local AbilityService = require(script.Parent.AbilityService)
local Combatants = require(script.Parent.Combatants)
local LootService = require(script.Parent.LootService)
local MonsterModels = require(script.Parent.Parent.MonsterModels)

local ServantService = {}
local S = Config.StudsPerMetre
local p = Db.abilities.p
local BURST_REACH_M = 3 -- around one that falls, with Last Gasp
local GIANT = 1.6 -- how much taller a colossus is
local TAG = "Servant" -- clients look past their own (client/Aim, client/ServantUi)
local SOLID = { "Head", "UpperTorso", "LowerTorso", "HumanoidRootPart" } -- what a character bumps into

type One = {
	c: Combatants.Combatant,
	master: Combatants.Combatant,
	brain: Servant.Brain,
	what: "raised" | "army" | "giant",
	until_: number, -- seconds, on time()
	reach: number, -- metres
	strength: number, -- a share of a full servant
}
local servants: { [Model]: One } = {}
local raised = 0

local wallRay = RaycastParams.new()
wallRay.FilterType = Enum.RaycastFilterType.Exclude
wallRay.RespectCanCollide = true
local function worldOnly()
	local bodies: { Instance } = {}
	for model in Combatants.all() do
		table.insert(bodies, model)
	end
	wallRay.FilterDescendantsInstances = bodies
end

local function rootOf(c: Combatants.Combatant): BasePart?
	return c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function metres(v: Vector3): any
	return { x = v.X / S, y = v.Y / S, z = v.Z / S }
end

-- It falls apart. `loud`: it was struck down or burst, not simply gone.
local function crumble(one: One, loud: boolean)
	local model, root = one.c.model, rootOf(one.c)
	servants[model] = nil
	one.c.fighter.dead = true
	Combatants.remove(model)
	if root then
		local at = root.Position
		AbilityService.show(one.master, "nec_raise", "crumble", at)
		local caster = one.master.caster
		local metresBack = if caster and loud then Abilities.talent(caster, "servant_burst") else 0
		if metresBack > 0 and not one.master.fighter.dead then
			AbilityService.blast(
				one.master,
				at - Vector3.new(0, 2.5, 0),
				metresBack,
				BURST_REACH_M,
				time() * 1000
			)
		end
	end
	model:Destroy()
end

-- Nobody is stuck in a corridor behind their own side's dead.
local function passThrough(model: Model, master: Model)
	for _, a in SOLID do
		local mine = model:FindFirstChild(a)
		for _, b in SOLID do
			local theirs = master:FindFirstChild(b)
			if mine and theirs and mine:IsA("BasePart") and theirs:IsA("BasePart") then
				local n = Instance.new("NoCollisionConstraint")
				n.Part0, n.Part1 = mine, theirs
				n.Parent = mine
			end
		end
	end
end

local function build(giant: boolean): Model
	local id = if giant then "en_colossus" else "en_servant"
	local model = MonsterModels.get(id)
	if giant then
		model:ScaleTo(GIANT)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		model.PrimaryPart = root
	end
	model.Name = if giant then "Bone Colossus" else "Servant"
	model:SetAttribute("Monster", id) -- walks, strikes and sounds like one (client/Feel, WeaponVisuals)
	local hum = model:FindFirstChildOfClass("Humanoid") or Instance.new("Humanoid")
	hum.Parent = model
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = hum
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	return model
end

local function gone(master: Combatants.Combatant): boolean
	return master.fighter.dead or master.model.Parent == nil
end

-- Those from Raise Dead, which count towards the limit, and what each has left in it.
local function kept(master: Combatants.Combatant): ({ One }, { Servant.Kept })
	local mine: { One } = {}
	for _, one in servants do
		if one.master == master and one.what == "raised" then
			table.insert(mine, one)
		end
	end
	table.sort(mine, function(a: One, b: One): boolean
		return a.brain.place < b.brain.place
	end)
	local left: { Servant.Kept } = {}
	for _, one in mine do
		table.insert(left, { strength = one.strength, left = math.max(0, one.until_ - time()) })
	end
	return mine, left
end

local function most(master: Combatants.Combatant): number
	return p.max_servants + (if master.caster then Abilities.talent(master.caster, "max_servants") else 0)
end

-- Would one more of this kind be worth having, or only take the place of a better one?
local function worth(master: Combatants.Combatant, strength: number, seconds: number): boolean
	local mine, left = kept(master)
	local i = Servant.weakest(left)
	return #mine < most(master) or i == nil or left[i].strength * left[i].left < strength * seconds
end

-- `strength` 1 is a full servant; half of what is above or below that counts for its blows.
local function raise(
	master: Combatants.Combatant,
	at: Vector3,
	strength: number,
	seconds: number,
	what: "raised" | "army" | "giant"
)
	if gone(master) then
		return
	end
	if what == "raised" then
		local mine, left = kept(master)
		while #mine >= most(master) do
			local i = Servant.weakest(left) or 1
			crumble(mine[i], false) -- it makes room
			table.remove(mine, i)
			table.remove(left, i)
		end
	elseif what == "giant" then
		for _, one in table.clone(servants) do
			if one.master == master and one.what == "giant" then
				crumble(one, false)
			end
		end
	end
	local giant = what == "giant"
	local model = build(giant)
	model:PivotTo(CFrame.new(at + Vector3.new(0, if giant then 3 * GIANT else 3, 0)))
	if master.player then
		model:SetAttribute("MasterId", master.player.UserId)
	end
	model:SetAttribute("Until", workspace:GetServerTimeNow() + seconds)
	CollectionService:AddTag(model, TAG)
	model.Parent = workspace
	for _, other in Combatants.all() do
		if other.player and other.fighter.team == master.fighter.team then
			passThrough(model, other.model)
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	raised += 1
	local one: One
	local c: Combatants.Combatant = {
		model = model,
		fighter = Combat.newFighter(
			{ base_health = p.servant_health * strength, resource_max = 100, resource_regen = 25 },
			{ team = master.fighter.team, now = time() * 1000 }
		),
		weaponFamily = "servant",
		weaponDamage = p.servant_damage * (1 + (strength - 1) / 2),
		reachStuds = (Db.ai.lunge_range_m * S + 2) * (if giant then GIANT else 1),
		player = nil,
		master = master,
		attackHeldSince = nil,
		wantBlock = false,
		swingDir = "overhead",
		checkedWall = true,
		weight = if giant then p.weight_elite else 1,
		onDeath = function()
			if servants[model] then
				crumble(one, true)
			end
		end,
	}
	one = {
		c = c,
		master = master,
		brain = Servant.new(raised, time()),
		what = what,
		until_ = time() + seconds,
		reach = Db.ai.lunge_range_m * (if giant then GIANT else 1),
		strength = strength,
	}
	servants[model] = one
	Combatants.add(c)
end

local function of(master: Combatants.Combatant): { Combatants.Combatant }
	local out: { One } = {}
	for _, one in servants do
		if one.master == master and not one.c.fighter.dead and rootOf(one.c) then
			table.insert(out, one)
		end
	end
	table.sort(out, function(a: One, b: One): boolean
		return a.brain.place < b.brain.place
	end)
	local list: { Combatants.Combatant } = {}
	for _, one in out do
		table.insert(list, one.c)
	end
	return list
end

local function bodies(): { BasePart }
	local out: { BasePart } = {}
	for _, inst in CollectionService:GetTagged(LootService.BODY) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			table.insert(out, inst)
		end
	end
	return out
end

local function use(body: AbilityService.Body)
	if body.part then
		LootService.useBody(body.part)
	elseif body.servant then
		local one = servants[body.servant.model]
		if one then
			crumble(one, true)
		end
	end
end

local CLEAR = 3 -- studs between two servants that come up together
local LOW = 7 -- studs under its master's middle: a floor lower than this is a pit or a stairwell

-- Out of the floor beside its master: behind them if there is room, never in a wall, a pit or another servant.
local function recall(one: One, master: BasePart)
	local root = rootOf(one.c)
	if not root then
		return
	end
	worldOnly()
	local at: Vector3? = nil
	for i = 0, 6 do
		local side = (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * 0.75
		local out = master.CFrame.LookVector * Vector3.new(-1, 0, -1)
		local way = CFrame.Angles(0, side, 0)
			* (if out.Magnitude > 0.01 then out.Unit else Vector3.zAxis)
			* Servant.FOLLOW_M
			* S
		if workspace:Raycast(master.Position, way * 1.3, wallRay) == nil then
			local floor = workspace:Raycast(master.Position + way, Vector3.new(0, -LOW, 0), wallRay)
			local free = floor ~= nil
			for _, other in servants do
				local oRoot = other ~= one and rootOf(other.c)
				if floor and oRoot then
					local gap = (oRoot.Position - floor.Position) * Vector3.new(1, 0, 1)
					if gap.Magnitude < CLEAR and math.abs(oRoot.Position.Y - floor.Position.Y) < 8 then
						free = false
					end
				end
			end
			if floor and free then
				at = floor.Position
				break
			end
		end
	end
	if not at then
		local floor = workspace:Raycast(master.Position, Vector3.new(0, -30, 0), wallRay)
		at = if floor then floor.Position else master.Position - Vector3.new(0, 3, 0)
	end
	local spot = at :: Vector3
	one.c.model:PivotTo(
		root.CFrame.Rotation + spot + Vector3.new(0, if one.what == "giant" then 3 * GIANT else 3, 0)
	)
	root.AssemblyLinearVelocity = Vector3.zero
	AbilityService.show(one.master, "nec_raise", "crumble", spot)
end

-- From outside: a door has shut on it (DoorService).
local function fetch(c: Combatants.Combatant)
	local one = servants[c.model]
	local mRoot = one and rootOf(one.master)
	if one and mRoot and not c.fighter.dead and not gone(one.master) then
		one.brain = Servant.new(one.brain.place, time())
		recall(one, mRoot)
	end
end

-- The enemies this one can see: nobody hidden, and nobody behind a wall or smoke.
local function foesOf(one: One, root: BasePart): { Servant.Foe }
	local out: { Servant.Foe } = {}
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	for _, other in Combatants.all() do
		local oRoot = rootOf(other)
		if
			oRoot
			and not other.fighter.dead
			and other.fighter.team ~= one.master.fighter.team
			and not Combatants.truce(one.c, other)
			and (oRoot.Position - root.Position).Magnitude <= p.servant_sight_m * S * 1.5
			and not (other.caster and Abilities.hidden(other.caster))
			and not AbilityService.hides(eye, oRoot.Position)
			and workspace:Raycast(eye, oRoot.Position - eye, wallRay) == nil
		then
			table.insert(out, { id = other.model, pos = metres(oRoot.Position) })
		end
	end
	return out
end

-- A few times a second, like the monsters. `now` in seconds.
function ServantService.think(now: number)
	if next(servants) == nil then
		return
	end
	worldOnly()
	for model, one in table.clone(servants) do
		local c, master = one.c, one.master
		local root, mRoot = rootOf(c), rootOf(master)
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not model.Parent or not root or not hum then
			servants[model] = nil
			Combatants.remove(model)
			continue
		elseif not mRoot or not master.model.Parent or master.fighter.dead or now >= one.until_ then
			crumble(one, false)
			continue
		elseif c.fighter.dead or AbilityService.moving(c) then
			continue
		end
		local f = c.fighter
		local busy = f.phase ~= "idle"
		local after = one.brain.target and Combatants.get(one.brain.target)
		if after == nil or after.fighter.dead then
			one.brain.target, one.brain.foeAt = nil, nil -- beaten: no need to go and look
		end
		local intent = Servant.step(
			one.brain,
			p,
			now,
			metres(root.Position),
			metres(mRoot.Position),
			foesOf(one, root),
			one.reach,
			busy,
			workspace:Raycast(root.Position, mRoot.Position - root.Position, wallRay) == nil
		)
		if intent.recall then
			recall(one, mRoot)
			worldOnly()
		elseif intent.moveTo then
			local to = intent.moveTo
			hum:MoveTo(Vector3.new(to.x, to.y, to.z) * S)
		else
			hum:MoveTo(root.Position)
		end
		hum.WalkSpeed = p.servant_speed_m * S * Effects.modifiers(c.statuses or {}, now * 1000).speed
		if f.phase == "stagger" then
			hum:MoveTo(root.Position)
			hum.WalkSpeed = 0
		end
		local target = intent.attack and Combatants.get(intent.attack)
		local tRoot = target and rootOf(target)
		if tRoot then
			local flat = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
			if (flat - root.Position).Magnitude > 0.1 then
				root.CFrame = CFrame.lookAt(root.Position, flat)
			end
			Combatants.attackWith(
				c,
				if one.what == "giant" then "colossus_fists" else "servant_claw",
				"overhead",
				now * 1000
			)
		end
	end
end

-- Before a dungeon is built anew: the servants on its floors go.
function ServantService.reset(dungeon: Dungeons.Dungeon)
	for model in table.clone(servants) do
		if Dungeons.has(dungeon, Dungeons.floorAt(model:GetPivot().Position.X, Config.FloorApart)) then
			servants[model] = nil
			Combatants.remove(model)
			model:Destroy()
		end
	end
end

function ServantService.start()
	AbilityService.servants =
		{ raise = raise, of = of, bodies = bodies, use = use, worth = worth, fetch = fetch }
end

return ServantService
