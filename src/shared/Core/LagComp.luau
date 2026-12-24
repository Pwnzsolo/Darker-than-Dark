--!strict
-- Lag compensation helpers (T-033). Pure Luau: no Roblox types, so it runs under Lune.
--
-- The server keeps a short history of where every combatant stood. When a player's swing is
-- judged, targets are put back to where that attacker saw them (see rewindMs), never further than
-- the cap. Hits on players are held briefly so a block already on its way can count (holdMs).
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

-- How far back to judge a swing, in ms. `rttSec` is Player:GetNetworkPing(), which measured as the
-- full round trip in Studio. While the attacker's own swing is shown only once the server starts it,
-- their blade meets targets that are just the interpolation delay old; once swings are predicted on
-- the client (shown at the press), the rewind becomes the round trip plus that delay.
function LagComp.rewindMs(rttSec: number, interpMs: number, capMs: number, predictedSwing: boolean): number
	local ms = interpMs + (if predictedSwing then math.max(rttSec, 0) * 1000 else 0)
	return math.clamp(ms, 0, capMs)
end

-- How long to hold a hit on a player before judging it, in ms (T-035). The defender saw the swing
-- coming a one-way trip plus the interpolation delay late, and their block takes another one-way
-- trip to arrive, so a block pressed in time on their screen can arrive up to this much after contact.
function LagComp.holdMs(rttSec: number, interpMs: number, capMs: number): number
	return math.clamp(math.max(rttSec, 0) * 1000 + interpMs, 0, capMs)
end

return LagComp
