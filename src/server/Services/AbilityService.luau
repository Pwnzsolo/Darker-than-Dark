--!strict
-- Class abilities in play (T-043). Core/Abilities decides what may be used and when; this carries out what
-- comes back in the world: dashes, blows, throws, missiles, taunts, help for allies, and what stays behind for a
-- while (what a blow does to a body is in Core/Impact, the shape of a place in Core/Zone). Presses arrive by
-- remote, wait here, and are handled inside the simulation step like the rest of the rules. Moving characters and
-- firing remotes happens after it (AbilityService.post).
--
-- Everything in effects.csv and talent_effects.csv is carried out here; talents that don't belong to one ability are
-- under "Talents".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Core.Abilities)
local Dodge = require(Shared.Core.Dodge)
local Effects = require(Shared.Core.Effects)
local Impact = require(Shared.Core.Impact)
local Profile = require(Shared.Core.Profile)
local Zone = require(Shared.Core.Zone)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local ProjectileService = require(script.Parent.ProjectileService)
local Tracks = require(script.Parent.Tracks)

local AbilityService = {}
local rules = Db.abilities
local S = Config.StudsPerMetre

local DASH_MS_PER_M = 56 -- how long a dash takes for every metre
local THROW_MS, THROW_MS_PER_M = 180, 35 -- how long a throw takes, plus this for every metre
local BOWL_REACH = 3.4 -- studs around a thrown body in which it knocks into others
local BOWL_SHOVE_M = 1
local DASH_REACH = 5 -- studs in front of the caster that a charge connects at
local PLACE_EVERY_MS = 200 -- how often smoke, fire, frost and traps look who is in them
local STOP_SHORT_M = 1.2 -- metres short of someone that a pull or a rush stops
local ENEMY_CONE = 0.94 -- the same for an enemy Chain Lightning strikes
local DECOY_EVERY_MS = 500 -- how often a decoy makes a noise
local LOW_HEALTH, LOW_REACH_M = 0.25, 5 -- when Last Stand and its kin go off, and how far they reach
local WALLS = { mag_flame_wall = true, cle_light_wall = true } -- places that are a wall, not a circle
local LINGER_S = 0.5 -- how long a place's slow or healing stays on someone who has left it
local TALL = 10 -- studs above the floor that such a place reaches
local SERVANT_FIRST = 2 -- studs from the crosshair at which a servant is burst although a body lies near
local ALLY_CONE = 0.75 -- how near the crosshair a teammate has to be to be picked (cosine)

-- Set by MonsterService: turn a monster on a player for some seconds. False if it can't see them.
AbilityService.onTaunt = nil :: ((Model, Model, number) -> ())?
-- Set by RaidPlayers: tell a player something.
AbilityService.notify = nil :: ((Player, string) -> ())?
-- Set by LightService: the nearest lit lamp within some studs that can be seen from here, and where its flame is.
AbilityService.lampNear = nil :: ((Vector3, number) -> (Model?, Vector3?))?
-- Set by LightService: put out one lamp, or every light within some studs for some seconds (not this character's).
AbilityService.snuffLamp = nil :: ((Model) -> ())?
AbilityService.snuffArea = nil :: ((Vector3, number, number, Model) -> ())?
-- Set by DoorService: bar the nearest door within some studs, for some seconds; without the seconds it only asks.
-- Returns why not.
AbilityService.barDoor = nil :: ((Vector3, number, number?) -> string?)?

-- Set by ServantService: the dead that fight for a Necromancer.
export type Body = { part: BasePart?, servant: Combatants.Combatant? } -- one lying there, or one of theirs still up
export type Servants = {
	-- `strength` is a share of a full servant; `what` tells the ones that count towards the limit from the rest
	raise: (Combatants.Combatant, Vector3, number, number, "raised" | "army" | "giant") -> (),
	of: (Combatants.Combatant) -> { Combatants.Combatant },
	bodies: () -> { BasePart }, -- where every body lies that hasn't been used
	use: (Body) -> (),
	worth: (Combatants.Combatant, number, number) -> boolean, -- would one of this strength, for so long, be a gain?
	fetch: (Combatants.Combatant) -> (), -- back to its master's side
}
AbilityService.servants = nil :: Servants?

local BAR_TRIES = 15 -- Bar the Door waits this many tenths of a second for the doorway to clear

type Unit = {
	c: Combatants.Combatant,
	caster: Abilities.Caster,
	slots: { [number]: string }, -- ability ids on Q E R Z X; a slot may be empty
	pressed: number?,
	ally: Combatants.Combatant?, -- the teammate the ability being cast is for
	burst: { at: Vector3, lamp: Model?, place: Place? }?, -- the light Kindle is about to burst
	body: Body?, -- the dead a Necromancer is about to raise or burst
	env: Abilities.Env,
	health: number, -- a step ago, for Last Stand
	lowAt: number, -- when that may happen again
	dodgedAt: number?,
	hunt: { until_: number, studs: number, moving: boolean, still: boolean }?, -- The Long Hunt
	shoved: { [Combatants.Combatant]: number }, -- Hold the Line: when each enemy was last thrown back
}

type Move = {
	c: Combatants.Combatant,
	dir: Vector3,
	speed: number, -- studs a second
	left: number, -- studs still to go
	by: Unit?, -- a dash: whose, and what happens to the first enemy it meets
	effects: { Abilities.Effect },
	-- a throw: who threw them, how far, when it began and how long it lasts (ms); it can end against a wall
	thrower: Unit?,
	total: number,
	startAt: number,
	ms: number,
	hard: boolean, -- a wall hurts, and others in the way are knocked aside
	pin: number?, -- seconds a wall at the end holds them for
	steady: boolean?, -- they were safe from being held when it began, so a wall can't hold them either
	pierce: boolean?, -- a dash that goes on through whoever it meets
	hop: number?, -- how high a leap goes, in studs
	land: { Abilities.Effect }?, -- what a dash does where it ends
	leave: { Abilities.Effect }?, -- and what it leaves there
	ability: string?,
	leaper: Unit?, -- a servant sent to leap: whose, for what happens where it lands
	bowled: { [Combatants.Combatant]: boolean }, -- already met
}

-- What an ability leaves behind for a while: smoke, a wall of fire, frost, holy ground, a floating flame.
type Place = {
	id: number,
	by: Unit,
	ability: string,
	at: Vector3, -- on the floor
	shape: Zone.Zone,
	until_: number,
	inside: { Abilities.Effect }, -- for whoever is in it
	smoke: boolean, -- nobody sees through it
	light: number, -- metres it lights up; 0 is dark
	reveals: boolean,
	shield: boolean, -- enemy missiles break on it
	follows: boolean, -- it goes where its caster goes, and ends with them
	burned: { [Combatants.Combatant]: number },
}
type Trap =
	{ id: number, by: Unit, trap: number, ability: string, at: Vector3, effects: { Abilities.Effect } }
-- A blow that was announced and lands a moment later (Judgement, and every "echo").
type Mark = {
	by: Unit,
	at: Vector3,
	due: number,
	reach: number,
	ability: string,
	effects: { Abilities.Effect },
	fx: string,
}
type Decoy = { by: Unit, at: Vector3, until_: number, next: number }

local units: { [Combatants.Combatant]: Unit } = {}
local moves: { Move } = {}
local places: { Place } = {}
local traps: { Trap } = {}
local marks: { Mark } = {}
local decoys: { Decoy } = {}
local later: { () -> () } = {} -- what may not happen inside the simulation step
local lastId = 0
local nextLook = 0
local fx: { { any } } = {}
local spotted: { { player: Player, models: { Model } } } = {}
local said: { { player: Player, text: string } } = {}

local WHY: { [string]: string } = {
	["not charged"] = "Your ultimate isn't charged yet.",
	["no stamina"] = "Not enough stamina.",
	["no focus"] = "Not enough Focus. Land some blows, or hide in the dark.",
	["no resonance"] = "Out of Resonance. Hits with your staff bring it back.",
	["no devotion"] = "Not enough Devotion. Land some blows.",
	["no essence"] = "Not enough Essence. Hits with your weapon bring it back.",
	["no conviction"] = "Not enough Conviction. Land blows, or block them.",
	["no malice"] = "Not enough Malice. Land some blows, or take them.",
	["no ammo"] = "You need a special arrow for that.",
	["in light"] = "Too bright to hide here.",
	rooted = "You are held fast.",
}

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

-- Let `ray` see only the world: no characters.
local function worldOnly()
	local bodies: { Instance } = {}
	for model in Combatants.all() do
		table.insert(bodies, model)
	end
	ray.FilterDescendantsInstances = bodies
end

local function newId(): number
	lastId += 1
	return lastId
end

local function rootOf(c: Combatants.Combatant): BasePart?
	return c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else nil
end

local function enemies(a: Combatants.Combatant, b: Combatants.Combatant): boolean
	return a ~= b
		and (a.fighter.team == nil or a.fighter.team ~= b.fighter.team)
		and not Combatants.truce(a, b)
end

-- Give a fresh combatant the abilities and talents of its loadout, checked by Core/HubModel.
function AbilityService.attach(c: Combatants.Combatant, classId: string, loadout: Profile.Loadout)
	local caster, problem = Abilities.new(
		rules,
		Db.classes[classId],
		c.fighter,
		loadout.abilities,
		loadout.talents,
		loadout.ultimate
	)
	if not caster then
		warn("[Lewter] no abilities for", classId, problem)
		return
	end
	local slots: { [number]: string } = table.clone(loadout.abilities)
	slots[5] = loadout.ultimate :: any
	c.caster = caster
	c.statuses = caster.statuses
	units[c] = {
		c = c,
		caster = caster,
		slots = slots,
		pressed = nil,
		health = c.fighter.health,
		lowAt = 0,
		shoved = {},
		env = { dark = false, slow = false },
	}
	for i = 1, 5 do
		c.model:SetAttribute("Ability" .. i, slots[i])
	end
end

-- Whatever was moving them stops: the newest push wins.
local function halt(c: Combatants.Combatant)
	for i = #moves, 1, -1 do
		if moves[i].c == c then
			table.remove(moves, i)
		end
	end
end

local function dash(
	u: Unit,
	id: string,
	dir: Vector3,
	metres: number,
	now: number,
	how: {
		onHit: { Abilities.Effect },
		pierce: boolean,
		msPerM: number,
		hop: number,
		land: { Abilities.Effect },
		leave: { Abilities.Effect },
	}
)
	local studs, ms = metres * S, math.max(metres * how.msPerM, 1)
	halt(u.c)
	table.insert(moves, {
		c = u.c,
		dir = dir,
		speed = studs / (ms / 1000),
		left = studs,
		by = u,
		effects = how.onHit,
		thrower = nil,
		total = studs,
		startAt = now,
		ms = ms,
		hard = false,
		pierce = how.pierce,
		hop = if how.hop > 0 then how.hop * S else nil,
		land = how.land,
		leave = how.leave,
		ability = id,
		bowled = {},
	})
end

local function throw(
	from: Unit,
	c: Combatants.Combatant,
	dir: Vector3,
	metres: number,
	hard: boolean,
	now: number,
	pin: number?,
	steady: boolean?
)
	if metres <= 0 then
		return
	end
	halt(c)
	table.insert(moves, {
		c = c,
		dir = dir,
		speed = 0,
		left = metres * S,
		by = nil,
		effects = {},
		thrower = from,
		total = metres * S,
		startAt = now,
		ms = THROW_MS + THROW_MS_PER_M * metres,
		hard = hard,
		pin = pin,
		steady = steady,
		bowled = {},
	})
end

local function hold(
	target: Combatants.Combatant,
	what: "stagger" | "knockdown",
	seconds: number,
	now: number,
	same: boolean?
): string?
	return Impact.hold(
		target.fighter,
		rules.combat,
		rules.p,
		what,
		seconds,
		target.weight or 1,
		target.player ~= nil,
		now,
		same
	)
end

-- How far a character's root is above its feet.
local function standing(c: Combatants.Combatant, root: BasePart): number
	local hum = c.model:FindFirstChildOfClass("Humanoid")
	return (if hum then hum.HipHeight else 2) + root.Size.Y / 2
end

-- Hold them to the spot: frost, a trap, an arrow through the sleeve.
local function holdFast(
	by: Unit,
	target: Combatants.Combatant,
	e: string,
	seconds: number,
	now: number,
	same: boolean?
)
	local held =
		Impact.root(target.fighter, rules.p, seconds, target.weight or 1, target.player ~= nil, now, same)
	if held and target.statuses then
		Effects.give(target.statuses, e, "root", 1, held, now)
		Combatants.tell("rooted", target, by.c)
	end
end

local function hurtsOverTime(stat: string): boolean
	return stat == "burn_per_s" or stat == "poison_per_s" or stat == "bleed_per_s"
end

-- Life taken from someone, for whoever took it.
local function drain(u: Unit, target: Combatants.Combatant, amount: number, source: string)
	local f = u.c.fighter
	if amount > 0 and not f.dead then
		f.health = math.min(f.maxHealth, f.health + amount)
		table.insert(fx, { u.c.model, source, "drain", target.model, amount })
	end
end

-- Two characters change places, each with their feet on the floor.
local function trade(a: Combatants.Combatant, b: Combatants.Combatant)
	local ra, rb = rootOf(a), rootOf(b)
	if not (ra and rb) or a.fighter.dead or b.fighter.dead then
		return
	end
	halt(a)
	halt(b)
	local pa, pb = ra.Position, rb.Position
	local higher = standing(a, ra) - standing(b, rb)
	ra.CFrame = ra.CFrame.Rotation + pb + Vector3.new(0, higher, 0)
	rb.CFrame = rb.CFrame.Rotation + pa - Vector3.new(0, higher, 0)
	ra.AssemblyLinearVelocity, rb.AssemblyLinearVelocity = Vector3.zero, Vector3.zero
end

-- Everything one ability does to one enemy at once: the blow first, then the throw and the stagger, which a
-- guard mostly stops. They are thrown away from `centre`, or from the caster.
local function affect(
	from: Unit,
	target: Combatants.Combatant,
	list: { Abilities.Effect },
	now: number,
	centre: Vector3?
)
	local root, tRoot = rootOf(from.c), rootOf(target)
	if target.fighter.dead or not (root and tRoot) then
		return
	end
	local damage, mult, blow, breaks = 0, 1, false, false
	local pin: number? = nil
	local leech, source = 0, ""
	for _, e in list do
		if e.stat == "leech" then
			leech, source = leech + e.value, e.ability
		elseif e.stat == "weapon_pct" then
			damage += from.c.weaponDamage * e.value / 100
			blow = true
		elseif e.kind == "damage" then
			damage += e.value
		elseif e.stat == "damage_mult" and target.fighter.plate then
			mult = e.value
		elseif e.stat == "guard_break" then
			breaks = true
		elseif e.stat == "pin" then
			pin = e.duration
		end
	end
	local guarded = false
	if damage > 0 then
		-- a perfect block turns a weapon's blow, not a shaking floor
		local kind =
			Combatants.strike(from.c, target, damage * mult, { breaksGuard = breaks, parry = blow }, now)
		if kind == "hit" or kind == "killed" then
			drain(from, target, leech, source)
		end
		if kind == "dodged" or kind == "parried" or kind == "ignored" or kind == "killed" then
			return
		end
		guarded = kind == "blocked"
	elseif target.dodge and Dodge.invulnerable(target.dodge, rules.combat, now) then
		Combatants.tell("dodged", target, from.c)
		return
	elseif centre == nil and (target.fighter.blocking or target.fighter.braced) then
		guarded = Combatants.inFront(tRoot, root) -- a shove without a wound, like Shield Charge, meets a guard too
	end
	local weight = target.weight or 1
	local steady = target.player ~= nil and now < target.fighter.steadyUntil
	for _, e in list do
		if e.stat == "knockback" then
			local away = flat(tRoot.Position - (centre or root.Position))
				or flat(root.CFrame.LookVector)
				or Vector3.zAxis
			local metres = Impact.throw(e.value, weight, guarded, rules.p)
			throw(from, target, away, metres, not guarded, now, pin, steady)
		elseif e.stat == "pull" then
			local to = (centre or root.Position) - tRoot.Position
			local gap = Vector3.new(to.X, 0, to.Z).Magnitude / S - STOP_SHORT_M
			local way = flat(to)
			if way then
				throw(
					from,
					target,
					way,
					Impact.throw(math.min(e.value, gap), weight, guarded, rules.p),
					false,
					now
				)
			end
		elseif e.stat == "swap" and not guarded and weight > 0 then
			table.insert(later, function()
				trade(from.c, target)
			end)
		elseif (e.stat == "stagger" or e.stat == "knockdown") and not guarded then
			local happened = hold(target, e.stat :: any, e.duration, now)
			if happened then
				if target.dodge then
					Dodge.stop(target.dodge, now)
				end
				Combatants.tell(if happened == "knockdown" then "downed" else "staggered", target, from.c)
			end
		elseif e.stat == "root" and not guarded then
			holdFast(from, target, e.ability, e.duration, now)
		elseif e.kind == "debuff" and not guarded and target.statuses then
			Effects.give(target.statuses, e.ability, e.stat, e.value, e.duration, now)
			if hurtsOverTime(e.stat) then
				target.burnedBy = from.c
			end
		end
	end
end

local function inRange(from: Unit, metres: number): { Combatants.Combatant }
	local out = {}
	local root = rootOf(from.c)
	if root then
		for _, other in Combatants.all() do
			local oRoot = rootOf(other)
			if
				other ~= from.c
				and not other.fighter.dead
				and oRoot
				and (oRoot.Position - root.Position).Magnitude <= metres * S
			then
				table.insert(out, other)
			end
		end
	end
	return out
end

-- Is this enemy inside the ability's arc? Bodies are about a metre wide, so someone standing right against
-- the caster is always hit.
local function ahead(u: Unit, target: Combatants.Combatant, degrees: number): boolean
	local root, tRoot = rootOf(u.c), rootOf(target)
	if not (root and tRoot) then
		return false
	end
	local look, to = root.CFrame.LookVector, tRoot.Position - root.Position
	return Impact.inArc(look.X, look.Z, to.X, to.Z, degrees)
end

local function metresOf(v: Vector3): (number, number)
	return v.X / S, v.Z / S
end

-- Does smoke or a wall of fire stand between two points?
function AbilityService.hides(from: Vector3, to: Vector3): boolean
	for _, p in places do
		if p.smoke and math.abs(to.Y - p.at.Y) < TALL * 1.5 then
			local ax, az = metresOf(from)
			local bx, bz = metresOf(to)
			if Zone.hides(p.shape, ax, az, bx, bz) then
				return true
			end
		end
	end
	return false
end

-- Does an enemy's dome or wall of light stop what this character sends from one point to another?
local function shielded(by: Combatants.Combatant, from: Vector3, to: Vector3): boolean
	for _, p in places do
		if p.shield and enemies(p.by.c, by) and math.abs(to.Y - p.at.Y) < TALL then
			local ax, az = metresOf(from)
			local bx, bz = metresOf(to)
			if Zone.stops(p.shape, ax, az, bx, bz) then
				return true
			end
		end
	end
	return false
end

-- Aiming -------------------------------------------------------------------------------------------

local function eyeOf(root: BasePart): Vector3
	return root.Position + Vector3.new(0, 1.5, 0)
end

-- The point a player's crosshair is on, or straight ahead.
local function aimPoint(u: Unit, root: BasePart): Vector3
	local from, at = eyeOf(root), u.c.aim
	if at and (at - from):Dot(root.CFrame.LookVector) > 0 then
		return at
	end
	return from + root.CFrame.LookVector * 100
end

-- The floor under a point.
local function floorAt(at: Vector3): Vector3
	worldOnly()
	local hit = workspace:Raycast(at + Vector3.new(0, 0.5, 0), Vector3.new(0, -60, 0), ray)
	return if hit then hit.Position else at
end

-- The spot on the floor an ability is aimed at: no further than its range, and never through a wall.
local function spot(u: Unit, root: BasePart, metres: number): Vector3
	worldOnly()
	local from = eyeOf(root)
	local way = aimPoint(u, root) - from
	if way.Magnitude > metres * S then
		way = way.Unit * metres * S
	end
	local hit = workspace:Raycast(from, way, ray)
	return floorAt(if hit then hit.Position + hit.Normal else from + way)
end

-- The teammate nearest the crosshair, in range and in view.
local function allyInSight(u: Unit, metres: number): Combatants.Combatant?
	local root = rootOf(u.c)
	if not root then
		return nil
	end
	local way = (aimPoint(u, root) - eyeOf(root)).Unit
	local best: Combatants.Combatant?, bestDot = nil, ALLY_CONE
	for _, other in inRange(u, metres) do
		local to = (rootOf(other) :: BasePart).Position - eyeOf(root)
		local dot = if to.Magnitude > 1e-3 then to.Unit:Dot(way) else 1
		if other.caster and not enemies(u.c, other) and dot > bestDot and Combatants.clear(u.c, other) then
			best, bestDot = other, dot
		end
	end
	return best
end

-- May lightning jump from a point to this enemy? Not to someone hidden, behind a wall or behind a wall of light.
local function reachable(u: Unit, from: Vector3, other: Combatants.Combatant): boolean
	local oRoot = rootOf(other)
	if not oRoot or other.fighter.dead or not enemies(u.c, other) then
		return false
	elseif other.caster and Abilities.hidden(other.caster) or AbilityService.hides(from, oRoot.Position) then
		return false
	end
	worldOnly()
	return not shielded(u.c, from, oRoot.Position)
		and workspace:Raycast(from, oRoot.Position - from, ray) == nil
end

-- The enemy nearest the crosshair, in range and in view.
local function enemyInSight(u: Unit, metres: number): Combatants.Combatant?
	local root = rootOf(u.c)
	if not root then
		return nil
	end
	local eye = eyeOf(root)
	local way = (aimPoint(u, root) - eye).Unit
	local best: Combatants.Combatant?, bestDot = nil, ENEMY_CONE
	for _, other in inRange(u, metres) do
		local to = (rootOf(other) :: BasePart).Position - eye
		local dot = if to.Magnitude > 1e-3 then to.Unit:Dot(way) else 1
		if dot > bestDot and reachable(u, eye, other) then
			best, bestDot = other, dot
		end
	end
	return best
end

-- The nearest enemy ahead, to vault over.
local function enemyAhead(u: Unit, metres: number): Vector3?
	local root = rootOf(u.c)
	local best: Vector3?, bestD = nil, math.huge
	if root then
		for _, other in inRange(u, metres) do
			local to = (rootOf(other) :: BasePart).Position - root.Position
			if
				enemies(u.c, other)
				and ahead(u, other, 90)
				and to.Magnitude < bestD
				and Combatants.clear(u.c, other)
			then
				best, bestD = Vector3.new(to.X, 0, to.Z), to.Magnitude
			end
		end
	end
	return best
end

-- The body nearest the aim, for a Necromancer to raise or burst. One of their servants will do as well for `burst`,
-- but a body goes first unless they aim right at the servant.
local function bodyAimedAt(u: Unit, metres: number, burst: boolean): Body?
	local root, servants = rootOf(u.c), AbilityService.servants
	if not (root and servants) then
		return nil
	end
	local at = spot(u, root, metres) + Vector3.new(0, 1.5, 0)
	local reach = rules.p.body_reach_m * S
	local best: Body?, bestD = nil, reach
	worldOnly()
	for _, part in servants.bodies() do
		local where = part.Position + Vector3.new(0, 1.2, 0)
		local d = (where - at).Magnitude
		if d <= bestD and workspace:Raycast(at, where - at, ray) == nil then
			best, bestD = { part = part, servant = nil } :: Body, d
		end
	end
	if burst then
		-- the crosshair looks past a player's own servants (client/Aim), so what counts is how near the line they are
		local eye = eyeOf(root)
		local line = at - eye
		local way, far = line.Unit, line.Magnitude
		if best then
			bestD = math.min(bestD, SERVANT_FIRST)
		end
		for _, c in servants.of(u.c) do
			local sRoot = rootOf(c)
			if sRoot then
				local to = sRoot.Position - eye
				local d = (to - way * math.clamp(to:Dot(way), 0, far)).Magnitude
				if d <= bestD and to.Magnitude <= metres * S and workspace:Raycast(eye, to, ray) == nil then
					best, bestD = { part = nil, servant = c } :: Body, d
				end
			end
		end
	end
	return best
end

-- Where the chosen body is now: a servant may have walked on. Nil if someone else has used it.
local function whereIs(body: Body?): Vector3?
	if body and body.part and body.part.Parent then
		return floorAt(body.part.Position + Vector3.new(0, 1, 0))
	elseif body and body.servant and not body.servant.fighter.dead then
		local root = rootOf(body.servant)
		return root and floorAt(root.Position)
	end
	return nil
end

-- The servant nearest the crosshair, wherever it stands.
local function servantAimedAt(u: Unit, metres: number): Combatants.Combatant?
	local root, servants = rootOf(u.c), AbilityService.servants
	if not (root and servants) then
		return nil
	end
	local way = (aimPoint(u, root) - eyeOf(root)).Unit
	local best: Combatants.Combatant?, bestDot = nil, -math.huge
	for _, c in servants.of(u.c) do
		local to = (rootOf(c) :: BasePart).Position - eyeOf(root)
		local dot = if to.Magnitude > 1e-3 then to.Unit:Dot(way) else 1
		if to.Magnitude <= metres * S and dot > bestDot then
			best, bestDot = c, dot
		end
	end
	return best
end

-- The lamp or flame Kindle is aimed at.
local function lightAimedAt(u: Unit, metres: number): { at: Vector3, lamp: Model?, place: Place? }?
	local root = rootOf(u.c)
	if not root then
		return nil
	end
	local reach = rules.p.kindle_burst_reach_m * S
	-- the crosshair rests on the lamp itself, or on the floor below a flame
	local from, aim = eyeOf(root), aimPoint(u, root)
	if (aim - from).Magnitude > metres * S then
		aim = from + (aim - from).Unit * metres * S
	end
	for _, p in places do
		if p.ability == "mag_kindle" and p.light > 0 and (p.at - floorAt(aim)).Magnitude <= reach then
			return { at = p.at, lamp = nil, place = p }
		end
	end
	if AbilityService.lampNear then
		-- from just this side of what they aim at, so the wall behind the lamp isn't in the way
		local lamp, flame = AbilityService.lampNear(aim - (aim - from).Unit, reach)
		if lamp and flame then
			return { at = floorAt(flame), lamp = lamp, place = nil }
		end
	end
	return nil
end

-- What stays behind --------------------------------------------------------------------------------

local function within(p: Place, at: Vector3): boolean
	local x, z = metresOf(at)
	return math.abs(at.Y - p.at.Y - 3) < TALL and Zone.contains(p.shape, x, z)
end

-- An effect may reach less far than its place: a flare lights a hall but only burns those close to it.
local function covers(p: Place, e: Abilities.Effect, at: Vector3): boolean
	local x, z = metresOf(at)
	local dx, dz = x - p.shape.x, z - p.shape.z
	return p.shape.wall ~= nil or dx * dx + dz * dz <= e.radius * e.radius
end

local function dropPlace(p: Place)
	local i = table.find(places, p)
	if i then
		table.remove(places, i)
		table.insert(fx, { p.by.c.model, p.ability, "zone_end", p.id })
	end
end

local function stepPlaces(now: number)
	for _, p in table.clone(places) do
		local own = if p.follows then rootOf(p.by.c) else nil
		if now >= p.until_ or (p.follows and (own == nil or p.by.c.fighter.dead)) then
			dropPlace(p)
			continue
		elseif own then
			p.at = floorAt(own.Position)
			p.shape.x, p.shape.z = metresOf(p.at)
		end
		for _, other in Combatants.all() do
			local root, list = rootOf(other), other.statuses
			if not root or not list or other.fighter.dead then
				continue
			end
			local hostile = enemies(p.by.c, other)
			if hostile and p.reveals and (root.Position - p.at).Magnitude <= p.light * S then
				Effects.give(list, p.ability, "revealed", 1, LINGER_S, now)
			end
			if #p.inside == 0 or not within(p, root.Position) then
				continue
			end
			local safe = other.dodge ~= nil and Dodge.invulnerable(other.dodge, rules.combat, now)
			local last = p.burned[other]
			local burns = hostile
				and not safe
				and (last == nil or now - last >= rules.p.wall_burn_every_s * 1000)
			for _, e in p.inside do
				if hostile ~= (e.target == "enemies") or not covers(p, e, root.Position) then
					continue
				elseif e.stat == "noise" then
					if
						other.player
						and Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
							> 1
					then
						Noise.emit(root.Position, e.value, other.model)
					end
				elseif e.stat == "knockback" then
					if burns then
						p.burned[other] = now
						local x, z = Zone.outward(p.shape, metresOf(root.Position))
						local metres = Impact.throw(e.value, other.weight or 1, false, rules.p)
						local steady = other.player ~= nil and now < other.fighter.steadyUntil
						throw(p.by, other, Vector3.new(x, 0, z), metres, true, now, nil, steady)
					end
				elseif e.stat == "physical_per_s" then
					Effects.give(list, e.ability, "bleed_per_s", e.value, LINGER_S, now)
					other.burnedBy = p.by.c
				elseif e.kind == "damage" then
					if burns then
						p.burned[other] = now
						Combatants.scorch(other, p.by.c, e.value, now)
					end
				elseif e.stat == "burn_per_s" then
					if burns then
						Effects.give(list, e.ability, e.stat, e.value, e.duration, now)
						other.burnedBy = p.by.c
					end
				else
					Effects.give(list, e.ability, e.stat, e.value, LINGER_S, now)
					if hurtsOverTime(e.stat) then
						other.burnedBy = p.by.c
					end
				end
			end
		end
	end
end

local function dropTrap(u: Unit, trap: number, how: string)
	for i, t in traps do
		if t.by == u and t.trap == trap then
			table.remove(traps, i)
			table.insert(fx, { u.c.model, t.ability, how, t.id })
			return
		end
	end
end

local function stepTraps(now: number)
	for _, t in table.clone(traps) do
		if units[t.by.c] ~= t.by then
			dropTrap(t.by, t.trap, "trap_end") -- its Ranger has left
			continue
		end
		local reach = 0
		for _, e in t.effects do
			reach = math.max(reach, e.radius)
		end
		for _, other in Combatants.all() do
			local root = rootOf(other)
			if root and not other.fighter.dead and enemies(t.by.c, other) then
				local to = root.Position - t.at
				local near = math.abs(to.Y - 3) < 4 and Vector3.new(to.X, 0, to.Z).Magnitude <= reach * S
				if near and Abilities.trapSprung(t.by.caster, t.trap) then
					dropTrap(t.by, t.trap, "sprung")
					affect(t.by, other, t.effects, now, t.at)
					Noise.emit(t.at, Db.ai.hit_noise_m, t.by.c.model)
					for _, mate in Combatants.all() do
						if mate.player and not enemies(t.by.c, mate) then
							table.insert(
								said,
								{ player = mate.player, text = "A snare has caught something." }
							)
						end
					end
					break
				end
			end
		end
	end
end

-- How dark it is where they stand and whether they keep still enough, for Unlit.
local function surroundings(u: Unit): Abilities.Env
	local root, model = rootOf(u.c), u.c.model
	if not root then
		return { dark = false, slow = false }
	end
	local v = root.AssemblyLinearVelocity
	local walk = (model:GetAttribute("BaseSpeed") :: number?) or 10
	local slow = Vector3.new(v.X, 0, v.Z).Magnitude <= walk * 1.3 -- anything but a sprint, also with Shadowstep
	local here = root.Position
	if model:GetAttribute("TorchLit") then
		return { dark = false, slow = slow }
	end
	local reach = rules.p.lamp_light_m * S
	for _, p in places do
		if p.smoke and p.shape.wall == nil and within(p, here) then
			return { dark = true, slow = slow }
		elseif
			(p.light > 0 and (p.at - here).Magnitude <= p.light * S)
			or p.ability == "mag_flame_wall" and (p.at - here).Magnitude <= reach
		then
			return { dark = false, slow = slow }
		end
	end
	for _, other in Combatants.all() do
		local oRoot = rootOf(other)
		if oRoot and other.model:GetAttribute("TorchLit") and (oRoot.Position - here).Magnitude <= reach then
			return { dark = false, slow = slow }
		end
	end
	local lit = AbilityService.lampNear ~= nil and AbilityService.lampNear(here, reach) ~= nil
	return { dark = not lit, slow = slow }
end

-- Going off ----------------------------------------------------------------------------------------

-- Hit every enemy around a spot on the floor that nothing solid shields from it.
local function strikeAround(
	u: Unit,
	at: Vector3,
	metres: number,
	list: { Abilities.Effect },
	now: number,
	except: Combatants.Combatant?
)
	worldOnly()
	local from = at + Vector3.new(0, 2, 0)
	for _, other in Combatants.all() do
		local oRoot = rootOf(other)
		if oRoot and other ~= except and not other.fighter.dead and enemies(u.c, other) then
			local to = oRoot.Position - from
			local near = math.abs(to.Y) < TALL and Vector3.new(to.X, 0, to.Z).Magnitude <= metres * S
			if near and workspace:Raycast(from, to, ray) == nil then
				affect(u, other, list, now, at)
			end
		end
	end
end

local function widest(list: { Abilities.Effect }): number
	local reach = 0
	for _, e in list do
		reach = math.max(reach, e.radius)
	end
	return reach
end

-- Leave a place behind for as long as these effects last: smoke, light, a dome, or whatever happens to those in it.
local function leavePlace(
	u: Unit,
	id: string,
	at: Vector3,
	look: Vector3,
	list: { Abilities.Effect },
	now: number,
	follows: boolean?
)
	local radius, light, smoke, reveals, shield = 0, 0, false, false, false
	-- a slow on the missile's target also has a time, so the row's own only counts for places that have nothing else
	local seconds, whole = 0, Abilities.field(u.caster, rules, id, "duration_s")
	local inside: { Abilities.Effect } = {}
	for _, e in list do
		radius = math.max(radius, e.radius)
		seconds = math.max(seconds, if e.stat == "burn_per_s" then 0 else e.duration)
		if e.when == "zone" then
			table.insert(inside, e)
		elseif e.stat == "light" then
			light = e.radius
		elseif e.stat == "reveal" then
			reveals = true
		elseif e.stat == "sight_block" then
			smoke = true
		else
			shield = true
		end
	end
	seconds = if seconds > 0 then seconds else whole
	if seconds <= 0 then
		return
	end
	local x, z = metresOf(at)
	local p: Place = {
		id = newId(),
		by = u,
		ability = id,
		at = at,
		shape = if WALLS[id] then Zone.across(x, z, look.X, look.Z, radius) else Zone.circle(x, z, radius),
		until_ = now + seconds * 1000,
		inside = inside,
		smoke = smoke,
		light = light,
		reveals = reveals,
		shield = shield,
		follows = follows == true,
		burned = {},
	}
	table.insert(places, p)
	table.insert(fx, { u.c.model, id, "zone", at, radius, seconds, p.id, look })
end

-- What an ability's missile does, by the moment it does it.
type Missile = {
	hit: { Abilities.Effect },
	splash: { Abilities.Effect }, -- to those near whoever it hits
	leave: { Abilities.Effect },
	range: number,
	count: number, -- several fly in a fan
}

-- An ability's missile, from the caster to what they aim at. Teammates don't stop it.
local function shoot(u: Unit, root: BasePart, id: string, m: Missile)
	local mates: { Instance } = {}
	for _, other in Combatants.all() do
		if other ~= u.c and not enemies(u.c, other) then
			table.insert(mates, other.model)
		end
	end
	local from = eyeOf(root) + root.CFrame.LookVector
	local dir = ProjectileService.aim(id, from, aimPoint(u, root))
	local look = flat(dir) or Vector3.zAxis
	local struck: { [Combatants.Combatant]: boolean } = {} -- each enemy once, however many arrows reach them
	local function lands(at: Vector3, now: number, target: Combatants.Combatant?)
		if #m.splash > 0 then
			table.insert(fx, { u.c.model, id, "pulse", floorAt(at), widest(m.splash) })
			strikeAround(u, floorAt(at), widest(m.splash), m.splash, now, target)
		end
		if #m.leave > 0 then
			leavePlace(u, id, floorAt(at), look, m.leave, now)
		end
	end
	for i = 1, m.count do
		local turn = math.rad((i - (m.count + 1) / 2) * rules.p.fan_deg)
		local way = CFrame.Angles(0, turn, 0) * dir
		ProjectileService.fire(u.c, id, from, way, 0, mates, nil, function(target, now)
			local tRoot = rootOf(target)
			if not tRoot or struck[target] then
				return
			end
			struck[target] = true
			local at = tRoot.Position
			table.insert(fx, { u.c.model, id, "burst", at })
			affect(u, target, m.hit, now)
			lands(at, now, target)
		end, function(at, now)
			lands(at, now)
		end, m.range)
	end
end

-- Lightning strikes the enemy in the crosshair and jumps on to others.
local function chain(
	u: Unit,
	root: BasePart,
	id: string,
	metres: number,
	list: { Abilities.Effect },
	now: number
)
	local target = enemyInSight(u, metres)
	local from = eyeOf(root)
	if not target then
		table.insert(fx, { u.c.model, id, "arc", from, spot(u, root, metres) })
		return
	end
	local jumps, reach = 0, 0
	for _, e in list do
		if e.stat == "chain_targets" then
			jumps, reach = e.value, e.radius
		end
	end
	local struck: { [Combatants.Combatant]: boolean } = {}
	while target do
		local at = (rootOf(target) :: BasePart).Position
		struck[target] = true
		table.insert(fx, { u.c.model, id, "arc", from, at })
		affect(u, target, list, now)
		target, from = nil, at
		if jumps < 1 then
			break
		end
		jumps -= 1
		local best = reach * S
		for _, other in Combatants.all() do
			local oRoot = rootOf(other)
			local d = if oRoot then (oRoot.Position - at).Magnitude else math.huge
			if d <= best and not struck[other] and reachable(u, at, other) then
				target, best = other, d
			end
		end
	end
end

-- Strike a spot a moment from now. Everyone sees where.
local function mark(
	u: Unit,
	id: string,
	at: Vector3,
	list: { Abilities.Effect },
	wait: number,
	kind: string,
	now: number
)
	local reach = widest(list)
	table.insert(marks, {
		by = u,
		at = at,
		due = now + wait * 1000,
		reach = reach,
		ability = id,
		effects = list,
		fx = kind,
	})
	table.insert(fx, { u.c.model, id, "mark", at, reach, wait })
end

-- Help for the teammate it was cast on: a heal, a shield, or a pull to the caster's side.
local function help(u: Unit, root: BasePart, e: Abilities.Effect, now: number)
	local ally = u.ally
	local aRoot = ally and rootOf(ally)
	if not (ally and ally.caster and aRoot) or ally.fighter.dead then
		return
	end
	if e.stat == "pull" then
		local to = root.Position - aRoot.Position
		throw(u, ally, flat(to) or Vector3.zAxis, to.Magnitude / S - STOP_SHORT_M, false, now)
		table.insert(fx, { u.c.model, e.ability, "beam", ally.model })
		return
	end
	Abilities.receive(ally.caster, rules, e, now)
	if e.kind == "heal" then
		local f = u.c.fighter
		local echo = e.value * Abilities.talent(u.caster, "heal_echo_pct") / 100
		f.health = math.min(f.maxHealth, f.health + echo)
	end
end

-- The dead get up: one at a spot, or several round their Necromancer. Making them has to wait until the step is over.
local function raise(u: Unit, e: Abilities.Effect, at: Vector3, look: Vector3, body: Body?)
	local servants = AbilityService.servants
	if not servants then
		return
	end
	table.insert(later, function()
		local strength, seconds = e.value, e.duration
		if body and whereIs(body) then
			servants.use(body)
		elseif body then
			-- somebody else has used it meanwhile: bare bones come up instead
			for _, other in Abilities.effects(u.caster, rules, e.ability, "bones") do
				if other.stat == e.stat then
					strength, seconds = other.value, other.duration
				end
			end
		end
		if e.stat ~= "raise_all" then
			local what: "raised" | "giant" = if e.stat == "raise_giant" then "giant" else "raised"
			servants.raise(u.c, at, strength, seconds, what)
			table.insert(fx, { u.c.model, e.ability, "raised", at, what == "giant" })
			return
		end
		local count = math.floor(e.value + 0.5)
		for i = 1, count do
			local way = CFrame.Angles(0, (i - 0.5) / count * 2 * math.pi, 0) * look
			worldOnly()
			local from = at + Vector3.new(0, 2, 0)
			local hit = workspace:Raycast(from, way * e.radius * S, ray)
			local where = floorAt(if hit then hit.Position + hit.Normal * 2 else from + way * e.radius * S)
			servants.raise(u.c, where, 1, e.duration, "army")
			table.insert(fx, { u.c.model, e.ability, "raised", where, false })
		end
	end)
end

-- Every servant near enough leaps at the spot, each a little to one side of the last.
local function sendServants(
	u: Unit,
	id: string,
	at: Vector3,
	metres: number,
	hop: number,
	land: { Abilities.Effect },
	now: number
)
	local servants = AbilityService.servants
	for i, c in if servants then servants.of(u.c) else {} do
		local root = rootOf(c)
		local side = CFrame.Angles(0, i * 2.4, 0) * Vector3.new(0, 0, (i - 1) * 0.6 * S)
		local to = if root then at + side - root.Position else Vector3.zero
		local way = Vector3.new(to.X, 0, to.Z)
		if root and way.Magnitude <= metres * S and math.abs(to.Y) < TALL then
			local studs = math.max(way.Magnitude, 1)
			local ms = math.max(studs / S * DASH_MS_PER_M, 250)
			halt(c)
			table.insert(moves, {
				c = c,
				dir = flat(way) or Vector3.zAxis,
				speed = studs / (ms / 1000),
				left = studs,
				by = nil,
				effects = {},
				thrower = nil,
				total = studs,
				startAt = now,
				ms = ms,
				hard = false,
				hop = hop * S,
				land = land,
				ability = id,
				leaper = u,
				bowled = {},
			})
		end
	end
end

local PLACED =
	{ light = true, reveal = true, sight_block = true, projectile_dome = true, projectile_wall = true }

-- Returns the spot on the floor where it happened, if it was aimed at one.
local function release(u: Unit, ev: Abilities.Event, now: number): Vector3?
	local root = rootOf(u.c)
	if not root then
		return nil
	end
	local id = ev.ability
	local a = rules.abilities[id]
	local look = flat(root.CFrame.LookVector) or Vector3.zAxis
	local aimed = ev.range > 0 and (a.kind == "cast" or a.kind == "throw")
	-- cast on a teammate or oneself, or Ward's dome: it happens around the caster, not where they look
	local aroundSelf = ev.mode == "ally" or ev.mode == "self" or ev.mode == "dome"
	local at = if ev.mode == "burst" and u.burst
		then u.burst.at
		elseif ev.mode == "body" then whereIs(u.body) or spot(u, root, ev.range)
		elseif aimed and not aroundSelf then spot(u, root, ev.range)
		else floorAt(root.Position)
	-- sorted by when they happen
	local when: { [string]: { Abilities.Effect } } =
		{ hit = {}, trap = {}, backstab = {}, zone = {}, splash = {}, land = {}, echo = {} }
	local onEnemies: { Abilities.Effect } = {}
	local placed: { Abilities.Effect } = {}
	local self: { [string]: number } = {} -- how the caster moves: backward, pierce, to_aim, leap, blink, vault, rush, fan
	for _, e in ev.effects do
		if when[e.when] then
			table.insert(when[e.when], e)
		elseif PLACED[e.stat] then
			table.insert(placed, e)
		elseif e.stat == "tracks" then
			if u.c.player then
				Tracks.show(u.c.player, root.Position, e.radius * S, e.value, e.duration)
			end
		elseif e.stat == "snuff" then
			local burst, snuffLamp, snuffArea = u.burst, AbilityService.snuffLamp, AbilityService.snuffArea
			if ev.mode == "burst" and burst then
				if burst.place then
					dropPlace(burst.place)
				elseif burst.lamp and snuffLamp then
					snuffLamp(burst.lamp)
				end
			else
				for _, p in table.clone(places) do
					if p.ability == "mag_kindle" and (p.at - root.Position).Magnitude <= e.radius * S then
						dropPlace(p)
					end
				end
				if snuffArea then
					snuffArea(root.Position, e.radius * S, e.duration, u.c.model)
				end
			end
		elseif e.stat == "bar_door" then
			local bar, from, seconds = AbilityService.barDoor, root.Position, e.duration
			-- Someone may have stepped into the doorway during the cast: it falls shut as soon as they are out of it.
			local function try(tries: number)
				local why = bar and bar(from, ev.range * S, seconds)
				if why and tries > 1 then
					task.delay(0.1, try, tries - 1)
				elseif why and AbilityService.notify and u.c.player then
					AbilityService.notify(u.c.player, why)
				end
			end
			table.insert(later, function()
				try(BAR_TRIES)
			end)
		elseif e.stat == "decoy" then
			table.insert(decoys, { by = u, at = at, until_ = now + e.duration * 1000, next = now })
			table.insert(fx, { u.c.model, id, "decoy", at, e.duration, e.value })
		elseif e.stat == "reveal_moving" or e.stat == "reveal_still" then
			-- both parts of it last equally long
			local hunt = if u.hunt and u.hunt.until_ > now
				then u.hunt
				else {
					until_ = now + e.duration * 1000,
					studs = e.radius * S,
					moving = false,
					still = false,
				}
			hunt.moving = hunt.moving or e.stat == "reveal_moving"
			hunt.still = hunt.still or e.stat == "reveal_still"
			u.hunt = hunt
		elseif e.target == "monsters" and e.stat == "taunt" then
			local taunt = AbilityService.onTaunt
			for _, other in inRange(u, e.radius) do
				if other.player == nil and taunt then
					taunt(other.model, u.c.model, e.duration)
				end
			end
		elseif e.stat == "raise" or e.stat == "raise_all" or e.stat == "raise_giant" then
			raise(u, e, at, look, if ev.mode == "body" then u.body else nil)
		elseif e.stat == "use_body" then
			local body, servants = u.body, AbilityService.servants
			table.insert(fx, { u.c.model, id, "burst", at })
			table.insert(later, function()
				if body and servants then
					servants.use(body)
				end
			end)
		elseif e.stat == "servant_swap" then
			local servant = servantAimedAt(u, ev.range)
			if servant then
				table.insert(later, function()
					trade(u.c, servant)
				end)
			end
		elseif e.stat == "servant_leap" then
			self.servant_leap = e.value
		elseif e.stat == "blood_price" then
			u.health = u.c.fighter.health -- their own doing: nothing that answers to a blow
		elseif e.stat == "rush" then
			self.rush = e.value
		elseif e.target == "allies" then
			for _, other in inRange(u, e.radius) do
				if other.caster and not enemies(u.c, other) then
					Abilities.receive(other.caster, rules, e, now)
				end
			end
		elseif e.target == "ally" then
			help(u, root, e, now)
		elseif e.target == "enemies" then
			table.insert(onEnemies, e)
		elseif e.kind == "world" then
			self[e.stat] = e.value
		end
	end
	local reach = widest(onEnemies)
	local arc = Abilities.field(u.caster, rules, id, "arc_deg")
	local wait = 0
	local goal: Vector3? = nil -- where a dash is aimed
	if #onEnemies > 0 and arc >= 360 and rules.p[id .. "_arc_deg"] then
		table.insert(fx, { u.c.model, id, "pulse", at, reach }) -- a talent swings it all the way round
	end
	if #onEnemies > 0 and id == "cle_judgement" then
		wait = rules.p.judgement_delay_s
		mark(u, id, at, onEnemies, wait, "burst", now)
	elseif #onEnemies > 0 and aimed then
		if ev.mode == "burst" then
			table.insert(fx, { u.c.model, id, "burst", at })
		end
		strikeAround(u, at, reach, onEnemies, now)
	elseif #onEnemies > 0 then
		for _, other in inRange(u, reach) do
			if enemies(u.c, other) and ahead(u, other, arc) and Combatants.clear(u.c, other) then
				local list: { Abilities.Effect } = {}
				local away = ((rootOf(other) :: BasePart).Position - root.Position).Magnitude
				for _, e in onEnemies do
					if away <= e.radius * S then -- a talent's part may reach less far
						table.insert(list, e)
					end
				end
				if #when.backstab > 0 and (ev.hidden or Combatants.behind(root.Position, other)) then
					for _, e in when.backstab do
						table.insert(list, e)
					end
					Combatants.tell("backstab", other, u.c)
				end
				affect(u, other, list, now)
			end
		end
	end
	if #when.echo > 0 then
		-- a blow with an arc strikes the floor in front, not under the feet
		local where = if not aimed and arc < 360 then floorAt(root.Position + look * reach / 2 * S) else at
		mark(u, id, where, when.echo, wait + rules.p.echo_delay_s, "pulse", now)
	end
	local moving = a.kind == "dash" or a.kind == "projectile"
	if not moving then
		table.move(when.zone, 1, #when.zone, #placed + 1, placed)
	end
	if #placed > 0 then
		leavePlace(u, id, at, look, placed, now, self.follow ~= nil)
	end
	if self.servant_leap then
		sendServants(u, id, at, ev.range, self.servant_leap, when.land, now)
	end
	if ev.trap and #when.trap > 0 then
		local trapId = newId()
		table.insert(
			traps,
			{ id = trapId, by = u, trap = ev.trap, ability = id, at = at, effects = when.trap }
		)
		table.insert(fx, { u.c.model, id, "trap", at, trapId })
	end
	if a.kind == "dash" then
		local dir, metres: number = look, ev.range or 0
		local over: Vector3? = if self.vault then enemyAhead(u, ev.range) else nil
		if self.backward then
			dir = -look
		elseif self.to_aim then
			goal = spot(u, root, ev.range)
			local to = goal :: Vector3 - root.Position
			local way = Vector3.new(to.X, 0, to.Z)
			dir, metres = flat(way) or look, math.clamp(way.Magnitude / S, 1, ev.range)
		elseif over then
			dir, metres = flat(over) or look, over.Magnitude / S + (self.vault or 0)
		elseif self.rush then
			local most: number = self.rush or 0
			metres = most
			local aRoot = ev.mode == "ally" and u.ally and rootOf(u.ally)
			if aRoot then
				local way = (aRoot.Position - root.Position) * Vector3.new(1, 0, 1)
				dir, metres = flat(way) or look, math.clamp(way.Magnitude / S - STOP_SHORT_M, 0, most)
			end
		end
		dash(u, id, dir, metres :: number, now, {
			onHit = when.hit,
			pierce = self.pierce ~= nil,
			msPerM = if self.blink then rules.p.blink_ms_per_m else DASH_MS_PER_M,
			hop = self.leap or 0,
			land = when.land,
			leave = when.zone,
		})
	elseif a.kind == "projectile" then
		shoot(u, root, id, {
			hit = when.hit,
			splash = when.splash,
			leave = when.zone,
			range = ev.range,
			count = math.floor((self.fan or 1) + 0.5),
		})
	elseif #when.hit > 0 then
		chain(u, root, id, ev.range, when.hit, now)
	end
	return if aimed then at else goal
end

-- Carry out what Core/Abilities says happened to this combatant.
function AbilityService.handle(c: Combatants.Combatant, events: { Abilities.Event }, now: number)
	local u = units[c]
	if not u then
		return
	end
	for _, ev in events do
		local at: Vector3? = nil
		if ev.kind == "release" then
			at = release(u, ev, now)
		elseif ev.kind == "trap_removed" and ev.trap then
			dropTrap(u, ev.trap, "trap_end")
		end
		if ev.kind == "release" or ev.kind == "stance_start" then
			local root = rootOf(c)
			if root and ev.noise > 0 then
				Noise.emit(root.Position, ev.noise * Db.ai.swing_noise_m, c.model) -- 1 is as loud as a swing
			end
		end
		if ev.kind ~= "trap_removed" then
			table.insert(fx, { c.model, ev.ability, ev.kind, at } :: { any })
		end
	end
end

-- Which of its two uses an ability gets, from what the player aims at.
local function chooseMode(u: Unit, id: string): string?
	u.ally, u.burst, u.body = nil, nil, nil
	local modes: { [string]: boolean } = {}
	for _, e in rules.effects[id] do
		modes[e.mode] = true
	end
	local range = Abilities.field(u.caster, rules, id, "range_m")
	if modes.ally then
		u.ally = allyInSight(u, range)
		return if u.ally then "ally" elseif modes.self then "self" else "dome"
	elseif modes.burst then
		u.burst = lightAimedAt(u, range)
		return if u.burst then "burst" else "light"
	elseif modes.body then
		u.body = bodyAimedAt(u, range, not modes.bones)
		return if u.body then "body" elseif modes.bones then "bones" else nil
	end
	return nil
end

-- Why an ability would be wasted here, before it costs anything.
local function pointless(u: Unit, id: string): string?
	local root = rootOf(u.c)
	local range = Abilities.field(u.caster, rules, id, "range_m")
	if root and id == "war_brace" and AbilityService.barDoor then
		return AbilityService.barDoor(root.Position, range * S)
	end
	local servants = AbilityService.servants
	if servants and id == "nec_raise" and not bodyAimedAt(u, range, false) then
		for _, e in Abilities.effects(u.caster, rules, id, "bones") do
			if e.stat == "raise" and not servants.worth(u.c, e.value, e.duration) then
				return "No body there, and bare bones would only replace a better servant."
			end
		end
	end
	for _, e in rules.effects[id] do
		if e.stat == "chain_targets" and not enemyInSight(u, range) then
			return "Aim at an enemy you can see."
		elseif e.stat == "use_body" and not bodyAimedAt(u, range, true) then
			return "Aim at a body, or at one of your servants."
		elseif (e.stat == "servant_leap" or e.stat == "servant_swap") and not servantAimedAt(u, range) then
			return "You have no servants near enough."
		end
	end
	return nil
end

local function press(u: Unit, slot: number, now: number)
	local id = u.slots[slot]
	local cast = u.caster.cast
	if id == nil then
		return
	elseif cast then
		if cast.id == id then
			Abilities.cancel(u.caster) -- pressed again before it went off: it costs nothing
		end
		return
	elseif u.c.dodge and now < u.c.dodge.endsAt or AbilityService.dashing(u.c) then
		return
	end
	local waste = if Abilities.cooldownLeft(u.caster, id, now) <= 0 then pointless(u, id) else nil
	if waste then
		if u.c.player then
			table.insert(said, { player = u.c.player, text = waste })
		end
		return
	end
	local ok, why = Abilities.start(u.caster, rules, id, now, { mode = chooseMode(u, id) })
	if ok and not u.caster.stances[id] then
		u.c.attackHeldSince = nil -- a drawn bow is let down
		AbilityService.handle(u.c, Abilities.unbrace(u.caster, rules, now, "another ability"), now)
		local a = rules.abilities[id]
		if a.cast_ms > 0 and a.kind ~= "toggle" and a.kind ~= "stance" and a.kind ~= "dash" then
			table.insert(fx, { u.c.model, id, "cast" }) -- everyone sees and hears the wind-up
		end
	end
	local text = if ok then nil else WHY[why or ""]
	if text and u.c.player then
		table.insert(said, { player = u.c.player, text = text })
	end
end

-- Mid-charge: no attacking, blocking or rolling.
function AbilityService.dashing(c: Combatants.Combatant): boolean
	for _, m in moves do
		if m.c == c and m.by then
			return true
		end
	end
	return false
end

-- An effect that comes from a talent, not from an ability's row.
local function made(
	source: string,
	stat: string,
	value: number,
	seconds: number,
	radius: number?
): Abilities.Effect
	local kind = if stat == "knockback" or stat == "stagger" then "control" else "debuff"
	return {
		ability = source,
		when = "cast",
		target = "enemies",
		kind = kind,
		stat = stat,
		value = value,
		duration = seconds,
		radius = radius or 0,
	}
end

-- Is something else moving them right now: a throw, a leap?
function AbilityService.moving(c: Combatants.Combatant): boolean
	for _, m in moves do
		if m.c == c then
			return true
		end
	end
	return false
end

-- Throw back everyone around a spot that isn't on this player's side: a servant that bursts as it falls.
function AbilityService.blast(
	by: Combatants.Combatant,
	at: Vector3,
	metres: number,
	reach: number,
	now: number
)
	local u = units[by]
	if u then
		table.insert(fx, { by.model, "servant_burst", "pulse", at, reach })
		strikeAround(u, at, reach, { made("servant_burst", "knockback", metres, 0) }, now)
	end
end

-- Tell every client about something at a place, in this player's name.
function AbilityService.show(by: Combatants.Combatant, id: string, kind: string, at: Vector3)
	table.insert(fx, { by.model, id, kind, at })
end

-- What a stance does to whoever touches its front.
local function contact(u: Unit): { Abilities.Effect }
	local list: { Abilities.Effect } = {}
	for _, id in Abilities.activeStances(u.caster) do
		for _, e in Abilities.effects(u.caster, rules, id) do
			if e.when == "contact" then
				table.insert(list, e)
			end
		end
	end
	return list
end

-- Hold the Line: throw one enemy back from the front, unless that just happened.
local function shove(u: Unit, other: Combatants.Combatant, now: number)
	local last = u.shoved[other]
	if last and now - last < rules.p.contact_every_ms then
		return
	end
	local list = contact(u)
	if #list > 0 then
		u.shoved[other] = now
		Combatants.tell("shoved", other, u.c)
		affect(u, other, list, now)
	end
end

-- Whoever pushes against a planted Warrior's front is thrown back.
local function holdLine(u: Unit, now: number)
	local root = rootOf(u.c)
	if not u.c.fighter.braced then
		if next(u.shoved) then
			table.clear(u.shoved)
		end
		return
	end
	if u.c.dodge and Dodge.rolling(u.c.dodge, now) then
		AbilityService.handle(u.c, Abilities.unbrace(u.caster, rules, now, "rolled"), now)
		return
	end
	local reach = widest(contact(u))
	for _, other in inRange(u, reach) do
		local oRoot = rootOf(other)
		if root and oRoot and enemies(u.c, other) and Combatants.inFront(root, oRoot) then
			shove(u, other, now)
		end
	end
end

-- Talents ------------------------------------------------------------------------------------------

local function faster(u: Unit, pct: number, seconds: number, now: number)
	if pct > 0 then
		Effects.give(u.caster.statuses, "talent_haste", "move_speed_pct", pct, seconds, now)
	end
end

-- A blow has landed or been stopped: `weapon` is nil for an ability's.
local function onBlow(
	by: Combatants.Combatant,
	target: Combatants.Combatant,
	kind: string,
	weapon: Combatants.Weapon?,
	now: number
)
	local mine, theirs = units[by], units[target]
	if theirs and enemies(by, target) then
		local caster = theirs.caster
		if kind == "parried" then
			local metres = Abilities.talent(caster, "parry_shove")
			if metres > 0 then
				affect(theirs, by, { made("parry_shove", "knockback", metres, 0) }, now)
			end
		elseif kind == "dodged" and now >= (theirs.dodgedAt or 0) then
			theirs.dodgedAt = now + 500 -- once for each roll
			faster(theirs, Abilities.talent(caster, "dodge_haste"), rules.p.talent_haste_s, now)
			Abilities.gain(caster, Abilities.talent(caster, "dodge_resource"))
			local unseen = Abilities.talent(caster, "dodge_unseen")
			if unseen > 0 then
				Effects.give(caster.statuses, "dodge_unseen", "unseen", 1, unseen, now)
			end
		end
		if caster.resource == "conviction" and (kind == "blocked" or kind == "parried") then
			Abilities.gain(caster, rules.p.guard_resource + Abilities.talent(caster, "guard_resource"))
		end
	end
	if mine and weapon and (kind == "hit" or kind == "killed") and enemies(by, target) then
		drain(mine, target, Abilities.talent(mine.caster, "leech_on_hit"), "leech_on_hit")
		drain(mine, target, Abilities.stat(mine.caster, "blade_leech", now), "shk_blade")
	end
	if not mine or not weapon or kind ~= "hit" then
		return
	end
	local caster = mine.caster
	local list: { Abilities.Effect } = {}
	local function add(talent: string, when: boolean, stat: string, seconds: number)
		local value = Abilities.talent(caster, talent)
		if when and value > 0 then
			table.insert(list, made(talent, stat, value, seconds))
		end
	end
	add("heavy_shove", weapon.heavy, "knockback", 0)
	add("shot_shove", weapon.shot and weapon.power >= 1, "knockback", 0)
	add("poison_on_hit", true, "poison_per_s", 4)
	add("spark_slow", weapon.shot, "slow_pct", 1.5)
	local blade = Abilities.stat(caster, "blade_shove", now)
	if blade > 0 then
		table.insert(list, made("shk_blade", "knockback", blade, 0))
	end
	local reels = Abilities.talent(caster, "head_stagger")
	if weapon.shot and weapon.head and reels > 0 then
		table.insert(list, made("head_stagger", "stagger", 1, reels))
	end
	if #list > 0 then
		affect(mine, target, list, now)
	end
end

local function onKill(by: Combatants.Combatant, target: Combatants.Combatant, now: number)
	local u = units[by]
	if not u then
		return
	end
	local caster = u.caster
	faster(u, Abilities.talent(caster, "kill_haste"), rules.p.talent_haste_s + 1, now)
	Abilities.hurry(caster, Abilities.talent(caster, "kill_cooldown"))
	local heal = Abilities.talent(caster, "kill_heal")
	if heal > 0 then
		local e = made("kill_heal", "health", heal, 0)
		e.kind, e.target = "heal", "allies"
		Abilities.receive(caster, rules, e, now)
		for _, other in inRange(u, rules.p.mercy_radius_m) do
			if other.caster and not enemies(by, other) then
				Abilities.receive(other.caster, rules, e, now)
			end
		end
	end
	local spread, tRoot = Abilities.talent(caster, "fire_spread"), rootOf(target)
	if spread > 0 and tRoot and target.statuses and Effects.has(target.statuses, "burn_per_s", now) then
		local at = floorAt(tRoot.Position)
		table.insert(fx, { by.model, "fire_spread", "pulse", at, spread })
		strikeAround(u, at, spread, { made("fire_spread", "burn_per_s", 4, 4) }, now, target)
	end
end

-- Last Stand and its kin: the first blow that leaves them low throws back everyone near.
local function stepLow(u: Unit, now: number)
	local f, before = u.c.fighter, u.health
	u.health = f.health
	local low = f.maxHealth * LOW_HEALTH
	local metres = Abilities.talent(u.caster, "low_shove")
	local root = rootOf(u.c)
	if metres <= 0 or f.dead or not root or now < u.lowAt or f.health >= low or before < low then
		return
	end
	u.lowAt = now + rules.p.low_shove_every_s * 1000
	local at = floorAt(root.Position)
	table.insert(fx, { u.c.model, "low_shove", "pulse", at, LOW_REACH_M })
	strikeAround(u, at, LOW_REACH_M, { made("low_shove", "knockback", metres, 0) }, now)
end

-- The Long Hunt: tell the team, and only them, who is running nearby, or standing still.
local function stepHunt(u: Unit, now: number)
	local hunt, root = u.hunt, rootOf(u.c)
	if not hunt or now >= hunt.until_ or not root or u.c.fighter.dead then
		u.hunt = nil
		return
	end
	local models: { Model } = {}
	for _, other in inRange(u, hunt.studs / S) do
		local v = (rootOf(other) :: BasePart).AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local walk = (other.model:GetAttribute("BaseSpeed") :: number?) or 10
		if enemies(u.c, other) and (hunt.moving and speed > walk * 1.1 or hunt.still and speed < 1) then
			table.insert(models, other.model)
		end
	end
	if #models > 0 then
		for _, mate in Combatants.all() do
			if mate.player and not enemies(u.c, mate) then
				table.insert(spotted, { player = mate.player, models = models })
			end
		end
	end
end

local function stepDecoys(now: number)
	for i = #decoys, 1, -1 do
		local d = decoys[i]
		if now >= d.until_ then
			table.remove(decoys, i)
		elseif now >= d.next then
			d.next = now + DECOY_EVERY_MS
			Noise.emit(d.at, Db.ai.hit_noise_m, d.by.c.model)
		end
	end
end

-- Every simulation step, before Combatants.step. `now` in ms.
function AbilityService.step(now: number)
	for c, u in units do
		if not c.model.Parent then
			units[c] = nil
			continue
		end
		local slot = u.pressed
		u.pressed = nil
		if slot and not c.fighter.dead then
			press(u, slot, now)
		end
		AbilityService.handle(c, Abilities.update(u.caster, rules, now, u.env), now)
		holdLine(u, now)
		stepLow(u, now)
	end
	stepDecoys(now)
	for i = #marks, 1, -1 do
		local m = marks[i]
		if now >= m.due then
			table.remove(marks, i)
			table.insert(fx, { m.by.c.model, m.ability, m.fx, m.at, m.reach })
			strikeAround(m.by, m.at, m.reach, m.effects, now)
		end
	end
	if now >= nextLook then
		nextLook = now + PLACE_EVERY_MS
		stepPlaces(now)
		stepTraps(now)
		for _, u in units do
			if u.caster.equipped.rog_unlit then
				u.env = surroundings(u)
			end
			stepHunt(u, now)
		end
	end
end

-- Heights from the root to look for obstacles at: the chest, and just off the floor for chests and barrels.
local function rayHeights(c: Combatants.Combatant, root: BasePart): { number }
	return { 0, 0.4 - standing(c, root) }
end

-- The first enemy a charge runs into, or the next one on its way through.
local function met(u: Unit, dir: Vector3, past: { [Combatants.Combatant]: boolean }): Combatants.Combatant?
	local root = rootOf(u.c)
	local best, bestD = nil, math.huge
	if root then
		for _, other in inRange(u, (DASH_REACH + 1) / S) do
			local to = (rootOf(other) :: BasePart).Position - root.Position
			local d = to.Magnitude
			if not past[other] and enemies(u.c, other) and d < bestD and (flat(to) or dir):Dot(dir) > 0.5 then
				best, bestD = other, d
			end
		end
	end
	return best
end

-- The end of a throw against something solid.
local function slam(m: Move, now: number)
	local by = m.thrower
	if not by or not m.hard or m.left < 1 or (m.c.weight or 1) <= 0 then
		return -- it had almost stopped anyway
	end
	Combatants.tell("slammed", m.c, by.c)
	Combatants.hurt(by.c, m.c, rules.p.slam_damage, now)
	if m.steady then
		return -- it hurts, but nobody is held by one throw after another
	end
	local floor = Abilities.talent(by.caster, "slam_floor")
	if floor > 0 then
		hold(m.c, "knockdown", floor, now, true)
	else
		hold(m.c, "stagger", rules.p.slam_stagger_s, now, true)
	end
	if m.pin then
		holdFast(by, m.c, "pin", m.pin, now, true)
	end
end

-- A thrown body knocks others of its side out of the way.
local function bowl(m: Move, at: Vector3, now: number)
	local by = m.thrower
	if not by or not m.hard then
		return
	end
	for _, other in Combatants.all() do
		local oRoot = rootOf(other)
		if
			other ~= m.c
			and not m.bowled[other]
			and not other.fighter.dead
			and enemies(by.c, other)
			and oRoot
			and (oRoot.Position - at).Magnitude < BOWL_REACH
			and (oRoot.Position - at):Dot(m.dir) > 0
		then
			m.bowled[other] = true
			local moving = false
			for _, o in moves do
				moving = moving or o.c == other
			end
			if not moving and hold(other, "stagger", rules.p.bowl_stagger_s, now) then
				Combatants.tell("staggered", other, by.c)
				throw(
					by,
					other,
					m.dir,
					Impact.throw(BOWL_SHOVE_M, other.weight or 1, false, rules.p),
					false,
					now
				)
			end
		end
	end
end

-- A dash is over: what it does to those near, and what it leaves there.
local function landed(u: Unit, id: string, at: Vector3, m: Move, now: number)
	if m.land and #m.land > 0 then
		local reach = widest(m.land)
		table.insert(fx, { u.c.model, id, "pulse", at, reach })
		strikeAround(u, at, reach, m.land, now)
	end
	if m.leave and #m.leave > 0 then
		leavePlace(u, id, at, m.dir, m.leave, now)
	end
end

local function stepMoves(now: number, dt: number)
	worldOnly()
	for _, m in table.clone(moves) do
		if not table.find(moves, m) then
			continue -- a newer push took its place just now
		end
		local root = rootOf(m.c)
		local over = root == nil or not m.c.model.Parent or m.c.fighter.dead
		if root and not over then
			local target = if m.by then met(m.by, m.dir, m.bowled) else nil
			if m.by and target and #m.effects > 0 then
				m.bowled[target] = true
				affect(m.by, target, m.effects, now)
				over = not m.pierce
			end
			if not over then
				local studs = if m.thrower
					then m.total * Impact.slide((now - m.startAt) / m.ms) - (m.total - m.left)
					else m.speed * dt
				local step = m.dir * math.clamp(studs, 0, m.left)
				for i, y in rayHeights(m.c, root) do
					if m.hop and i > 1 then
						break -- a leap clears what lies on the floor
					elseif
						not over
						and workspace:Raycast(root.Position + Vector3.new(0, y, 0), step + m.dir * 1.5, ray)
					then
						over = true
					end
				end
				if over then
					slam(m, now)
				else
					local before = m.left / m.total
					m.left -= step.Magnitude
					local after = m.left / m.total
					local up = if m.hop then 4 * m.hop * (after * (1 - after) - before * (1 - before)) else 0
					root.CFrame += step + Vector3.new(0, up, 0)
					if m.hop then
						root.AssemblyLinearVelocity *= Vector3.new(1, 0, 1)
					end
					over = m.left <= 1e-3 or (m.thrower ~= nil and now - m.startAt >= m.ms)
					bowl(m, root.Position, now)
				end
			end
			if over then
				root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			end
		end
		local at = table.find(moves, m)
		if over and at then
			table.remove(moves, at)
			local whose = m.by or m.leaper
			if root and whose and m.ability and not m.c.fighter.dead then
				landed(whose, m.ability, floorAt(root.Position), m, now)
			end
		end
	end
end

-- What the owner's hotbar shows: when each ability is ready again, what is active, the ultimate's charge.
-- Times are on workspace:GetServerTimeNow(), which clients share.
local function mirror(u: Unit, now: number)
	local model, clock = u.c.model, workspace:GetServerTimeNow()
	local shield = if now < u.c.fighter.shieldUntil then math.ceil(u.c.fighter.shield) else 0
	model:SetAttribute("Shield", if shield > 0 then shield else nil)
	for i = 1, 5 do
		local id = u.slots[i]
		if id == nil then
			continue
		end
		local left = Abilities.cooldownLeft(u.caster, id, now)
		local name = "AbilityReady" .. i
		local shown = (model:GetAttribute(name) :: number?) or 0
		if left <= 0 then
			if shown ~= 0 then
				model:SetAttribute(name, 0)
			end
		elseif math.abs(shown - (clock + left / 1000)) > 0.1 then
			model:SetAttribute(name, clock + left / 1000)
		end
		local on = u.caster.stances[id] == true
		for _, s in u.caster.statuses do
			on = on or (s.ability == id and now < s.until_)
		end
		if id == "war_standfast" then
			on = shield > 0
		end
		for _, p in places do
			on = on or (p.follows and p.by == u and p.ability == id)
		end
		model:SetAttribute("AbilityOn" .. i, on)
	end
	model:SetAttribute("UltCharge", math.floor(Abilities.charge(u.caster) * 100))
	if u.caster.maxPower > 0 then
		model:SetAttribute("Power", math.floor(u.caster.power * 100) / 100)
		model:SetAttribute("MaxPower", u.caster.maxPower)
	end
	model:SetAttribute("Faded", if Abilities.hidden(u.caster) then true else nil)
	model:SetAttribute("Undying", if now < u.c.fighter.undyingUntil then true else nil)
	local cast = u.caster.cast
	model:SetAttribute("Casting", if cast then cast.id else nil)
	model:SetAttribute("Charging", if AbilityService.dashing(u.c) then true else nil)
end

-- After the simulation step.
function AbilityService.post(now: number, dt: number)
	for _, todo in later do
		todo()
	end
	table.clear(later)
	stepMoves(now, dt)
	for _, u in units do
		if u.c.model.Parent then
			mirror(u, now)
		end
	end
	local remote = Net.get("AbilityFx")
	for _, f in fx do
		remote:FireAllClients(table.unpack(f, 1, 8))
	end
	table.clear(fx)
	for _, x in spotted do
		remote:FireClient(x.player, nil, "rng_long_hunt", "spotted", x.models)
	end
	table.clear(spotted)
	for _, s in said do
		if AbilityService.notify then
			AbilityService.notify(s.player, s.text)
		end
	end
	table.clear(said)
end

function AbilityService.start()
	Combatants.onAbilityEvents = AbilityService.handle
	Combatants.onBlow = onBlow
	Combatants.onKill = onKill
	ProjectileService.blocked = shielded
	Combatants.onBraced = function(attacker, holder, now)
		local u = units[holder]
		if u and enemies(holder, attacker) then
			shove(u, attacker, now)
		end
	end
	Net.get("Aim").OnServerEvent:Connect(function(player, at)
		-- where they look is theirs to say; range and walls are checked when it is used
		if typeof(at) ~= "Vector3" or not (at.Magnitude < 1e5) then
			return
		end
		for c in units do
			if c.player == player then
				c.aim = at
			end
		end
	end)
	Net.get("AbilityUse").OnServerEvent:Connect(function(player, slot)
		if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > 5 then
			return
		end
		for c, u in units do
			if c.player == player and c.model.Parent then
				u.pressed = slot
			end
		end
	end)
end

return AbilityService
