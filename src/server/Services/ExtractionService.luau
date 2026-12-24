--!strict
-- Physical extraction points. Map setup: tag a Part "Extraction" with attributes
--   Kind ("lift" | "rope_climb"), OpensAt (seconds into the raid, optional).
-- The part's box is the zone: players standing inside it when the lift leaves get out.
-- Clients read the part's attributes State and Remaining for the HUD.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Extraction = require(Shared.Core.Extraction)
local Db = require(Shared.Data.Db)
local Sounds = require(Shared.Sounds)

local function sound(parent: Instance, s: any, maxDistance: number)
	local snd = Instance.new("Sound")
	snd.SoundId = s.id
	snd.Volume = s.volume
	snd.RollOffMaxDistance = maxDistance
	snd.Parent = parent
	snd:Play()
	snd.Ended:Connect(function()
		snd:Destroy()
	end)
end
local RaidPlayers = require(script.Parent.RaidPlayers)

type Site = { part: BasePart, point: Extraction.Point, prompt: ProximityPrompt }

local ExtractionService = {}
local sites: { Site } = {}
local raidStart = 0
local lastHp: { [any]: number } = {}

local PROMPT = { lift = "Call the lift", rope_climb = "Climb" }

local function insideOf(part: BasePart): { RaidPlayers.RaidPlayer }
	local out = {}
	local half = part.Size / 2
	for _, rp in RaidPlayers.all() do
		local c = rp.combatant
		local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rp.state == "alive" and root then
			-- Footprint check with generous height: anyone standing on (or jumping above) the platform.
			local p = part.CFrame:PointToObjectSpace(root.Position)
			if
				math.abs(p.X) <= half.X + 0.5
				and p.Y >= -half.Y - 2
				and p.Y <= half.Y + 10
				and math.abs(p.Z) <= half.Z + 0.5
			then
				table.insert(out, rp)
			end
		end
	end
	return out
end

local function add(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local kind = (part:GetAttribute("Kind") :: string?) or "lift"
	local row = Db.extractions[kind]
	if not row then
		warn("[Lewter] unknown extraction kind", kind)
		return
	end
	local point = Extraction.new(row, raidStart + ((part:GetAttribute("OpensAt") :: number?) or 0))
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = PROMPT[kind] or "Use"
	pp.ObjectText = if kind == "lift" then "Lift" else "Rope"
	pp.HoldDuration = 1
	pp.KeyboardKeyCode = Enum.KeyCode.F -- E is for loot; bodies on the platform must not steal the prompt
	pp.GamepadKeyCode = Enum.KeyCode.ButtonY
	pp.RequiresLineOfSight = false
	pp.Parent = part
	local site: Site = { part = part, point = point, prompt = pp }
	pp.Triggered:Connect(function(player)
		local rp = RaidPlayers.get(player)
		if not rp or rp.state ~= "alive" then
			return
		end
		if not table.find(insideOf(part), rp) then
			local root = rp.combatant and rp.combatant.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if game:GetService("RunService"):IsStudio() then
				print(
					"[Lewter] not on platform:",
					if root then part.CFrame:PointToObjectSpace(root.Position) else "no root",
					part.Size
				)
			end
			RaidPlayers.notify(player, "Stand on the platform first.")
			return
		end
		local carry = if rp.combatant then (rp.combatant.model:GetAttribute("CarryKg") :: number?) or 0 else 0
		local ok, why = Extraction.use(point, rp, carry, time())
		if not ok then
			RaidPlayers.notify(player, "Can't: " .. tostring(why))
		elseif kind == "lift" then
			-- The lift is loud on purpose: everyone hears it coming.
			sound(part, Sounds.liftBell, 400)
			for other in RaidPlayers.all() do
				RaidPlayers.notify(other, "Somewhere, a lift has been called…")
			end
		end
	end)
	table.insert(sites, site)
end

local function summary(items: { any }): string
	local value, count = 0, 0
	for _, it in items do
		local t = Db.items.templates[it.templateId]
		local r = Db.rarities[it.rarity]
		value += (t and t.base_value or 0) * it.quantity * (if r then r.value_mult else 1)
		count += 1
	end
	return string.format("Extracted with %d items worth %d gold.", count, math.floor(value))
end

function ExtractionService.step(now: number)
	for _, site in sites do
		local inside = insideOf(site.part)
		local events = Extraction.step(site.point, inside, now)
		for _, ev in events do
			if ev.kind == "extracted" then
				for _, rp in ev.players or {} do
					local items = RaidPlayers.extract(rp)
					RaidPlayers.notify(rp.player, summary(items))
					print(string.format("[Lewter] %s extracted (%d items)", rp.player.Name, #items))
				end
			elseif ev.kind == "arrived" then
				sound(site.part, Sounds.liftChains, 150)
				for _, rp in inside do
					RaidPlayers.notify(rp.player, "The lift is here. Stay on the platform.")
				end
			end
		end
		-- Interrupt climbers who were hurt since last step.
		local climber = site.point.climber
		if climber and climber.combatant then
			local hp = climber.combatant.fighter.health
			local before = lastHp[climber]
			if before and hp < before then
				Extraction.interrupt(site.point, climber)
				RaidPlayers.notify(climber.player, "You were knocked off the rope.")
			end
			lastHp[climber] = hp
		end
		site.part:SetAttribute("State", site.point.state)
		site.part:SetAttribute("Remaining", math.ceil(Extraction.remaining(site.point, now)))
		site.prompt.Enabled = site.point.state == "idle" and now >= site.point.opensAt
	end
end

function ExtractionService.start()
	raidStart = time()
	for _, p in CollectionService:GetTagged("Extraction") do
		add(p)
	end
	CollectionService:GetInstanceAddedSignal("Extraction"):Connect(add)
end

return ExtractionService
