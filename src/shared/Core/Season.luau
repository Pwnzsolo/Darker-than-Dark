--!strict
-- Which season it is (Data/World/seasons.csv). Pure: the caller passes the date.
local Season = {}

local function at(month: number, day: number): number
	return month * 100 + day
end

-- The season on this day, or nil. A season may run over New Year; if two overlap, the first in the file counts.
function Season.on(rows: { any }, month: number, day: number): string?
	local now = at(month, day)
	for _, r in rows do
		local from, to = at(r.from_month, r.from_day), at(r.to_month, r.to_day)
		if from <= to and now >= from and now <= to or from > to and (now >= from or now <= to) then
			return r.id
		end
	end
	return nil
end

-- `override` is Config.Season: "" goes by the calendar, "none" is no season, and an id is that season.
function Season.pick(rows: { any }, override: string, month: number, day: number): string?
	if override == "none" then
		return nil
	elseif override ~= "" then
		for _, r in rows do
			if r.id == override then
				return r.id
			end
		end
	end
	return Season.on(rows, month, day)
end

return Season
