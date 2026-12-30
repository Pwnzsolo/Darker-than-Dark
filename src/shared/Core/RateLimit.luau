--!strict
-- Limits how often a player may ask for something, without losing quick clicks: a busy server gets several requests in
-- one go, and refusing them for coming close together would throw away clicks that were made in good order.
local RateLimit = {}

-- `perSecond` requests a second on average; up to that many may come at once. The function it returns says whether a
-- request from `key` at `now` (in seconds) may go on. Keys that are gone are forgotten by themselves.
function RateLimit.new(perSecond: number): (key: any, now: number) -> boolean
	local left: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
	local seen: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
	return function(key, now)
		local have = math.min(perSecond, (left[key] or perSecond) + (now - (seen[key] or now)) * perSecond)
		seen[key] = now
		if have < 1 then
			left[key] = have
			return false
		end
		left[key] = have - 1
		return true
	end
end

return RateLimit
