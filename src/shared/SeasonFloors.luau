--!strict
-- Floors dressed up for a season (Data/World/seasons.csv): the same rooms and rules in other colours, with other
-- company. The server sets the workspace attribute Season when it builds the mansion, and clients read it for the light
-- and the floor's name. Another season is another entry here, a row in seasons.csv and, if it needs them, decorations in
-- server/Seasonal.
local Floors = require(script.Parent:WaitForChild("Floors"))

local SeasonFloors = {}

local C = Color3.fromRGB

local CHANGES: { [string]: { [number]: { [string]: any } } } = {
	halloween = {
		[1] = {
			name = "The Haunted Mansion",
			wall = C(92, 78, 140),
			panel = C(74, 50, 66),
			trim = C(238, 138, 56),
			ceiling = C(40, 32, 60),
			carpet = C(104, 44, 128),
			banner = C(232, 120, 40),
			ambient = C(92, 88, 126),
			haze = C(104, 124, 150),
			-- cold spirit fire and sickly green instead of warm candles; the pumpkins bring the orange
			themes = { ember = "ghostfire", candle = "ghostfire", bloodfire = "witchlight" },
			-- a house full of ghosts
			packs = { en_lampwraith = 75, en_hollowed = 60, en_thrall = 35, en_bonewright = 15 },
		},
	},
}

local made: { [string]: Floors.Floor } = {}

function SeasonFloors.get(layer: number, season: any): Floors.Floor
	local changes = CHANGES[season] and CHANGES[season][layer]
	if not changes then
		return Floors[layer]
	end
	local key = season .. layer
	if not made[key] then
		local floor: any = table.clone(Floors[layer])
		for k, v in changes do
			floor[k] = v
		end
		made[key] = floor
	end
	return made[key]
end

-- What the floor looks like now, for whoever is on it.
function SeasonFloors.now(layer: number): Floors.Floor
	return SeasonFloors.get(layer, workspace:GetAttribute("Season"))
end

return SeasonFloors
