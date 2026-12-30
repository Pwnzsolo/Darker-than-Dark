-- Run all pure-Luau tests:  lune run tests/run
-- Or one share of them, to run the shares side by side:  lune run tests/run 1/4  (then 2/4, 3/4, 4/4)
local process = require("@lune/process")
local T = require("./TestKit")

local SPECS = {
	"Rng",
	"Layout",
	"Loot",
	"RaidLedger",
	"Profile",
	"Combat",
	"Dodge",
	"Impact",
	"Zone",
	"Abilities",
	"Progression",
	"RateLimit",
	"HubModel",
	"Inventory",
	"Belt",
	"Extraction",
	"Hollowed",
	"Bonewright",
	"Servant",
	"Pressure",
	"Lampwraith",
	"Elites",
	"Creature",
	"LootBalance",
	"Effects",
	"Abbess",
	"Boss",
	"BossHazard",
	"Darkness",
	"RaidTimeline",
	"Keybinds",
	"Ancestry",
	"Town",
	"Party",
	"Matchmaker",
	"Dungeons",
	"Trophies",
	"Unlocks",
	"Door",
	"Perils",
	"Souls",
	"TownModel",
	"Carry",
	"Saves",
	"Contracts",
	"QuestModel",
	"Trade",
	"LagComp",
	"Projectile",
	"ShadowBudget",
	"Slumber",
	"Cue",
	"TouchUi",
	"FirstPerson",
	"Gait",
}

local share, shares = string.match(process.args[1] or "1/1", "^(%d+)/(%d+)$")
local n, of = tonumber(share), tonumber(shares)
assert(n and of and n >= 1 and n <= of, "usage: lune run tests/run [share/shares], for example 1/4")
for i, name in SPECS do
	if (i - 1) % of == n - 1 then
		require("./specs/" .. name .. ".spec")(T)
	end
end

process.exit(if T.run() == 0 then 0 else 1)
