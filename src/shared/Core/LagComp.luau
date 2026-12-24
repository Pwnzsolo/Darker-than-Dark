--!strict
-- Lag compensation helpers (T-033). Pure Luau: no Roblox types, so it runs under Lune.
--
-- The server keeps a short history of where every combatant stood. When a player's swing is
-- judged, targets are put back to where that attacker saw them: one network trip back (their input
-- took a one-way trip to arrive; what they saw was a one-way trip old) plus the client's
-- interpolation delay, never more than the cap.
local LagComp = {}

export type History<T> = { times: { number }, values: { T }, maxAge: number }

function LagComp.new<T>(maxAgeMs: number): History<T>
	return { times = {}, values = {}, maxAge = maxAgeMs }
end

-- Append a sample at time `t` (ms, increasing) and drop samples older than maxAge.
function LagComp.record<T>(h: History<T>, t: number, v: T)
	local n = #h.times
	if n > 0 and t <= h.times[n] then
		h.values[n] = v -- same step: overwrite
		return
	end
	table.insert(h.times, t)
	table.insert(h.values, v)
	local cut = 0
	for i = 1, #h.times - 1 do
		if h.times[i + 1] < t - h.maxAge then
			cut = i
		else
			break
		end
	end
	for _ = 1, cut do
		table.remove(h.times, 1)
		table.remove(h.values, 1)
	end
end

-- The value at time `t`, interpolated between neighbouring samples and clamped to the history.
function LagComp.sample<T>(h: History<T>, t: number, lerp: (T, T, number) -> T): T?
	local n = #h.times
	if n == 0 then
		return nil
	end
	if t >= h.times[n] then
		return h.values[n]
	end
	if t <= h.times[1] then
		return h.values[1]
	end
	for i = n - 1, 1, -1 do
		local t0 = h.times[i]
		if t0 <= t then
			local t1 = h.times[i + 1]
			return lerp(h.values[i], h.values[i + 1], (t - t0) / (t1 - t0))
		end
	end
	return h.values[1]
end

-- How far back to judge a swing, in ms. `oneWaySec` is Player:GetNetworkPing() (one-way seconds).
function LagComp.rewindMs(oneWaySec: number, interpMs: number, capMs: number): number
	local ms = 2 * math.max(oneWaySec, 0) * 1000 + interpMs
	return math.clamp(ms, 0, capMs)
end

-- How much earlier than its arrival a block press is treated as made, for the parry window (T-035).
function LagComp.parryCreditMs(oneWaySec: number, capMs: number): number
	return math.clamp(math.max(oneWaySec, 0) * 1000, 0, capMs)
end

return LagComp
