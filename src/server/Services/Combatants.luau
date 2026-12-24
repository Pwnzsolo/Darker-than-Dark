--!strict
-- Every model that can fight (players now, monsters later) and the server-side combat step.
-- Decisions happen only here, on the server. Clients see results through character attributes:
--   Health, Stamina, CombatPhase ("idle"|"windup"|"active"|"recovery"|"stagger"), AttackKind, Blocking.
-- Lag compensation (rewinding targets) is not in this first pass; see SPEC_M1 §5 and TASK_TRACKER.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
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
}

local Combatants = {}
local byModel: { [Model]: Combatant } = {}
-- Work that is not allowed inside simulation callbacks (Humanoid.Health, remotes, death handling)
-- is queued during the step and done in Combatants.post(), which runs after the simulation.
local pendingKills: { { c: Combatant, by: Combatant? } } = {}
local pendingFeedback: { { any } } = {}
local feedback = Net.get("CombatFeedback")

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude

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

local ZONE_RANK = { torso = 3, head = 2, limb = 1 }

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

local function kill(c: Combatant, by: Combatant?)
	table.insert(pendingKills, { c = c, by = by })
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
	overlap.FilterDescendantsInstances = { c.model }
	local box = root.CFrame * CFrame.new(0, 0.5, -c.reachStuds / 2)
	local parts = workspace:GetPartBoundsInBox(box, Vector3.new(4.5, 6, c.reachStuds), overlap)
	local best: { [Combatant]: string } = {}
	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		local target = model and byModel[model :: Model]
		local sameMonsters = target and c.player == nil and target.player == nil
		if target and target ~= c and not target.fighter.dead and not sameMonsters then
			local z = zoneOf(part)
			local cur = best[target]
			if cur == nil or ZONE_RANK[z] > ZONE_RANK[cur] or (z == "head" and not horizontal) then
				best[target] = z
			end
		end
	end
	for target, zone in best do
		local tRoot = target.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tRoot then
			local result = Combat.resolveHit(rules, c.fighter, target.fighter, {
				weaponDamage = c.weaponDamage,
				zone = zone,
				direction = c.swingDir,
				inFront = inFront(tRoot, root),
				now = now,
			})
			if result.kind ~= "ignored" then
				table.insert(pendingFeedback, { result.kind, result.damage, target.model })
				Noise.emit(tRoot.Position, Db.ai.hit_noise_m, c.model)
				if result.kind == "killed" then
					kill(target, c)
				end
			end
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
		feedback:FireAllClients(fb[1], fb[2], fb[3])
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
	for _, c in byModel do
		local f = c.fighter
		if not f.dead and c.model.Parent then
			Combat.update(f, rules, now)
			if f.phase == "active" then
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

function Combatants.all(): { [Model]: Combatant }
	return byModel
end

return Combatants
