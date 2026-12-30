--!strict
-- Which monsters need a moving body (T-120). A body that walks and falls costs the server about 0.1 ms in every step,
-- also while it only stands there, and a floor holds more than a hundred. So one that nobody can see or hear, and that
-- has nothing to do, stands still as part of the scenery until that changes. Its brain goes on as before. Pure.
local Slumber = {}

export type Senses = {
	calm: boolean, -- it only wanders or rests: no fight, no noise to look into, nowhere to go
	nearest: number, -- metres to the nearest player or servant
	seen: boolean, -- one of them has a clear line to it
}

export type State = { asleep: boolean, quiet: number? } -- quiet: since when nothing has needed its body

function Slumber.new(): State
	return { asleep = false, quiet = nil }
end

-- Does anybody or anything need this body to move?
function Slumber.needed(r: { [string]: number }, s: Senses): boolean
	return not s.calm or s.nearest <= r.still_near_m or (s.seen and s.nearest <= r.still_seen_m)
end

-- `settled`: it stands on the floor. Returns whether the body is asleep from now on. It wakes at once, and falls asleep
-- only after a while, so nobody at the edge of its sight makes it stop and start.
function Slumber.step(b: State, r: { [string]: number }, now: number, s: Senses, settled: boolean): boolean
	if Slumber.needed(r, s) then
		b.asleep, b.quiet = false, nil
	else
		local since = b.quiet or now
		b.quiet = since
		if settled and now - since >= r.still_after_s then
			b.asleep = true
		end
	end
	return b.asleep
end

return Slumber
