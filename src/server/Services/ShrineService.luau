--!strict
-- Shrines at work (shrines.csv, Core/Perils places them, ShrineModels builds them). Hold F before one:
--   * Mending heals over a few seconds and ends burning and poison.
--   * Wind, Ward and Embers bless: faster feet, a shield, or blows that set enemies alight. One blessing at a time.
--   * Return stands a fallen teammate up again, if you carry their soul (SoulService). It takes long and is loud.
-- A shrine has a few uses for everyone together, one for each player. Being hurt breaks the prayer.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Effects = require(Shared.Core.Effects)
local Perils = require(Shared.Core.Perils)
local Db = require(Shared.Data.Db)
local Sounds = require(Shared.Sounds)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local RaidPlayers = require(script.Parent.RaidPlayers)
local SoulService = require(script.Parent.SoulService)

type Site = {
	model: Model,
	spot: BasePart,
	shrine: Perils.Shrine,
	layer: number,
	left: number,
	used: { [number]: boolean }, -- by user id
	prompt: ProximityPrompt,
}
type Blessing = { kind: string, until_: number } -- ms

local ShrineService = {}
local REACH = 11 -- studs from the middle of the shrine
local BLESSING = "blessing" -- what the effects are named after: a new one takes the old one's place
local AFFLICTIONS = { "burn_per_s", "poison_per_s", "bleed_per_s" }

local byId: { [string]: Perils.Shrine } = {}
for _, s in Db.shrines do
	byId[s.id] = s
end
local blessed: { [Combatants.Combatant]: Blessing } = {}

local function sound(at: Instance, s: any, speed: number, volume: number, studs: number)
	local snd = Instance.new("Sound")
	snd.SoundId, snd.Volume, snd.PlaybackSpeed = s.id, volume, speed
	snd.RollOffMaxDistance = studs
	snd.Parent = at
	snd:Play()
	task.delay(8, function()
		snd:Destroy()
	end)
end

-- Someone alive and near enough, with their character.
local function visitor(player: Player, site: Site): (Combatants.Combatant?, BasePart?)
	local rp = RaidPlayers.get(player)
	local c = rp and rp.combatant
	local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (rp and c and root) or rp.state ~= "alive" or c.fighter.dead then
		return nil, nil
	elseif (root.Position - site.spot.Position).Magnitude > REACH + 3 then
		return nil, nil
	end
	return c, root
end

-- Gifts -------------------------------------------------------------------------------------------

local function endBlessing(c: Combatants.Combatant)
	if c.statuses then
		Effects.drop(c.statuses, BLESSING)
	end
	c.onHit = nil
	blessed[c] = nil
	if c.model.Parent then
		c.model:SetAttribute("Blessing", nil)
		c.model:SetAttribute("BlessingUntil", nil)
	end
end

local function bless(c: Combatants.Combatant, s: Perils.Shrine, now: number)
	if blessed[c] then
		endBlessing(c)
	end
	local f, list = c.fighter, c.statuses
	if s.kind == "swift" and list then
		Effects.give(list, BLESSING, "move_speed_pct", s.value, s.seconds, now)
	elseif s.kind == "ward" then
		-- the stronger shield stays
		local have = if now < f.shieldUntil then f.shield else 0
		f.shield = math.max(have, s.value)
		f.shieldUntil = math.max(f.shieldUntil, now + s.seconds * 1000)
	elseif s.kind == "embers" then
		c.onHit = function(self: Combatants.Combatant, target: Combatants.Combatant, kind: string)
			local mates = self.fighter.team ~= nil and self.fighter.team == target.fighter.team
			if kind == "hit" and not mates and target.statuses then
				Effects.give(
					target.statuses,
					BLESSING,
					"burn_per_s",
					s.value,
					s.burn_s,
					target.fighter.lastUpdate
				)
				target.burnedBy = self
			end
		end
	end
	blessed[c] = { kind = s.kind, until_ = now + s.seconds * 1000 }
	-- client/PerilFx draws it and counts down
	c.model:SetAttribute("Blessing", s.kind)
	c.model:SetAttribute("BlessingUntil", workspace:GetServerTimeNow() + s.seconds)
end

local function mend(c: Combatants.Combatant, s: Perils.Shrine, now: number)
	local list = c.statuses
	if list then
		for _, stat in AFFLICTIONS do
			Effects.cure(list, stat)
		end
		c.burn = nil
		local perSecond = c.fighter.maxHealth * s.value / 100 / s.seconds
		Effects.give(list, s.id, "health_per_s", perSecond, s.seconds, now)
	end
end

local function afflicted(c: Combatants.Combatant, now: number): boolean
	for _, stat in AFFLICTIONS do
		if Effects.has(c.statuses or {}, stat, now) then
			return true
		end
	end
	return false
end

-- Using one ---------------------------------------------------------------------------------------

-- Why this player can't use it now, or nil.
local function refusal(site: Site, player: Player, c: Combatants.Combatant): string?
	local s = site.shrine
	if site.left <= 0 then
		return "This shrine has gone quiet."
	elseif s.kind == "return" then
		return if SoulService.next(player)
			then nil
			else "Carry a fallen teammate's soul here to bring them back."
	elseif site.used[player.UserId] then
		return "This shrine has nothing more for you."
	elseif
		s.kind == "heal"
		and c.fighter.health >= c.fighter.maxHealth
		and not afflicted(c, time() * 1000)
	then
		return "You're not hurt."
	end
	return nil
end

local function goQuiet(site: Site)
	site.prompt.Enabled = false
	for _, d in site.model:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d.Enabled = false
		elseif d:IsA("Light") then
			TweenService:Create(d, TweenInfo.new(1.5), { Brightness = 0 }):Play()
		elseif d:IsA("BasePart") and d.Name == "Glow" and d.Transparency < 1 then
			d.Material = Enum.Material.SmoothPlastic
			TweenService:Create(d, TweenInfo.new(1.5), { Color = Color3.fromRGB(62, 58, 74) }):Play()
		end
	end
end

local function grant(site: Site, player: Player, c: Combatants.Combatant, root: BasePart)
	local s, now = site.shrine, time() * 1000
	if s.kind == "return" then
		local fallen = SoulService.next(player)
		-- beside the shrine, on the side of whoever called them, and facing them
		local flat = Vector3.new(1, 0, 1)
		local out = (root.Position - site.spot.Position) * flat
		local way = CFrame.Angles(0, math.rad(50), 0)
			* (if out.Magnitude > 0.5 then out.Unit else Vector3.zAxis)
		local at = Vector3.new(site.spot.Position.X, root.Position.Y, site.spot.Position.Z) + way * 6.5
		local facing = Vector3.new(root.Position.X, at.Y, root.Position.Z)
		local stand = if (facing - at).Magnitude > 0.5 then CFrame.lookAt(at, facing) else CFrame.new(at)
		if not (fallen and SoulService.raise(fallen, stand, site.layer, s.value / 100)) then
			return
		end
		sound(site.spot, Sounds.liftBell, 1.4, 1, 200)
	elseif s.kind == "heal" then
		mend(c, s, now)
	else
		bless(c, s, now)
		RaidPlayers.notify(player, `The {s.name} blesses you.`)
	end
	sound(site.spot, Sounds.parry, 0.55, 0.6, 70)
	site.used[player.UserId] = true
	site.left -= 1
	if site.left <= 0 then
		goQuiet(site)
	end
end

local function add(inst: Instance)
	local s = byId[(inst:GetAttribute("Shrine") :: string?) or ""]
	local spot = if inst:IsA("Model") then inst.PrimaryPart else nil
	if not (inst:IsA("Model") and spot and s) then
		return
	end
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText, pp.ObjectText = s.action, s.name
	pp.KeyboardKeyCode, pp.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.ButtonX
	pp.HoldDuration = s.channel_s
	pp.MaxActivationDistance = REACH
	pp.RequiresLineOfSight = false
	pp.Parent = spot
	local site: Site = {
		model = inst,
		spot = spot,
		shrine = s,
		layer = (inst:GetAttribute("Layer") :: number?) or 1,
		left = s.uses,
		used = {},
		prompt = pp,
	}
	-- The prompt's timer runs on the player's own device: the server times the hold as well, and breaks it off when
	-- they are hurt. Taking the prompt away for a moment is how a hold ends early.
	local praying: { [Player]: { since: number, health: number, broken: boolean } } = {}
	local function breakOff()
		pp.Enabled = false
		task.delay(0.4, function()
			pp.Enabled = site.left > 0
		end)
	end
	pp.PromptButtonHoldBegan:Connect(function(player)
		local c = visitor(player, site)
		if not c then
			return
		end
		local why = refusal(site, player, c)
		if why then
			RaidPlayers.notify(player, why)
			if next(praying) == nil then -- or somebody else's prayer would end too
				breakOff()
			end
			return
		end
		local prayer = { since = time(), health = c.fighter.health, broken = false }
		praying[player] = prayer
		if s.noise_m <= 0 then
			return
		end
		local nextNoise = 0
		while praying[player] == prayer and time() - prayer.since < s.channel_s + 1 do
			local still = visitor(player, site)
			if still ~= c or c.fighter.health < prayer.health then
				prayer.broken = true
				RaidPlayers.notify(player, "The shrine lets go.")
				breakOff()
				return
			end
			prayer.health = c.fighter.health
			if time() >= nextNoise then
				nextNoise = time() + 1.6
				Noise.emit(site.spot.Position, s.noise_m, c.model)
				sound(site.spot, Sounds.liftChains, 1.5, 0.5, 160)
			end
			task.wait(0.1)
		end
	end)
	pp.PromptButtonHoldEnded:Connect(function(player)
		task.defer(function() -- Triggered comes at the same moment and still needs it
			praying[player] = nil
		end)
	end)
	pp.Triggered:Connect(function(player)
		local prayer = praying[player]
		praying[player] = nil
		if not prayer or prayer.broken or time() - prayer.since < s.channel_s - 0.4 then
			return
		end
		local c, root = visitor(player, site)
		if c and root and c.fighter.health >= prayer.health then
			local why = refusal(site, player, c)
			if why then
				RaidPlayers.notify(player, why)
			else
				grant(site, player, c, root)
			end
		elseif c then
			RaidPlayers.notify(player, "Interrupted.")
		end
	end)
end

-- Blessings that ran out, or whose bearer is gone.
function ShrineService.step(now: number)
	for c, b in table.clone(blessed) do
		local spent = b.kind == "ward" and c.fighter.shield <= 0
		if now * 1000 >= b.until_ or spent or c.fighter.dead or not c.model.Parent then
			endBlessing(c)
		end
	end
end

function ShrineService.start()
	for _, inst in CollectionService:GetTagged("Shrine") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("Shrine"):Connect(add)
	Players.PlayerRemoving:Connect(function(player)
		for c in table.clone(blessed) do
			if c.player == player then
				blessed[c] = nil
			end
		end
	end)
end

return ShrineService
