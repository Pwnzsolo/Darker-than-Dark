--!strict
-- Moving between the raid's floors (K-27). Walk to the bottom of a stairwell (tag "StairsDown") to come out at one
-- of the next floor's entrances; a rope climbed on a lower floor leads back up to the top of those stairs
-- (ExtractionService). The player attribute Floor says where someone is; the client fades and relights by it
-- (client/Ambience). A floor's monsters wake when its first visitor arrives.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local RaidPlayers = require(script.Parent.RaidPlayers)
local MonsterService = require(script.Parent.MonsterService)

local FloorService = {}

local FADE_S = 0.35 -- the client's screen is dark by then
local moving: { [RaidPlayers.RaidPlayer]: boolean } = {}

local function spot(tag: string, layer: number): BasePart?
	local found: { BasePart } = {}
	for _, p in CollectionService:GetTagged(tag) do
		if p:IsA("BasePart") and p:GetAttribute("Layer") == layer then
			table.insert(found, p)
		end
	end
	return if #found > 0 then found[math.random(#found)] else nil
end

-- Take a living player to `layer`: down comes out at an entrance, up at the top of the stairs.
function FloorService.travel(rp: RaidPlayers.RaidPlayer, layer: number, up: boolean?): boolean
	local to = spot(if up then "StairTop" else "Arrival", layer)
	local c = rp.combatant
	if not to or not c or moving[rp] then
		return false
	end
	moving[rp] = true
	MonsterService.wake(layer)
	rp.player:SetAttribute("Floor", layer)
	task.spawn(function()
		pcall(function()
			rp.player:RequestStreamAroundAsync(to.Position, 3)
		end)
		task.wait(FADE_S)
		-- they may have died or left meanwhile
		if rp.combatant == c and rp.state == "alive" and c.model.Parent then
			c.model:SetAttribute("ArrivedAt", time()) -- monsters give a fresh arrival a moment
			c.model:PivotTo(CFrame.new(to.Position + Vector3.new(math.random(-3, 3), 3, 0)))
		end
		moving[rp] = nil
	end)
	return true
end

function FloorService.step()
	for _, zone in CollectionService:GetTagged("StairsDown") do
		if zone:IsA("BasePart") then
			local half = zone.Size / 2
			for _, rp in RaidPlayers.all() do
				local c = rp.combatant
				local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
				if rp.state == "alive" and root and not moving[rp] then
					local p = zone.CFrame:PointToObjectSpace(root.Position)
					if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
						FloorService.travel(rp, (zone:GetAttribute("Layer") :: number) + 1)
					end
				end
			end
		end
	end
end

function FloorService.start()
	RaidPlayers.onEnter = function(rp)
		moving[rp] = nil
		rp.player:SetAttribute("Floor", 1)
		if Config.Layer > 1 then -- testing a lower floor
			task.delay(1, FloorService.travel, rp, Config.Layer, false)
		end
	end
end

return FloorService
