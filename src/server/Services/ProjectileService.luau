--!strict
-- Arrows and bolts in flight (Core/Projectile). Each step every projectile flies its segment, the
-- server raycasts it, and contact with a combatant is resolved with the same rules as melee (a guard
-- blocks, never parries). Arrows are server parts, so every client sees the same flight.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Core.Abilities)
local Projectile = require(Shared.Core.Projectile)
local Dodge = require(Shared.Core.Dodge)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Combatants = require(script.Parent.Combatants)

local ProjectileService = {}
local S = Config.StudsPerMetre

local rows = Projectile.rows(
	(require :: any)(
		Shared:WaitForChild("Data")
			:WaitForChild("Generated")
			:WaitForChild("Combat")
			:WaitForChild("Projectiles")
	)
)

type Flight = {
	p: Projectile.Projectile,
	shooter: Combatants.Combatant,
	damage: number,
	from: Vector3, -- where it was loosed
	part: BasePart?, -- made in the first step, outside the simulation callback
	skip: { Instance }, -- models the arrow passes through (the shooter, and its allies for monsters)
	swing: Abilities.Swing?, -- a player's shot: what the attack carried when it was loosed
	power: number, -- how far the bow was drawn, up to 1
	onHit: OnHit?, -- an ability's missile: this settles the hit instead of the weapon rules
	onStop: OnStop?, -- and this what happens where it strikes the world
}
type OnHit = (Combatants.Combatant, number) -> ()
type OnStop = (Vector3, number) -> ()

-- Set by AbilityService: does a dome or wall of light stop this shooter's missile between two points?
ProjectileService.blocked = nil :: ((Combatants.Combatant, Vector3, Vector3) -> boolean)?

-- Set by ChestService: a player's missile strikes something that isn't a character.
ProjectileService.onWorldHit = nil :: ((BasePart, Combatants.Combatant) -> ())?

local flights: { Flight } = {}
local folder: Folder? = nil
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude

local function toMetres(v: Vector3): Projectile.Vec
	return { x = v.X / S, y = v.Y / S, z = v.Z / S }
end

local function toStuds(v: Projectile.Vec): Vector3
	return Vector3.new(v.x * S, v.y * S, v.z * S)
end

-- Missiles that aren't arrows: a glowing ball of fire, a crystal shard.
local LOOKS: { [string]: { size: Vector3, color: Color3, ball: boolean?, light: number? } } = {
	firebolt = {
		size = Vector3.new(1, 1, 1),
		color = Color3.fromRGB(255, 138, 48),
		ball = true,
		light = 12,
	},
	crystal_shard = { size = Vector3.new(0.35, 0.35, 1.3), color = Color3.fromRGB(110, 226, 255) },
	spark = {
		size = Vector3.new(0.5, 0.5, 0.5),
		color = Color3.fromRGB(150, 180, 255),
		ball = true,
		light = 8,
	},
	mag_firebolt = {
		size = Vector3.new(1.5, 1.5, 1.5),
		color = Color3.fromRGB(255, 120, 36),
		ball = true,
		light = 18,
	},
	mag_frost_lance = { size = Vector3.new(0.5, 0.5, 4), color = Color3.fromRGB(150, 226, 255), light = 12 },
	war_hook = { size = Vector3.new(0.7, 0.7, 2.2), color = Color3.fromRGB(196, 206, 222) },
	rog_swap = { size = Vector3.new(0.3, 0.3, 1.8), color = Color3.fromRGB(176, 120, 255), light = 8 },
	nec_spear = { size = Vector3.new(0.5, 0.5, 4.4), color = Color3.fromRGB(236, 230, 208), light = 8 },
	nec_siphon = {
		size = Vector3.new(1.1, 1.1, 1.1),
		color = Color3.fromRGB(110, 236, 150),
		ball = true,
		light = 14,
	},
	pal_hammer = { size = Vector3.new(1.8, 1.1, 1.1), color = Color3.fromRGB(255, 226, 140), light = 16 },
	shk_lance = { size = Vector3.new(0.6, 0.6, 4.6), color = Color3.fromRGB(134, 40, 70), light = 8 },
	cle_binding_chain = {
		size = Vector3.new(0.4, 0.4, 2.6),
		color = Color3.fromRGB(255, 226, 140),
		light = 10,
	},
}

local function plainPart(look: any): BasePart
	local p = Instance.new("Part")
	p.Name = "Missile"
	p.Shape = if look.ball then Enum.PartType.Ball else Enum.PartType.Block
	p.Size = look.size
	p.Color = look.color
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	if look.light then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = look.color, look.light, 1.5, false
		l.Parent = p
	end
	return p
end

local function missilePart(rowId: string): BasePart
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Projectiles"
		f.Parent = workspace
		folder = f
	end
	if LOOKS[rowId] then
		local m = plainPart(LOOKS[rowId])
		m.Parent = folder
		return m
	end
	local p = Instance.new("Part")
	p.Name = "Arrow"
	p.Size = Vector3.new(0.12, 0.12, 2.4)
	p.Color = Color3.fromRGB(150, 130, 100)
	p.Material = Enum.Material.Wood
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Size = Vector3.new(0.16, 0.16, 0.3)
	tip.Color = Color3.fromRGB(60, 58, 56)
	tip.Material = Enum.Material.Metal
	tip.Anchored = true
	tip.CanCollide = false
	tip.CanQuery = false
	tip.CanTouch = false
	tip.Parent = p
	p.Parent = folder
	return p
end

local function place(part: BasePart, at: Vector3, dir: Vector3)
	if dir.Magnitude < 1e-4 then
		return
	end
	local cf = CFrame.lookAt(at, at + dir)
	part.CFrame = cf
	local tip = part:FindFirstChild("Tip")
	if tip and tip:IsA("BasePart") then
		tip.CFrame = cf * CFrame.new(0, 0, -part.Size.Z / 2)
	end
end

-- Fire `rowId` from `from` (studs) along `dir` (any length). `skip` lists models it passes through. `swing` comes
-- with a player's shot, `onHit` (target, now in ms), `onStop` (where, now) and a range in metres with an ability's
-- missile.
function ProjectileService.fire(
	shooter: Combatants.Combatant,
	rowId: string,
	from: Vector3,
	dir: Vector3,
	damage: number,
	skip: { Instance }?,
	swing: Abilities.Swing?,
	onHit: OnHit?,
	onStop: OnStop?,
	rangeM: number?
)
	local row = rows[rowId]
	if not row then
		return
	end
	local p = Projectile.launch(row, toMetres(from), { x = dir.X, y = dir.Y, z = dir.Z }, rangeM)
	local list = table.clone(skip or {})
	table.insert(list, shooter.model)
	for model, other in Combatants.all() do
		if other.master and shooter.fighter.team == other.fighter.team then
			table.insert(list, model) -- it flies past its own side's servants
		elseif shooter.truce and other.player then
			table.insert(list, model) -- and past friends
		end
	end
	table.insert(flights, {
		p = p,
		shooter = shooter,
		damage = damage,
		from = from,
		part = nil,
		skip = list,
		swing = swing,
		power = if swing then shooter.shotPower or 1 else 1,
		onHit = onHit,
		onStop = onStop,
	})
end

-- Launch direction (studs) from `from` that lands on `to`, allowing for the drop; straight if out of reach.
function ProjectileService.aim(rowId: string, from: Vector3, to: Vector3): Vector3
	local row = rows[rowId]
	local d = row and Projectile.aim(row, toMetres(from), toMetres(to))
	if d then
		return Vector3.new(d.x, d.y, d.z)
	end
	return to - from
end

local function finish(f: Flight, stuck: boolean)
	Projectile.stop(f.p)
	local part = f.part
	if not part then
		return
	elseif stuck and part.Name == "Arrow" then
		task.delay(8, function()
			part:Destroy()
		end)
	else
		part:Destroy()
	end
end

-- One step of flight for every projectile. `now` in ms, `dt` in seconds. Runs after the simulation,
-- because it makes and moves parts.
function ProjectileService.step(now: number, dt: number)
	local i = 1
	while i <= #flights do
		local f = flights[i]
		if not f.part then
			local part = missilePart(f.p.row.id)
			local v = f.p.vel
			place(part, toStuds(f.p.pos), Vector3.new(v.x, v.y, v.z))
			f.part = part
		end
		local part = f.part :: BasePart
		local seg = Projectile.step(f.p, dt)
		local done = seg == nil
		if seg then
			local a, b = toStuds(seg.from), toStuds(seg.to)
			local filter = table.clone(f.skip) -- arrows never hit arrows
			local f2 = folder
			if f2 then
				table.insert(filter, f2)
			end
			ray.FilterDescendantsInstances = filter
			local hit = workspace:Raycast(a, b - a, ray)
			local stops = ProjectileService.blocked
			if stops and stops(f.shooter, a, if hit then hit.Position else b) then
				finish(f, false)
				done = true
			elseif hit then
				place(part, hit.Position - (b - a).Unit * 0.9, b - a)
				local model = hit.Instance:FindFirstAncestorOfClass("Model")
				local target = model and Combatants.get(model)
				local rolling = target and target.dodge and Dodge.invulnerable(target.dodge, Db.combat, now)
				if target and rolling then
					place(part, b, b - a) -- it flies on past a rolling target
					table.insert(f.skip, target.model)
					Combatants.tell("dodged", target, f.shooter)
				elseif target and not target.fighter.dead and f.onHit then
					f.onHit(target, now)
					finish(f, false)
				elseif target and not target.fighter.dead then
					local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
					local look = if tRoot then tRoot.CFrame.LookVector else Vector3.zAxis
					local mult = if target.takenFrom then target.takenFrom(target, f.from) else 1
					local caster, info = f.shooter.caster, nil
					if caster and f.swing then
						info = Combatants.hitInfo(target, Combatants.zoneOf(hit.Instance), now)
					end
					if target.caster then
						mult *= Abilities.takenMult(target.caster, now)
					end
					local result = Projectile.resolveHit(Db.combat, f.p, f.shooter.fighter, target.fighter, {
						weaponDamage = f.damage * mult,
						zone = Combatants.zoneOf(hit.Instance),
						inFront = Projectile.inFront(Db.combat, f.p, { x = look.X, y = look.Y, z = look.Z }),
						now = now,
					})
					if caster and info and (result.kind == "hit" or result.kind == "killed") then
						Abilities.hitLanded(caster, info)
					end
					Combatants.report(
						f.shooter,
						target,
						result,
						if info
							then { heavy = false, shot = true, head = info.head == true, power = f.power }
							else nil
					)
					finish(f, false)
				else
					if f.onStop then
						f.onStop(hit.Position + hit.Normal, now)
					end
					if ProjectileService.onWorldHit and f.shooter.player and hit.Instance:IsA("BasePart") then
						ProjectileService.onWorldHit(hit.Instance, f.shooter)
					end
					finish(f, true) -- stuck in a wall or the floor
				end
				done = not rolling
			else
				place(part, b, b - a)
			end
		end
		if done then
			if not f.p.done then
				finish(f, false)
			end
			table.remove(flights, i)
		else
			i += 1
		end
	end
end

return ProjectileService
