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
local Audio = require(Shared.Audio)
local RaidPlayers = require(script.Parent.RaidPlayers)

type Site = { part: BasePart, point: Extraction.Point, prompt: ProximityPrompt, kind: string }

local ExtractionService = {}
local sites: { Site } = {}
local raidStart = 0
local lastHp: { [any]: number } = {}

local PROMPT = { lift = "Call the lift", rope_climb = "Climb out" }
-- What Extraction.use says no with, for the player.
local WHY: { [string]: string } = {
	["too heavy"] = "You carry too much to climb. Drop something first.",
	climbing = "Someone is on the rope.",
	cooldown = "Not ready yet. Wait a moment.",
	called = "The lift is on its way.",
	boarding = "The lift is here. Stay on the platform.",
}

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
	pp.ObjectText = if kind == "lift" then "Lift" else "Escape rope"
	pp.HoldDuration = 1
	pp.KeyboardKeyCode = Enum.KeyCode.G -- F is for loot; bodies on the platform must not steal the prompt
	pp.GamepadKeyCode = Enum.KeyCode.ButtonY
	pp.RequiresLineOfSight = false
	-- at eye height, or in first person it is out of sight under your own feet; for whoever stands on the platform
	-- client/Reach keeps it in view
	local spot = Instance.new("Attachment")
	spot.Name = "PromptSpot"
	spot.Position = Vector3.new(0, part.Size.Y / 2 + 4.5, 0)
	spot.Parent = part
	pp.Parent = spot
	local site: Site = { part = part, point = point, prompt = pp, kind = kind }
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
			RaidPlayers.notify(player, WHY[why or ""] or "Not yet.")
		elseif kind == "rope_climb" then
			lastHp[rp] = nil -- hurt since the last climb is no reason to fall off this one
		elseif kind == "lift" then
			-- The lift is loud on purpose: everyone hears it coming.
			Audio.play("lift_bell", part)
			for other, them in RaidPlayers.all() do
				if them.dungeon == rp.dungeon then
					RaidPlayers.notify(other, "Somewhere, a lift has been called…")
				end
			end
		end
	end)
	table.insert(sites, site)
	part.Destroying:Connect(function() -- a new dungeon is being built
		local i = table.find(sites, site)
		if i then
			table.remove(sites, i)
		end
	end)
end

local function summary(items: { any }): string
	return string.format("Extracted with %d items worth %d gold.", #items, RaidPlayers.worth(items))
end

-- Height a rope climb reaches, in studs above the zone (the rope part hangs from the ceiling).
-- Ends with the head at the ceiling, not through it.
local CLIMB_STUDS = 6.5

-- Hold the climber on the rope and lift them as the channel runs, so the climb can be seen.
local function holdOnRope(site: Site, now: number)
	local climber = site.point.climber
	local model = climber and climber.combatant and climber.combatant.model
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (model and root) then
		return
	end
	local total = site.point.row.channel_s
	local t = math.clamp(1 - Extraction.remaining(site.point, now) / total, 0, 1)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local stand = if hum then hum.HipHeight + root.Size.Y / 2 else 3 -- feet on the platform at the start
	local base = site.part.Position + Vector3.new(0, site.part.Size.Y / 2 + stand, 0)
	local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if facing.Magnitude < 1e-3 then
		facing = Vector3.zAxis
	end
	-- stand just off the rope, facing it
	local at = base + Vector3.new(0, CLIMB_STUDS * t, 0) - facing.Unit * 1.2
	root.Anchored = true -- or gravity drags them back down the rope between updates
	root.CFrame = CFrame.lookAt(at, at + facing)
	model:SetAttribute("Climbing", true)
	if hum then
		hum.PlatformStand = true
	end
end

local function letGo(model: Model?)
	if not model then
		return
	end
	model:SetAttribute("Climbing", nil)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
	end
end

-- This harm (the darkness) doesn't shake a climber off the rope.
function ExtractionService.excuse(rp: RaidPlayers.RaidPlayer, damage: number)
	local before = lastHp[rp]
	if before then
		lastHp[rp] = before - damage
	end
end

-- Every frame, so the climb is smooth (step runs a few times a second).
function ExtractionService.hold(now: number)
	for _, site in sites do
		if site.kind == "rope_climb" and site.point.climber then
			holdOnRope(site, now)
		end
	end
end

function ExtractionService.step(now: number)
	for _, site in sites do
		local inside = insideOf(site.part)
		local climbing = site.point.climber
		local climbModel = climbing and climbing.combatant and climbing.combatant.model
		if site.kind == "rope_climb" and climbing and not table.find(inside, climbing) then
			table.insert(inside, climbing) -- they're up the rope, above the zone
		end
		local events = Extraction.step(site.point, inside, now)
		for _, ev in events do
			if ev.kind == "extracted" then
				local function out(rp: RaidPlayers.RaidPlayer)
					local items, gold = RaidPlayers.extract(rp, site.kind)
					local text = if items
						then summary(items)
						else "Something went wrong with what you found. You have back what you brought."
					if gold > 0 then
						text ..= string.format(" %d gold went into your purse.", gold)
					end
					if not RaidPlayers.ready(rp) then
						text ..= " Your stash is too full: sell something before the next raid."
					end
					RaidPlayers.notify(rp.player, text)
					print(
						string.format(
							"[Lewter] %s extracted (%d items)",
							rp.player.Name,
							if items then #items else 0
						)
					)
				end
				for _, rp in ev.players or {} do
					task.spawn(out, rp) -- it may wait for a save, and the others on the lift needn't
				end
			elseif ev.kind == "arrived" then
				Audio.play("lift_arrive", site.part)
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
		if site.kind == "rope_climb" and not site.point.climber and climbModel and climbModel.Parent then
			letGo(climbModel) -- knocked off: they fall back down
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
