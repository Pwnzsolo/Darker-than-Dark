--!strict
-- The trophy wall (Data/Town/trophies.csv). Pure. A trophy is for one deed in one raid, and only for those who get out
-- alive. It is kept with the player's cosmetics: looks and bragging rights, nothing else.
local Trophies = {}

export type Raid = {
	dungeon: string,
	floor: number, -- where they got out
	kills: { [string]: number },
	value: number, -- gold, of what they carried out
	healthPct: number, -- left when they got out
	season: string?, -- the dungeon was dressed for it
}

local function done(row: any, raid: Raid): boolean
	local deed, ref, count = row.deed, row.ref, row.count
	if deed == "extract" then
		return raid.dungeon == ref
	elseif deed == "floor" then
		return raid.floor == ref
	elseif deed == "kill" then
		return (raid.kills[ref] or 0) >= count
	elseif deed == "loot" then
		return raid.value >= count
	elseif deed == "narrow" then
		return raid.healthPct <= count
	elseif deed == "season" then
		return raid.season == ref
	end
	return false
end

-- The trophies this raid earns that they don't have yet.
function Trophies.earned(rows: { any }, owned: { [string]: boolean }, raid: Raid): { any }
	local out = {}
	for _, row in rows do
		if not owned[row.id] and done(row, raid) then
			table.insert(out, row)
		end
	end
	return out
end

-- Which ones a player has, as one number: bit 0 is the first row. For sending only; saves keep the ids.
function Trophies.mask(rows: { any }, owned: { [string]: boolean }): number
	local mask = 0
	for i, row in rows do
		if owned[row.id] then
			mask += 2 ^ (i - 1)
		end
	end
	return mask
end

function Trophies.has(mask: number, i: number): boolean
	return math.floor(mask / 2 ^ (i - 1)) % 2 == 1
end

return Trophies
