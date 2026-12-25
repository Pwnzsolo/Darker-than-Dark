--!strict
-- Raid server entry point (R1 "First Blood" prototype).
-- Two loops: `simulate` holds game rules and may only touch what Server Authority allows inside
-- simulation callbacks (Luau state and attributes). `after` does everything else: Humanoid writes,
-- remotes, deaths, monster movement, extraction (which destroys characters).
local RunService = game:GetService("RunService")

local Services = script.Parent:WaitForChild("Services")
local Greybox = require(script.Parent:WaitForChild("Greybox"))
local TownSquare = require(script.Parent:WaitForChild("TownSquare"))
local Combatants = require(Services.Combatants)
local AbilityService = require(Services.AbilityService)
local RaidPlayers = require(Services.RaidPlayers)
local LootService = require(Services.LootService)
local ExtractionService = require(Services.ExtractionService)
local MonsterService = require(Services.MonsterService)
local FloorService = require(Services.FloorService)
local InventoryService = require(Services.InventoryService)
local ProjectileService = require(Services.ProjectileService)

if workspace:GetAttribute("BuildGreybox") ~= false and not workspace:FindFirstChild("Map") then
	Greybox.build()
end

TownSquare.build()
TownSquare.onEnterRaid = RaidPlayers.enterRaid
TownSquare.onStall = RaidPlayers.stall

LootService.start()
ExtractionService.start()
AbilityService.start()
FloorService.start()
RaidPlayers.start()
MonsterService.start()
InventoryService.start()

local function simulate(dt: number)
	local now = time()
	RaidPlayers.step(now * 1000, dt)
	AbilityService.step(now * 1000)
	Combatants.step(now * 1000)
end

local lastExtractionStep = 0
local lastThink = 0
local lastAfter = time()
local function after()
	local now = time()
	ProjectileService.step(now * 1000, now - lastAfter)
	AbilityService.post(now * 1000, now - lastAfter)
	lastAfter = now
	Combatants.post()
	RaidPlayers.post()
	ExtractionService.hold(now)
	if now - lastExtractionStep >= 0.2 then
		lastExtractionStep = now
		ExtractionService.step(now)
		FloorService.step()
	end
	if now - lastThink >= 0.2 then
		lastThink = now
		MonsterService.think(now)
	end
end

-- Under Server Authority, rules run in the fixed simulation step. Without it, fall back to Heartbeat.
local bound = pcall(function()
	(RunService :: any):BindToSimulation(simulate)
end)
if bound then
	RunService.PostSimulation:Connect(after)
else
	warn("[Lewter] BindToSimulation unavailable; using Heartbeat. Set Workspace.AuthorityMode = Server.")
	RunService.Heartbeat:Connect(function(dt)
		simulate(dt)
		after()
	end)
end

print(
	"[Lewter] raid server started (simulation: " .. (if bound then "server authority" else "heartbeat") .. ")"
)
