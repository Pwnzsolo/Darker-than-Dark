--!strict
-- Which classes a player may play (Data/Classes/unlocks.csv, D-060). Pure. A few are open from the start, the others are
-- earned by a deed. Once earned a class stays open (Profile.unlocked), also when the deed changes later.
local Unlocks = {}

export type Row = { class: string, deed: string, ref: any, count: number, how: string }
export type Raid = { kills: { [string]: number }, value: number } -- of someone who got out; value in gold

local function done(row: Row, profile: any, raid: Raid?): boolean
	local ref = row.ref
	if row.deed == "level" then
		for id, c in profile.classes do
			if (ref == "" or ref == id) and c.level >= row.count then
				return true
			end
		end
	elseif row.deed == "quests" then
		return (profile.contracts.steps[ref] or 0) >= row.count
	elseif raid and row.deed == "kill" then
		return (raid.kills[ref] or 0) >= row.count
	elseif raid and row.deed == "loot" then
		return raid.value >= row.count
	end
	return false
end

function Unlocks.isOpen(rows: { Row }, unlocked: { [string]: boolean }, classId: string): boolean
	if unlocked[classId] then
		return true
	end
	for _, row in rows do
		if row.class == classId then
			return row.deed == "start"
		end
	end
	return true -- a class nobody wrote a deed for
end

-- The classes that open now, in the order of the table. `raid` only for a player who got out alive.
function Unlocks.earned(rows: { Row }, profile: any, raid: Raid?): { string }
	local out = {}
	for _, row in rows do
		if not Unlocks.isOpen(rows, profile.unlocked, row.class) and done(row, profile, raid) then
			table.insert(out, row.class)
		end
	end
	return out
end

return Unlocks
