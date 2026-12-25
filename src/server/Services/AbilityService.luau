--!strict
-- Class abilities in play (T-043). Core/Abilities decides what may be used and when; this carries out what
-- comes back in the world: dashes, blows, throws, missiles, taunts, help for allies, and what stays behind for a
-- while (what a blow does to a body is in Core/Impact, the shape of a place in Core/Zone). Presses arrive by
-- remote, wait here, and are handled inside the simulation step like the rest of the rules. Moving characters and
-- firing remotes happens after it (AbilityService.post).
--
-- Every ability a class starts with is carried out. Of the later ones, decoys, domes, ropes, revealing whoever
-- moves and jumping lightning are only data so far.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Core.Abilities)
local Dodge = require(Shared.Core.Dodge)
local Effects = require(Shared.Core.Effects)
local Impact = require(Shared.Core.Impact)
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
local LINGER_S = 0.5 -- how long a place's slow or healing stays on someone who has left it
local TALL = 10 -- studs above the floor that such a place reaches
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

type Unit = {
	c: Combatants.Combatant,
	caster: Abilities.Caster,
	slots: { string }, -- ability ids on Q E R Z X
	pressed: number?,
	ally: Combatants.Combatant?, -- the teammate the ability being cast is for
	burst: { at: Vector3, lamp: Model?, place: Place? }?, -- the light Kindle is about to burst
	env: Abilities.Env,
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
	pierce: boolean?, -- a dash that goes on through whoever it meets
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
	burned: { [Combatants.Combatant]: number },
}
type Trap =
	{ id: number, by: Unit, trap: number, ability: string, at: Vector3, effects: { Abilities.Effect } }
-- A blow that was announced and lands a moment later (Judgement).
type Mark = {
	by: Unit,
	at: Vector3,
	due: number,
	reach: number,
	ability: string,
	effects: { Abilities.Effect },
}

local units: { [Combatants.Combatant]: Unit } = {}
local moves: { Move } = {}
local places: { Place } = {}
local traps: { Trap } = {}
local marks: { Mark } = {}
local lastId = 0
local nextLook = 0
local fx: { { any } } = {}
local said: { { player: Player, text: string } } = {}

local WHY: { [string]: string } = {
	["not charged"] = "Your ultimate isn't charged yet.",
	["no stamina"] = "Not enough stamina.",
	["no focus"] = "Not enough Focus. Land some blows, or hide in the dark.",
	["no resonance"] = "Out of Resonance. Hits with your staff bring it back.",
	["no devotion"] = "Not enough Devotion. Land some blows.",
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
	return a ~= b and (a.fighter.team == nil or a.fighter.team ~= b.fighter.team)
end

-- Give a fresh combatant its class's level 1 abilities (saved loadouts come with profiles).
function AbilityService.attach(c: Combatants.Combatant, classId: string)
	local start = Db.starters[classId]
	local caster, problem =
		Abilities.new(rules, Db.classes[classId], c.fighter, start.abilities, start.perks, start.ultimate)
	if not caster then
		warn("[Lewter] no abilities for", classId, problem)
		return
	end
	local slots = table.clone(start.abilities)
	slots[5] = start.ultimate :: string
	c.caster = caster
	c.statuses = caster.statuses
	units[c] = {
		c = c,
		caster = caster,
		slots = slots,
		pressed = nil,
		shoved = {},
		env = { dark = false, slow = false },
	}
	for i, id in slots do
		c.model:SetAttribute("Ability" .. i, id)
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
	dir: Vector3,
	metres: number,
	onHit: { Abilities.Effect },
	pierce: boolean,
	now: number
)
	local studs, ms = metres * S, metres * DASH_MS_PER_M
	halt(u.c)
	table.insert(moves, {
		c = u.c,
		dir = dir,
		speed = studs / (ms / 1000),
		left = studs,
		by = u,
		effects = onHit,
		thrower = nil,
		total = studs,
		startAt = now,
		ms = ms,
		hard = false,
		pierce = pierce,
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
	pin: number?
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
	local damage, blow, breaks = 0, false, false
	local pin: number? = nil
	for _, e in list do
		if e.stat == "weapon_pct" then
			damage += from.c.weaponDamage * e.value / 100
			blow = true
		elseif e.kind == "damage" then
			damage += e.value
		elseif e.stat == "guard_break" then
			breaks = true
		elseif e.stat == "pin" then
			pin = e.duration
		end
	end
	local guarded = false
	if damage > 0 then
		-- a perfect block turns a weapon's blow, not a shaking floor
		local kind = Combatants.strike(from.c, target, damage, { breaksGuard = breaks, parry = blow }, now)
		if kind == "dodged" or kind == "parried" or kind == "ignored" or kind == "killed" then
			return
		end
		guarded = kind == "blocked"
	elseif target.dodge and Dodge.invulnerable(target.dodge, rules.combat, now) then
		Combatants.tell("dodged", target, from.c)
		return
	end
	local weight = target.weight or 1
	for _, e in list do
		if e.stat == "knockback" then
			local away = flat(tRoot.Position - (centre or root.Position))
				or flat(root.CFrame.LookVector)
				or Vector3.zAxis
			throw(from, target, away, Impact.throw(e.value, weight, guarded, rules.p), not guarded, now, pin)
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
			if e.stat == "burn_per_s" then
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

local function metresOf(v: Vector3): (number, number)
	return v.X / S, v.Z / S
end

local function within(p: Place, at: Vector3): boolean
	local x, z = metresOf(at)
	return math.abs(at.Y - p.at.Y - 3) < TALL and Zone.contains(p.shape, x, z)
end

local function dropPlace(p: Place)
	local i = table.find(places, p)
	if i then
		table.remove(places, i)
		table.insert(fx, { p.by.c.model, p.ability, "zone_end", p.id })
	end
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

local function stepPlaces(now: number)
	for _, p in table.clone(places) do
		if now >= p.until_ then
			dropPlace(p)
			continue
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
				if hostile ~= (e.target == "enemies") then
					continue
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
	local slow = Vector3.new(v.X, 0, v.Z).Magnitude <= walk * 1.1 -- anything but a sprint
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
local function strikeAround(u: Unit, at: Vector3, metres: number, list: { Abilities.Effect }, now: number)
	worldOnly()
	local from = at + Vector3.new(0, 2, 0)
	for _, other in Combatants.all() do
		local oRoot = rootOf(other)
		if oRoot and not other.fighter.dead and enemies(u.c, other) then
			local to = oRoot.Position - from
			local near = math.abs(to.Y) < TALL and Vector3.new(to.X, 0, to.Z).Magnitude <= metres * S
			if near and workspace:Raycast(from, to, ray) == nil then
				affect(u, other, list, now, at)
			end
		end
	end
end

-- An ability's missile, from the caster to what they aim at. Teammates don't stop it.
local function shoot(u: Unit, root: BasePart, id: string, list: { Abilities.Effect })
	local mates: { Instance } = {}
	for _, other in Combatants.all() do
		if other ~= u.c and not enemies(u.c, other) then
			table.insert(mates, other.model)
		end
	end
	local from = eyeOf(root) + root.CFrame.LookVector
	local dir = ProjectileService.aim(id, from, aimPoint(u, root))
	ProjectileService.fire(u.c, id, from, dir, 0, mates, nil, function(target, at)
		local tRoot = rootOf(target)
		if tRoot then
			table.insert(fx, { u.c.model, id, "burst", tRoot.Position })
		end
		affect(u, target, list, at)
	end)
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
		throw(u, ally, flat(to) or Vector3.zAxis, to.Magnitude / S - 1.2, false, now)
		table.insert(fx, { u.c.model, e.ability, "beam", ally.model })
		return
	end
	Abilities.receive(ally.caster, rules, e, now)
	if e.kind == "heal" then
		local f = u.c.fighter
		local echo = e.value * Abilities.perk(u.caster, "heal_echo_pct") / 100
		f.health = math.min(f.maxHealth, f.health + echo)
	end
end

-- Returns the spot on the floor where it happened, if it was aimed at one.
local function release(u: Unit, ev: Abilities.Event, now: number): Vector3?
	local root = rootOf(u.c)
	if not root then
		return nil
	end
	local a = rules.abilities[ev.ability]
	local aimed = a.range_m > 0 and (a.kind == "cast" or a.kind == "throw")
	local at = if ev.mode == "burst" and u.burst
		then u.burst.at
		elseif aimed or (a.kind == "trap" and a.range_m > 2) then spot(u, root, a.range_m)
		else floorAt(root.Position)
	local onHit: { Abilities.Effect } = {}
	local onEnemies: { Abilities.Effect } = {}
	local fromBehind: { Abilities.Effect } = {}
	local inTrap: { Abilities.Effect } = {}
	local reach, back, pierce = 0, false, false
	local place =
		{ radius = 0, seconds = 0, light = 0, smoke = false, reveals = false, inside = {} :: { any } }
	for _, e in ev.effects do
		if e.when == "hit" then
			table.insert(onHit, e)
		elseif e.when == "trap" then
			table.insert(inTrap, e)
		elseif e.when == "backstab" then
			table.insert(fromBehind, e)
		elseif e.when == "zone" then
			table.insert(place.inside, e)
			place.radius = math.max(place.radius, e.radius)
			place.seconds =
				math.max(place.seconds, a.duration_s, if e.stat == "burn_per_s" then 0 else e.duration)
		elseif e.stat == "light" then
			place.light, place.seconds = e.radius, math.max(place.seconds, e.duration)
			place.radius = math.max(place.radius, e.radius)
		elseif e.stat == "reveal" then
			place.reveals = true
		elseif e.stat == "sight_block" then
			place.smoke, place.seconds = true, math.max(place.seconds, e.duration)
			place.radius = math.max(place.radius, e.radius)
		elseif e.stat == "backward" then
			back = true
		elseif e.stat == "pierce" then
			pierce = true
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
		elseif e.target == "monsters" and e.stat == "taunt" then
			local taunt = AbilityService.onTaunt
			for _, other in inRange(u, e.radius) do
				if other.player == nil and taunt then
					taunt(other.model, u.c.model, e.duration)
				end
			end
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
			reach = math.max(reach, e.radius)
		end
	end
	if reach > 0 and ev.ability == "cle_judgement" then
		local wait = rules.p.judgement_delay_s
		table.insert(marks, {
			by = u,
			at = at,
			due = now + wait * 1000,
			reach = reach,
			ability = ev.ability,
			effects = onEnemies,
		})
		table.insert(fx, { u.c.model, ev.ability, "mark", at, reach, wait })
	elseif reach > 0 and aimed then
		if ev.mode == "burst" then
			table.insert(fx, { u.c.model, ev.ability, "burst", at })
		end
		strikeAround(u, at, reach, onEnemies, now)
	elseif reach > 0 then
		local arc = rules.p[ev.ability .. "_arc_deg"] or 360
		for _, other in inRange(u, reach) do
			if enemies(u.c, other) and ahead(u, other, arc) and Combatants.clear(u.c, other) then
				local list = onEnemies
				if #fromBehind > 0 and (ev.hidden or Combatants.behind(root.Position, other)) then
					list = table.clone(onEnemies)
					for _, e in fromBehind do
						table.insert(list, e)
					end
					Combatants.tell("backstab", other, u.c)
				end
				affect(u, other, list, now)
			end
		end
	end
	if place.seconds > 0 then
		local x, z = metresOf(at)
		local look = root.CFrame.LookVector
		local shape = if ev.ability == "mag_flame_wall"
			then Zone.across(x, z, look.X, look.Z, place.radius)
			else Zone.circle(x, z, place.radius)
		local p: Place = {
			id = newId(),
			by = u,
			ability = ev.ability,
			at = at,
			shape = shape,
			until_ = now + place.seconds * 1000,
			inside = place.inside,
			smoke = place.smoke,
			light = place.light,
			reveals = place.reveals,
			burned = {},
		}
		table.insert(places, p)
		table.insert(fx, {
			u.c.model,
			ev.ability,
			"zone",
			at,
			place.radius,
			place.seconds,
			p.id,
			flat(look) or Vector3.zAxis,
		})
	end
	if ev.trap and #inTrap > 0 then
		local id = newId()
		table.insert(
			traps,
			{ id = id, by = u, trap = ev.trap, ability = ev.ability, at = at, effects = inTrap }
		)
		table.insert(fx, { u.c.model, ev.ability, "trap", at, id })
	end
	if a.kind == "dash" then
		local look = flat(root.CFrame.LookVector) or Vector3.zAxis
		dash(u, if back then -look else look, ev.range, onHit, pierce, now)
	elseif a.kind == "projectile" then
		shoot(u, root, ev.ability, onHit)
	end
	return if aimed then at else nil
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
	u.ally, u.burst = nil, nil
	local modes: { [string]: boolean } = {}
	for _, e in rules.effects[id] do
		modes[e.mode] = true
	end
	local a = rules.abilities[id]
	if modes.ally then
		u.ally = allyInSight(u, a.range_m)
		return if u.ally then "ally" elseif modes.self then "self" else "dome"
	elseif modes.burst then
		u.burst = lightAimedAt(u, a.range_m)
		return if u.burst then "burst" else "light"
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

-- Hold the Line: throw one enemy back from the front, unless that just happened.
local function shove(u: Unit, other: Combatants.Combatant, now: number)
	local last = u.shoved[other]
	if last and now - last < rules.p.contact_every_ms then
		return
	end
	local list: { Abilities.Effect } = {}
	for _, id in Abilities.activeStances(u.caster) do
		for _, e in rules.effects[id] do
			if e.when == "contact" then
				table.insert(list, {
					ability = id,
					when = e.when,
					target = e.target,
					kind = e.kind,
					stat = e.stat,
					value = e.value,
					duration = e.duration_s,
					radius = e.radius_m,
				})
			end
		end
	end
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
	local reach = 0
	for _, id in Abilities.activeStances(u.caster) do
		for _, e in rules.effects[id] do
			reach = if e.when == "contact" then math.max(reach, e.radius_m) else reach
		end
	end
	for _, other in inRange(u, reach) do
		local oRoot = rootOf(other)
		if root and oRoot and enemies(u.c, other) and Combatants.inFront(root, oRoot) then
			shove(u, other, now)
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
	end
	for i = #marks, 1, -1 do
		local m = marks[i]
		if now >= m.due then
			table.remove(marks, i)
			table.insert(fx, { m.by.c.model, m.ability, "burst", m.at })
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
		end
	end
end

-- Heights from the root to look for obstacles at: the chest, and just off the floor for chests and barrels.
local function rayHeights(c: Combatants.Combatant, root: BasePart): { number }
	local hum = c.model:FindFirstChildOfClass("Humanoid")
	return { 0, 0.4 - ((if hum then hum.HipHeight else 2) + root.Size.Y / 2) }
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
	hold(m.c, "stagger", rules.p.slam_stagger_s, now, true)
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
				for _, y in rayHeights(m.c, root) do
					if
						not over
						and workspace:Raycast(root.Position + Vector3.new(0, y, 0), step + m.dir * 1.5, ray)
					then
						over = true
					end
				end
				if over then
					slam(m, now)
				else
					root.CFrame += step
					m.left -= step.Magnitude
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
		end
	end
end

-- What the owner's hotbar shows: when each ability is ready again, what is active, the ultimate's charge.
-- Times are on workspace:GetServerTimeNow(), which clients share.
local function mirror(u: Unit, now: number)
	local model, clock = u.c.model, workspace:GetServerTimeNow()
	for i, id in u.slots do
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
			on = u.c.fighter.shield > 0 and now < u.c.fighter.shieldUntil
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
	for _, s in said do
		if AbilityService.notify then
			AbilityService.notify(s.player, s.text)
		end
	end
	table.clear(said)
end

function AbilityService.start()
	Combatants.onAbilityEvents = AbilityService.handle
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
