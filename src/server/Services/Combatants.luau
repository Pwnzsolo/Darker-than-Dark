--!strict
-- Every model that can fight (players now, monsters later) and the server-side combat step.
-- Decisions happen only here, on the server. Clients see results through character attributes:
--   Health, Stamina, CombatPhase ("idle"|"windup"|"active"|"recovery"|"stagger"), AttackKind, Blocking.
-- Lag compensation (T-033): a player's swing is judged against targets put back to where that
-- player saw them (Core/LagComp). Hits on players are held for their ping so a block already on its
-- way can still block or parry (T-035).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
local LagComp = require(Shared.Core.LagComp)
local Dodge = require(Shared.Core.Dodge)
local Abilities = require(Shared.Core.Abilities)
local Effects = require(Shared.Core.Effects)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Noise = require(script.Parent.Noise)

local rules = Db.combat

export type Combatant = {
	model: Model,
	fighter: Combat.Fighter,
	weaponFamily: string,
	weaponDamage: number,
	reachStuds: number,
	player: Player?,
	master: Combatant?, -- a servant raised from the dead: whose (ServantService)
	-- input edge tracking (players) or AI intents
	attackHeldSince: number?,
	wantBlock: boolean, -- block button state last step; a new block needs a fresh press
	swingDir: string,
	checkedWall: boolean,
	onDeath: ((Combatant, Combatant?) -> ())?,
	history: LagComp.History<CFrame>?, -- recent root positions, for rewinding
	onHit: ((Combatant, Combatant, string) -> ())?, -- (self, target, result kind) after a landed blow
	ranged: boolean?, -- attacks are projectiles (ProjectileService); no melee sweep in the active phase
	takenFrom: ((Combatant, Vector3) -> number)?, -- (self, attacker position) damage multiplier: a golem's stone front
	outOfReach: ((Combatant, Vector3) -> boolean)?, -- a boss: burns and rains from this spot do nothing to it either
	onActive: ((Combatant, number) -> ())?, -- (self, now ms) once when an attack turns active
	truce: boolean?, -- a player who can't hurt other players, nor they them (Combatants.truce)
	dodge: any?, -- Core/Dodge state (players): hits pass through during a roll's safe part
	wasActive: boolean?,
	caster: Abilities.Caster?, -- class abilities (players; AbilityService)
	statuses: Effects.List?, -- timed effects; a player's are its caster's
	swing: Abilities.Swing?, -- what the current attack carries (Ambush, a stance), kept until it lands
	weight: number?, -- how far abilities throw it (Core/Impact.weight); nil is 1
	resting: boolean?, -- a monster far from every player (MonsterService): skipped until someone comes near
	dodgedBy: { attack: any, targets: { [Combatant]: boolean } }?, -- who already rolled through this attack
	aim: Vector3?, -- a player's crosshair in the world, as their client says (AbilityService)
	shotPower: number?, -- how far the bow was drawn when it was let go, up to 1
	burn: Burn?, -- damage over time that has not been dealt yet
	burnedBy: Combatant?, -- who set it alight
	tickedAt: number?, -- how far its timed effects have been worked out (ms)
}
type Burn = { damage: number, since: number }

local Combatants = {}
-- Set by AbilityService: carries out ability events (a broken cast, a stance that ended).
Combatants.onAbilityEvents = nil :: ((Combatant, { Abilities.Event }, number) -> ())?
-- Set by AbilityService: how a blow ended (Combat.HitResult kinds, or "dodged"), and a kill, for talents that answer to
-- them. `weapon` comes with a swing or a shot.
export type Weapon = { heavy: boolean, shot: boolean, head: boolean, power: number }
Combatants.onBlow = nil :: ((Combatant, Combatant, string, Weapon?, number) -> ())?
Combatants.onKill = nil :: ((Combatant, Combatant, number) -> ())?
-- Set by AbilityService: a melee blow stopped dead on someone holding the line (attacker, holder, now).
Combatants.onBraced = nil :: ((Combatant, Combatant, number) -> ())?
-- Set by ChestService: a player's blade is out. Called inside the simulation step, once per swing.
Combatants.onSwing = nil :: ((Combatant) -> ())?
local byModel: { [Model]: Combatant } = {}
-- Work that is not allowed inside simulation callbacks (Humanoid.Health, remotes, death handling)
-- is queued during the step and done in Combatants.post(), which runs after the simulation.
local pendingKills: { { c: Combatant, by: Combatant? } } = {}
local pendingFeedback: { { any } } = {}
local feedback = Net.get("CombatFeedback")

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
-- Line of sight for hits: only solid world parts block, never characters or decorations without collision.
local losRay = RaycastParams.new()
losRay.FilterType = Enum.RaycastFilterType.Exclude
losRay.RespectCanCollide = true

function Combatants.add(c: Combatant)
	byModel[c.model] = c
	c.statuses = c.statuses or {}
	local hum = c.model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.MaxHealth = c.fighter.maxHealth
		hum.Health = c.fighter.health
	end
	c.model.Destroying:Connect(function()
		byModel[c.model] = nil
	end)
end

function Combatants.remove(model: Model)
	byModel[model] = nil
end

function Combatants.get(model: Model): Combatant?
	return byModel[model]
end

-- Weapon stats from a primary weapon template (or fists).
function Combatants.weapon(t: any?): (string, number, number)
	if not t then
		return "dagger", 6, 3
	end
	return t.family, t.damage, 3 + t.reach_m * Config.StudsPerMetre
end

-- Weapons that shoot, with the missile (projectiles.csv). Bows are drawn by holding the button.
local MISSILE: { [string]: string } = {
	bow = "arrow",
	bow_heavy = "arrow",
	crossbow = "bolt",
	staff = "spark",
	focus = "spark",
}
local DRAW: { [string]: number } = { bow = rules.p.bow_draw_ms, bow_heavy = rules.p.bow_heavy_draw_ms }

function Combatants.missile(family: string): string?
	return MISSILE[family]
end

-- Holding a bow drawn right now?
function Combatants.drawing(c: Combatant): boolean
	return c.attackHeldSince ~= nil and DRAW[c.weaponFamily] ~= nil and c.fighter.phase == "idle"
end

-- Intents (from input or AI) --------------------------------------------------------------------

function Combatants.pressAttack(c: Combatant, now: number)
	if c.attackHeldSince == nil then
		c.attackHeldSince = now
	end
end

local function abilityEvents(c: Combatant, events: { Abilities.Event }, now: number)
	if #events > 0 and Combatants.onAbilityEvents then
		Combatants.onAbilityEvents(c, events, now)
	end
end

-- Released: a tap is a light attack, a hold of heavy_hold_ms or more is a heavy.
function Combatants.releaseAttack(c: Combatant, now: number)
	local since = c.attackHeldSince
	c.attackHeldSince = nil
	if since == nil then
		return
	end
	local draw = DRAW[c.weaponFamily]
	if draw then
		draw /= 1 + (if c.caster then Abilities.talent(c.caster, "draw_speed_pct") else 0) / 100
	end
	c.shotPower = if draw then math.clamp((now - since) / draw, rules.p.shot_min_power, 1) else 1
	local heavy = now - since >= rules.p.heavy_hold_ms and MISSILE[c.weaponFamily] == nil
	local id = c.weaponFamily .. (if heavy then "_heavy" else "_light")
	if not rules.attacks[id] then
		id = "sword" .. (if heavy then "_heavy" else "_light")
	end
	if Combat.startAttack(c.fighter, rules, id, now) then
		if c.caster then
			local swing, events = Abilities.attackStarted(
				c.caster,
				Db.abilities,
				now,
				{ heavy = heavy, shot = MISSILE[c.weaponFamily] ~= nil }
			)
			c.swing = swing
			abilityEvents(c, events, now)
		end
		c.swingDir = if heavy then "overhead" elseif c.swingDir == "left" then "right" else "left"
		c.checkedWall = false
		local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Noise.emit(root.Position, Db.ai.swing_noise_m, c.model)
		end
	end
end

-- Start a specific attack (monsters). `slower`: how many times as long its wind-up takes.
function Combatants.attackWith(
	c: Combatant,
	attackId: string,
	dir: string,
	now: number,
	slower: number?
): boolean
	local ok = Combat.startAttack(c.fighter, rules, attackId, now, slower)
	if ok then
		c.swingDir = dir
		c.checkedWall = true -- monster swings don't bounce
	end
	return ok
end

function Combatants.setBlock(c: Combatant, want: boolean, now: number)
	local f = c.fighter
	local pressed = want and not c.wantBlock
	c.wantBlock = want
	if pressed and DRAW[c.weaponFamily] then
		c.attackHeldSince = nil -- the string is let down
	end
	-- Only a fresh press raises the guard, so a broken guard stays down until the button is released.
	if pressed and not f.blocking then
		if f.phase == "windup" then
			Combat.feint(f, rules, now)
		else
			Combat.startBlock(f, rules, now)
		end
	elseif not want and f.blocking then
		Combat.stopBlock(f, rules, now)
	end
end

-- Geometry --------------------------------------------------------------------------------------

local function zoneOf(part: BasePart): string
	local n = part.Name
	if n == "Head" then
		return "head"
	elseif n:find("Arm") or n:find("Leg") or n:find("Hand") or n:find("Foot") then
		return "limb"
	end
	return "torso"
end

-- What a boss carries or wears that a blade passes through: a hit has to reach its body.
local NOT_BODY: { [string]: boolean } = { LeftWing = true, RightWing = true, Club = true }
local ZONE_RANK: { [string]: number } = { torso = 3, head = 2, limb = 1 }

-- Is `attackerRoot` inside the defender's frontal block cone?
local function inFront(defRoot: BasePart, attackerRoot: BasePart): boolean
	local toAttacker = attackerRoot.Position - defRoot.Position
	local flat = Vector3.new(toAttacker.X, 0, toAttacker.Z)
	if flat.Magnitude < 1e-3 then
		return true
	end
	local look = defRoot.CFrame.LookVector
	local cosHalf = math.cos(math.rad(rules.p.block_cone_deg / 2))
	return Vector3.new(look.X, 0, look.Z).Unit:Dot(flat.Unit) >= cosHalf
end

local function lerpCFrame(a: CFrame, b: CFrame, t: number): CFrame
	return a:Lerp(b, t)
end

local function kill(c: Combatant, by: Combatant?)
	table.insert(pendingKills, { c = c, by = by })
end

type HeldHit = {
	attacker: Combatant,
	target: Combatant,
	zone: string,
	direction: string,
	damage: number,
	attack: any,
	due: number,
	blockSince: number?, -- the defender's guard at contact, kept if they let go during the hold
	swing: Abilities.Swing?,
}
local heldHits: { HeldHit } = {}

-- Is this spot behind their back?
function Combatants.behind(from: Vector3, target: Combatant): boolean
	local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not tRoot then
		return false
	end
	local to = from - tRoot.Position
	local flat = Vector3.new(to.X, 0, to.Z)
	return flat.Magnitude > 1e-3 and tRoot.CFrame.LookVector:Dot(flat.Unit) < -0.5
end

-- What abilities want to know about a hit.
local function hitInfo(target: Combatant, zone: string, now: number): Abilities.Hit
	local f = target.fighter
	return {
		head = zone == "head",
		slowed = Effects.has(target.statuses or {}, "slow_pct", now),
		staggered = f.phase == "stagger",
	}
end

Combatants.hitInfo = hitInfo

-- In the beginners' dungeon players can't hurt each other at all (dungeons.csv friendly_fire).
-- Their servants keep the peace as well.
function Combatants.truce(a: Combatant, b: Combatant): boolean
	local x, y = a.master or a, b.master or b
	return x.truce == true and x ~= y and x.player ~= nil and y.player ~= nil
end

local function judge(
	c: Combatant,
	target: Combatant,
	zone: string,
	direction: string,
	damage: number,
	now: number,
	held: any?,
	swing: Abilities.Swing?
)
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and tRoot) or Combatants.truce(c, target) then
		return
	end
	local info = hitInfo(target, zone, now)
	if target.caster then
		damage *= Abilities.takenMult(target.caster, now)
	end
	if target.takenFrom then
		damage *= target.takenFrom(target, root.Position)
	end
	local result = Combat.resolveHit(rules, c.fighter, target.fighter, {
		weaponDamage = damage,
		zone = zone,
		direction = direction,
		inFront = inFront(tRoot, root),
		now = now,
		held = held,
	})
	if c.caster and swing and (result.kind == "hit" or result.kind == "killed") then
		Abilities.hitLanded(c.caster, info)
	end
	local braced = target.fighter.braced
	Combatants.report(
		c,
		target,
		result,
		if swing then { heavy = swing.heavy, shot = false, head = zone == "head", power = 1 } else nil
	)
	if braced and result.kind == "blocked" and Combatants.onBraced then
		Combatants.onBraced(c, target, now)
	end
end

-- Set by RaidPlayers: a blow landed or was blocked, so gear wears. The killing blow is left out: the body has been
-- emptied by then.
Combatants.onResolved = nil :: ((Combatant, Combatant, string) -> ())?

-- `by`, a player, has killed an enemy.
local function killed(by: Combatant, target: Combatant, now: number)
	if by.caster then
		abilityEvents(by, Abilities.killed(by.caster, Db.abilities, now), now)
	end
	if Combatants.onKill then
		Combatants.onKill(by, target, now)
	end
end

-- Feedback, noise, death and hooks for a resolved hit (melee here, projectiles in ProjectileService).
function Combatants.report(c: Combatant, target: Combatant, result: Combat.HitResult, weapon: Weapon?)
	if result.kind == "ignored" then
		return
	end
	-- a stagger cuts a roll short (Core/Dodge)
	if target.dodge and (result.kind == "hit" or result.kind == "guard_broken") then
		Dodge.stop(target.dodge, target.fighter.lastUpdate)
	end
	local now = target.fighter.lastUpdate
	local friendly = c.fighter.team ~= nil and c.fighter.team == target.fighter.team
	if target.caster then
		abilityEvents(target, Abilities.tookHit(target.caster, Db.abilities, result, now), now)
		if not friendly then
			Abilities.gainCharge(target.caster, Db.abilities, 0, result.damage)
		end
	end
	local who, share = c, 1 -- a servant's blows count for its Necromancer, but not in full
	if c.master then
		who, share = c.master, Db.abilities.p.servant_charge_mult
	end
	if who.caster and not friendly then
		Abilities.gainCharge(who.caster, Db.abilities, result.damage * share, 0)
		if result.kind == "killed" then
			killed(who, target, now)
		end
	end
	local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	table.insert(pendingFeedback, { result.kind, result.damage, target.model, c.model })
	if tRoot then
		Noise.emit(tRoot.Position, Db.ai.hit_noise_m, c.model)
	end
	if result.kind == "killed" then
		kill(target, c)
	end
	if c.onHit then
		c.onHit(c, target, result.kind)
	end
	local kind = result.kind
	if Combatants.onResolved and (kind == "hit" or kind == "blocked" or kind == "guard_broken") then
		Combatants.onResolved(c, target, kind)
	end
	if Combatants.onBlow and not friendly then
		Combatants.onBlow(c, target, kind, weapon, now)
	end
end

-- Tell every client about something that happened to `target` (client/Impact, Hud, Feel).
function Combatants.tell(kind: string, target: Combatant, by: Combatant, damage: number?)
	table.insert(pendingFeedback, { kind, damage or 0, target.model, by.model })
	if kind == "dodged" and Combatants.onBlow then
		Combatants.onBlow(by, target, kind, nil, target.fighter.lastUpdate)
	end
end

-- An ability's blow: a guard in front counts, and so does a roll's safe part. Returns what became of it
-- (Combat.HitResult kinds, or "dodged").
function Combatants.strike(
	c: Combatant,
	target: Combatant,
	amount: number,
	opts: { breaksGuard: boolean, parry: boolean },
	now: number
): string
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and tRoot) or Combatants.truce(c, target) then
		return "ignored"
	elseif target.dodge and Dodge.invulnerable(target.dodge, rules, now) then
		Combatants.tell("dodged", target, c)
		return "dodged"
	end
	if target.caster then
		amount *= Abilities.takenMult(target.caster, now)
	end
	if target.takenFrom then
		amount *= target.takenFrom(target, root.Position)
	end
	local result = Combat.strike(rules, c.fighter, target.fighter, {
		damage = amount,
		inFront = inFront(tRoot, root),
		breaksGuard = opts.breaksGuard,
		parry = opts.parry,
		now = now,
	})
	Combatants.report(c, target, result)
	return result.kind
end

Combatants.inFront = inFront

-- Damage from an ability that no guard stops (a wall at the end of a throw), but armour and shields count.
function Combatants.hurt(c: Combatant, target: Combatant, amount: number, now: number)
	if Combatants.truce(c, target) then
		return
	end
	local mult = if target.caster then Abilities.takenMult(target.caster, now) else 1
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if target.takenFrom and root then
		mult *= target.takenFrom(target, root.Position)
	end
	Combatants.report(c, target, Combat.hurt(rules, target.fighter, amount * mult, now))
end

-- Fire, holy ground and arrows from above: a little at a time, for as long as it lasts. Unlike `hurt` it breaks no
-- cast or roll and wears no gear, or a burn would be worth more than the blow that lit it.
function Combatants.scorch(target: Combatant, by: Combatant?, amount: number, now: number)
	if by and Combatants.truce(by, target) then
		return
	elseif target.outOfReach and by then
		local root = by.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and target.outOfReach(target, root.Position) then
			return
		elseif root and target.takenFrom then
			amount *= target.takenFrom(target, root.Position) -- its shell holds off fire as well
		end
	end
	local mult = if target.caster then Abilities.takenMult(target.caster, now) else 1
	local result = Combat.hurt(rules, target.fighter, amount * mult, now)
	if result.kind == "ignored" then
		return
	end
	local friendly = by ~= nil and by.fighter.team ~= nil and by.fighter.team == target.fighter.team
	if target.caster and not friendly then
		Abilities.gainCharge(target.caster, Db.abilities, 0, result.damage)
	end
	if by and by.caster and not friendly then
		Abilities.gainCharge(by.caster, Db.abilities, result.damage, 0)
	end
	Combatants.tell("burned", target, by or target, result.damage)
	if result.kind == "killed" then
		if by and by.caster and not friendly then
			killed(by, target, now)
		end
		kill(target, by)
	end
end

-- Burning and healing over time (Core/Effects). Damage is dealt every half second.
local BURN_EVERY_MS = 500
local function overTime(c: Combatant, now: number)
	local list, f = c.statuses, c.fighter
	local from = c.tickedAt or now
	c.tickedAt = now
	if not list or (#list == 0 and not c.burn) then
		return
	end
	local tick = Effects.tick(list, from, now)
	if tick.heal > 0 then
		f.health = math.min(f.maxHealth, f.health + tick.heal)
	end
	if tick.damage > 0 then
		local burn: Burn = c.burn or { damage = 0, since = now }
		burn.damage += tick.damage
		c.burn = burn
	end
	local due = c.burn
	if due and (now - due.since >= BURN_EVERY_MS or tick.damage <= 0) then
		c.burn = nil
		Combatants.scorch(c, c.burnedBy, due.damage, now)
	end
end

-- Nothing solid between one character's chest and another.
function Combatants.clear(c: Combatant, target: Combatant): boolean
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and tRoot) then
		return false
	end
	local bodies: { Instance } = {}
	for model in byModel do
		table.insert(bodies, model)
	end
	local folder = workspace:FindFirstChild("Projectiles")
	if folder then
		table.insert(bodies, folder)
	end
	losRay.FilterDescendantsInstances = bodies
	local from = root.Position + Vector3.new(0, 1, 0)
	return workspace:Raycast(from, tRoot.Position - from, losRay) == nil
end

local function swing(c: Combatant, now: number)
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local horizontal = c.swingDir == "left" or c.swingDir == "right"
	-- A horizontal swing that meets a wall first bounces (SPEC_M1 §4). Checked once per swing.
	if horizontal and not c.checkedWall then
		c.checkedWall = true
		ray.FilterDescendantsInstances = { c.model }
		local side = if c.swingDir == "left" then -1 else 1
		local origin = root.Position + Vector3.new(0, 1, 0)
		local dir = (root.CFrame.RightVector * side * 0.6 + root.CFrame.LookVector).Unit * c.reachStuds
		local hit = workspace:Raycast(origin, dir, ray)
		local owner = hit and hit.Instance:FindFirstAncestorOfClass("Model")
		if hit and hit.Instance.CanCollide and not (owner and owner:FindFirstChildOfClass("Humanoid")) then
			Combat.wallBounce(c.fighter, rules, now)
			table.insert(pendingFeedback, { "wall", 0, c.model })
			return
		end
	end
	local rewind = 0
	if c.player then
		rewind =
			LagComp.rewindMs(c.player:GetNetworkPing(), rules.p.interp_delay_ms, rules.p.rewind_cap_ms, false)
		c.model:SetAttribute("LastRewindMs", math.floor(rewind))
	end
	local box = root.CFrame * CFrame.new(0, 0.5, -c.reachStuds / 2)
	local half = Vector3.new(4.5, 6, c.reachStuds) / 2
	local best: { [Combatant]: string } = {}
	for _, target in byModel do
		-- monsters don't hurt each other, and nobody's blade catches on their own side's servants
		local spared = Combatants.truce(c, target)
			or (c.player == nil or target.master ~= nil)
				and c.fighter.team ~= nil
				and c.fighter.team == target.fighter.team
		local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if target ~= c and not target.fighter.dead and not spared and tRoot then
			-- where the attacker saw this target: shift its body by (then * now^-1)
			local shift = CFrame.identity
			if rewind > 0 and target.history then
				local past = LagComp.sample(target.history, now - rewind, lerpCFrame)
				if past then
					shift = past * tRoot.CFrame:Inverse()
				end
			end
			for _, part in target.model:GetChildren() do
				if part:IsA("BasePart") and not NOT_BODY[part.Name] then
					local p = box:PointToObjectSpace((shift * part.CFrame).Position)
					local pad = part.Size.Magnitude / 4
					if
						math.abs(p.X) <= half.X + pad
						and math.abs(p.Y) <= half.Y + pad
						and math.abs(p.Z) <= half.Z + pad
					then
						local z = zoneOf(part)
						local cur = best[target]
						if
							cur == nil
							or ZONE_RANK[z] > ZONE_RANK[cur]
							or (z == "head" and not horizontal)
						then
							best[target] = z
						end
					end
				end
			end
		end
	end
	-- No hits through walls: something solid between the attacker's chest and the target cancels it.
	for target in best do
		if not Combatants.clear(c, target) then
			best[target] = nil
		end
	end
	-- a dodge roll's safe part: the blade passes through (judged at the moment of contact)
	for target in best do
		if target.dodge and Dodge.invulnerable(target.dodge, rules, now) then
			best[target] = nil
			-- a swing touches its target for several steps: tell the players once per attack
			local told: { attack: any, targets: { [Combatant]: boolean } } = c.dodgedBy
				or { attack = c.fighter.attack, targets = {} }
			if told.attack ~= c.fighter.attack then
				told = { attack = c.fighter.attack, targets = {} }
			end
			c.dodgedBy = told
			if not told.targets[target] then
				told.targets[target] = true
				Combatants.tell("dodged", target, c)
			end
		end
	end
	for target, zone in best do
		if target.player then
			-- hold the hit so a block already on its way from the defender can count
			local held = Combat.claimHit(rules, c.fighter, target.fighter, now)
			if held then
				local hold = LagComp.holdMs(
					target.player:GetNetworkPing(),
					rules.p.interp_delay_ms,
					rules.p.hit_hold_cap_ms
				)
				table.insert(heldHits, {
					attacker = c,
					target = target,
					zone = zone,
					direction = c.swingDir,
					damage = c.weaponDamage,
					attack = held,
					due = now + hold,
					blockSince = if target.fighter.blocking then target.fighter.blockSince else nil,
					swing = c.swing,
				})
				-- contact sound and spark now; the result (damage, block, parry) when judged
				table.insert(pendingFeedback, { "contact", 0, target.model, c.model })
			end
		else
			judge(c, target, zone, c.swingDir, c.weaponDamage, now, nil, c.swing)
		end
	end
end

-- Judge held hits whose hold has run out.
local function judgeHeld(now: number)
	local i = 1
	while i <= #heldHits do
		local h = heldHits[i]
		if now >= h.due then
			table.remove(heldHits, i)
			if h.attacker.model.Parent and h.target.model.Parent then
				local f = h.target.fighter
				local restore = false
				if h.blockSince and not f.blocking and not f.dead then
					f.blocking, f.blockSince, restore = true, h.blockSince, true
				end
				judge(h.attacker, h.target, h.zone, h.direction, h.damage, now, h.attack, h.swing)
				if restore and f.blocking then
					f.blocking = false
				end
			end
		else
			i += 1
		end
	end
end

local function mirror(c: Combatant)
	local f, m = c.fighter, c.model
	m:SetAttribute("Burning", if Effects.has(c.statuses or {}, "burn_per_s", f.lastUpdate) then true else nil)
	m:SetAttribute("Rooted", if Effects.has(c.statuses or {}, "root", f.lastUpdate) then true else nil)
	m:SetAttribute("Slowed", if Effects.has(c.statuses or {}, "slow_pct", f.lastUpdate) then true else nil)
	m:SetAttribute("Drawing", if Combatants.drawing(c) then true else nil)
	m:SetAttribute("Health", math.floor(f.health * 10 + 0.5) / 10)
	m:SetAttribute("Stamina", math.floor(f.stamina))
	if c.player == nil then
		m:SetAttribute("WindupMs", f.windupMs) -- before the phase: the warning is timed by it (client/Feel)
		m:SetAttribute("Blow", if f.attack then f.attack.id else nil) -- which one, for its pose (client/MonsterMotion)
	end
	m:SetAttribute("CombatPhase", f.phase)
	m:SetAttribute("AttackKind", if f.attack then f.attack.kind else nil)
	m:SetAttribute("SwingDir", c.swingDir)
	m:SetAttribute("Blocking", f.blocking)
	m:SetAttribute("Bracing", if f.braced then true else nil)
	m:SetAttribute("Downed", if f.phase == "stagger" and f.lastUpdate < f.downUntil then true else nil)
	m:SetAttribute("Riposte", if f.attack ~= nil and f.attack == f.riposteAttack then true else nil)
end

-- After the simulation step: sync Humanoid health, send hit feedback, handle deaths.
function Combatants.post()
	for _, c in byModel do
		local hum = c.model:FindFirstChildOfClass("Humanoid")
		if hum and not c.fighter.dead and hum.Health ~= c.fighter.health then
			hum.Health = math.max(c.fighter.health, 0.01)
		end
	end
	local feedbackNow = pendingFeedback
	pendingFeedback = {}
	for _, fb in feedbackNow do
		feedback:FireAllClients(fb[1], fb[2], fb[3], fb[4])
	end
	local kills = pendingKills
	pendingKills = {}
	for _, k in kills do
		local hum = k.c.model:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = 0
		end
		k.c.model:SetAttribute("Health", 0)
		if k.c.onDeath then
			k.c.onDeath(k.c, k.by and (k.by.master or k.by))
		end
	end
end

-- One server step. `now` in ms.
function Combatants.step(now: number)
	judgeHeld(now)
	for _, c in byModel do
		local f = c.fighter
		if not f.dead and not (c.resting and f.phase == "idle") and c.model.Parent then
			local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				c.history = c.history or (LagComp.new(rules.p.rewind_cap_ms + 100) :: LagComp.History<CFrame>)
				LagComp.record(c.history :: LagComp.History<CFrame>, now, root.CFrame)
			end
			Combat.update(f, rules, now)
			overTime(c, now)
			if f.dead then
				continue
			end
			if c.statuses and not c.caster then
				Effects.expire(c.statuses, now) -- a caster's own expire in Abilities.update
			end
			local active = f.phase == "active"
			if active and not c.wasActive and c.onActive then
				c.onActive(c, now)
			end
			if active and not c.wasActive and c.player and not c.ranged and Combatants.onSwing then
				Combatants.onSwing(c)
			end
			c.wasActive = active
			if active and not c.ranged then
				swing(c, now)
			end
			mirror(c)
		end
	end
end

-- Damage from the world (Murk, falls, traps): no attacker, no block.
function Combatants.environmentDamage(c: Combatant, amount: number)
	local f = c.fighter
	if f.dead then
		return
	end
	f.health -= amount
	if f.health < 1 and f.lastUpdate < f.undyingUntil then
		f.health = 1
	end
	if f.health <= 0 then
		f.health = 0
		f.dead = true
		kill(c, nil)
	end
end

Combatants.zoneOf = zoneOf

function Combatants.all(): { [Model]: Combatant }
	return byModel
end

return Combatants
