--!strict
-- R0 smoke test: the client can read shared modules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rarities = require(
	ReplicatedStorage:WaitForChild("Shared")
		:WaitForChild("Data")
		:WaitForChild("Generated")
		:WaitForChild("Items")
		:WaitForChild("Rarities")
)
print(string.format("[Lewter] client boot OK: %d rarity tiers", #Rarities))
