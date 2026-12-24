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
	-- input edge tracking (players) or AI intents
	attackHeldSince: number?,
	wantBlock: boolean, -- block button state last step; a new block needs a fresh press
	swingDir: string,
	checkedWall: boolean,
	onDeath: ((Combatant, Combatant?) -> ())?,
	history: LagComp.History<CFrame>?, -- recent root positions, for rewinding
	onHit: ((Combatant, Combatant, string) -> ())?, -- (self, target, result kind) after a landed blow
	ranged: boolean?, -- attacks are projectiles (ProjectileService); no melee sweep in the active phase
	onActive: ((Combatant, number) -> ())?, -- (self, now ms) once when an attack turns active
	dodge: any?, -- Core/Dodge state (players): hits pass through during a roll's safe part
	wasActive: boolean?,
	dodgedBy: { attack: any, targets: { [Combatant]: boolean } }?, -- who already rolled through this attack
}

local Combatants = {}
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

-- Intents (from input or AI) --------------------------------------------------------------------

function Combatants.pressAttack(c: Combatant, now: number)
	if c.attackHeldSince == nil then
		c.attackHeldSince = now
	end
end

-- Released: a tap is a light attack, a hold of heavy_hold_ms or more is a heavy.
function Combatants.releaseAttack(c: Combatant, now: number)
	local since = c.attackHeldSince
	c.attackHeldSince = nil
	if since == nil then
		return
	end
	local heavy = now - since >= rules.p.heavy_hold_ms
	local id = c.weaponFamily .. (if heavy then "_heavy" else "_light")
	if not rules.attacks[id] then
		id = "sword" .. (if heavy then "_heavy" else "_light")
	end
	if Combat.startAttack(c.fighter, rules, id, now) then
		c.swingDir = if heavy then "overhead" elseif c.swingDir == "left" then "right" else "left"
		c.checkedWall = false
		local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Noise.emit(root.Position, Db.ai.swing_noise_m, c.model)
		end
	end
end

-- Start a specific attack (monsters).
function Combatants.attackWith(c: Combatant, attackId: string, dir: string, now: number): boolean
	local ok = Combat.startAttack(c.fighter, rules, attackId, now)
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
}
local heldHits: { HeldHit } = {}

local function judge(
	c: Combatant,
	target: Combatant,
	zone: string,
	direction: string,
	damage: number,
	now: number,
	held: any?
)
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and tRoot) then
		return
	end
	local result = Combat.resolveHit(rules, c.fighter, target.fighter, {
		weaponDamage = damage,
		zone = zone,
		direction = direction,
		inFront = inFront(tRoot, root),
		now = now,
		held = held,
	})
	Combatants.report(c, target, result)
end

-- Feedback, noise, death and hooks for a resolved hit (melee here, projectiles in ProjectileService).
function Combatants.report(c: Combatant, target: Combatant, result: Combat.HitResult)
	if result.kind == "ignored" then
		return
	end
	-- a stagger cuts a roll short (Core/Dodge)
	if target.dodge and (result.kind == "hit" or result.kind == "guard_broken") then
		Dodge.stop(target.dodge, target.fighter.lastUpdate)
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
		local sameMonsters = c.player == nil and target.player == nil
		local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if target ~= c and not target.fighter.dead and not sameMonsters and tRoot then
			-- where the attacker saw this target: shift its body by (then * now^-1)
			local shift = CFrame.identity
			if rewind > 0 and target.history then
				local past = LagComp.sample(target.history, now - rewind, lerpCFrame)
				if past then
					shift = past * tRoot.CFrame:Inverse()
				end
			end
			for _, part in target.model:GetChildren() do
				if part:IsA("BasePart") then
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
	for target in best do
		local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart
		if workspace:Raycast(from, tRoot.Position - from, losRay) then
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
				table.insert(pendingFeedback, { "dodged", 0, target.model, c.model })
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
				})
				-- contact sound and spark now; the result (damage, block, parry) when judged
				table.insert(pendingFeedback, { "contact", 0, target.model, c.model })
			end
		else
			judge(c, target, zone, c.swingDir, c.weaponDamage, now, nil)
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
				judge(h.attacker, h.target, h.zone, h.direction, h.damage, now, h.attack)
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
	m:SetAttribute("Health", math.floor(f.health * 10 + 0.5) / 10)
	m:SetAttribute("Stamina", math.floor(f.stamina))
	m:SetAttribute("CombatPhase", f.phase)
	m:SetAttribute("AttackKind", if f.attack then f.attack.kind else nil)
	m:SetAttribute("SwingDir", c.swingDir)
	m:SetAttribute("Blocking", f.blocking)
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
			k.c.onDeath(k.c, k.by)
		end
	end
end

-- One server step. `now` in ms.
function Combatants.step(now: number)
	judgeHeld(now)
	for _, c in byModel do
		local f = c.fighter
		if not f.dead and c.model.Parent then
			local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				c.history = c.history or (LagComp.new(rules.p.rewind_cap_ms + 100) :: LagComp.History<CFrame>)
				LagComp.record(c.history :: LagComp.History<CFrame>, now, root.CFrame)
			end
			Combat.update(f, rules, now)
			local active = f.phase == "active"
			if active and not c.wasActive and c.onActive then
				c.onActive(c, now)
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
