--!strict
-- Raid server entry point (R1 "First Blood" prototype).
-- Two loops: `simulate` holds game rules and may only touch what Server Authority allows inside
-- simulation callbacks (Luau state and attributes). `after` does everything else: Humanoid writes,
-- remotes, deaths, monster movement, extraction (which destroys characters).
local RunService = game:GetService("RunService")

local Services = script.Parent:WaitForChild("Services")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared.Net)
local Db = require(Shared.Data.Db)
local Greybox = require(script.Parent:WaitForChild("Greybox"))
local TownSquare = require(script.Parent:WaitForChild("TownSquare"))
local Combatants = require(Services.Combatants)
local AbilityService = require(Services.AbilityService)
local RaidPlayers = require(Services.RaidPlayers)
local LootService = require(Services.LootService)
local ExtractionService = require(Services.ExtractionService)
local DarknessService = require(Services.DarknessService)
local BossService = require(Services.BossService)
local MonsterService = require(Services.MonsterService)
local ServantService = require(Services.ServantService)
local FloorService = require(Services.FloorService)
local InventoryService = require(Services.InventoryService)
local ProjectileService = require(Services.ProjectileService)
local DoorService = require(Services.DoorService)
local LightService = require(Services.LightService)
local MatchService = require(Services.MatchService)
local TownService = require(Services.TownService)
local ChestService = require(Services.ChestService)
local SoulService = require(Services.SoulService)
local ShrineService = require(Services.ShrineService)
local TradeService = require(Services.TradeService)
local EmoteService = require(Services.EmoteService)

Greybox.light()
if workspace:GetAttribute("BuildGreybox") ~= false and not workspace:FindFirstChild("Map") then
	for _, dungeon in Db.dungeonRows do
		Greybox.build(dungeon)
	end
end

TownSquare.build()
TownSquare.onEnterRaid = MatchService.gate
TownSquare.onStall = function(player, id)
	if id == "party" then
		MatchService.openBoard(player)
	else
		TownService.open(player, id)
	end
end
MatchService.onNewDungeon = function(dungeon)
	DarknessService.reset(dungeon)
	MonsterService.reset(dungeon)
	ServantService.reset(dungeon)
	LootService.reset(dungeon)
	Greybox.build(dungeon, true)
end

LootService.start()
ChestService.start()
SoulService.start()
ShrineService.start()
DoorService.start()
LightService.start()
ExtractionService.start()
AbilityService.start()
FloorService.start()
RaidPlayers.start()
MonsterService.start()
ServantService.start()
InventoryService.start()
MatchService.start()
TownService.start()
TradeService.start()
EmoteService.start()

-- a tap on a touch screen, straight on a door or a lamp
Net.get("Tapped").OnServerEvent:Connect(function(player, inst)
	if typeof(inst) == "Instance" and not DoorService.tapped(player, inst) then
		LightService.tapped(player, inst)
	end
end)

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
	ChestService.step(now)
	BossService.step(now)
	if now - lastExtractionStep >= 0.2 then
		lastExtractionStep = now
		ExtractionService.step(now)
		FloorService.step()
		DarknessService.step(now)
		SoulService.step(now)
		ShrineService.step(now)
	end
	if now - lastThink >= 0.2 then
		lastThink = now
		MonsterService.think(now)
		ServantService.think(now)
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
