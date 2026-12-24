--!strict
-- Raid server entry point (R1 "First Blood" prototype).
local RunService = game:GetService("RunService")

local Services = script.Parent:WaitForChild("Services")
local Greybox = require(script.Parent:WaitForChild("Greybox"))
local Combatants = require(Services.Combatants)
local RaidPlayers = require(Services.RaidPlayers)
local LootService = require(Services.LootService)
local ExtractionService = require(Services.ExtractionService)
local MonsterService = require(Services.MonsterService)

if workspace:GetAttribute("BuildGreybox") ~= false and not workspace:FindFirstChild("Map") then
	Greybox.build()
end

LootService.start()
ExtractionService.start()
RaidPlayers.start()
MonsterService.start()

local lastExtractionStep = 0
local lastThink = 0
local function step(dt: number)
	local now = time()
	RaidPlayers.step(now * 1000, dt)
	Combatants.step(now * 1000)
	if now - lastExtractionStep >= 0.2 then
		lastExtractionStep = now
		ExtractionService.step(now)
	end
	if now - lastThink >= 0.2 then
		lastThink = now
		MonsterService.think(now)
	end
end

-- Under Server Authority, game logic runs in the fixed simulation step. Without it (older places or
-- AuthorityMode not set yet) fall back to Heartbeat so the prototype still runs.
local bound = pcall(function()
	(RunService :: any):BindToSimulation(step)
end)
if not bound then
	warn("[Lewter] BindToSimulation unavailable; using Heartbeat. Set Workspace.AuthorityMode = Server.")
	RunService.Heartbeat:Connect(step)
end

print(
	"[Lewter] raid server started (simulation: " .. (if bound then "server authority" else "heartbeat") .. ")"
)
