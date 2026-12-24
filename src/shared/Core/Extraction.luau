--!strict
-- Extraction point state machines (SPEC_RAID_AND_EXTRACTION, Data/Raid/extractions.csv). Pure: the
-- server tells it who is standing in the zone each step and acts on the events it returns.
--
-- Lift:       idle -> called (arrival_s, loud) -> boarding (channel_s; everyone inside leaves together,
--             up to capacity) -> cooldown (cooldown_s) -> idle.
-- Rope climb: one climber at a time; channel_s; damage interrupts; refused above max_carry_kg.
-- Times are in seconds on the server clock.

local Extraction = {}

export type Event = { kind: string, players: { any }? }

export type Point = {
	kind: string,
	row: any,
	state: "idle" | "called" | "boarding" | "climbing" | "cooldown",
	stateEnd: number,
	climber: any?,
	opensAt: number,
}

function Extraction.rows(rows: { any }): { [string]: any }
	local out = {}
	for _, r in rows do
		out[r.type] = r
	end
	return out
end

function Extraction.new(row: any, opensAt: number?): Point
	return { kind = row.type, row = row, state = "idle", stateEnd = 0, climber = nil, opensAt = opensAt or 0 }
end

-- A player uses the point (presses the lift lever, grabs the rope).
-- carryKg is only checked by points with max_carry_kg > 0.
function Extraction.use(p: Point, who: any, carryKg: number, now: number): (boolean, string?)
	if now < p.opensAt then
		return false, "not open yet"
	end
	if p.state ~= "idle" then
		return false, p.state
	end
	if p.row.max_carry_kg > 0 and carryKg > p.row.max_carry_kg then
		return false, "too heavy"
	end
	if p.kind == "lift" then
		p.state = "called"
		p.stateEnd = now + p.row.arrival_s
	else
		p.state = "climbing"
		p.climber = who
		p.stateEnd = now + p.row.channel_s
	end
	return true, nil
end

-- The climber took damage or let go.
function Extraction.interrupt(p: Point, who: any)
	if p.state == "climbing" and p.climber == who and p.row.interruptible == 1 then
		p.state = "idle"
		p.climber = nil
	end
end

-- Advance the point. `inside` lists the players standing in its zone now (in arrival order).
-- Returns events: "arrived" (lift is here, boarding starts), "extracted" (with players), "ready".
function Extraction.step(p: Point, inside: { any }, now: number): { Event }
	local events: { Event } = {}
	if p.state == "called" and now >= p.stateEnd then
		p.state = "boarding"
		p.stateEnd = now + p.row.channel_s
		table.insert(events, { kind = "arrived" })
	elseif p.state == "boarding" and now >= p.stateEnd then
		local leaving = {}
		for i, who in inside do
			if p.row.capacity > 0 and i > p.row.capacity then
				break
			end
			table.insert(leaving, who)
		end
		p.state = "cooldown"
		p.stateEnd = now + p.row.cooldown_s
		table.insert(events, { kind = "extracted", players = leaving })
	elseif p.state == "climbing" then
		local stillThere = table.find(inside, p.climber) ~= nil
		if not stillThere then
			p.state = "idle"
			p.climber = nil
		elseif now >= p.stateEnd then
			table.insert(events, { kind = "extracted", players = { p.climber } })
			p.climber = nil
			p.state = "cooldown"
			p.stateEnd = now + p.row.cooldown_s
		end
	elseif p.state == "cooldown" and now >= p.stateEnd then
		p.state = "idle"
		table.insert(events, { kind = "ready" })
	end
	return events
end

-- Seconds until the current state ends (for the HUD).
function Extraction.remaining(p: Point, now: number): number
	if p.state == "idle" then
		return 0
	end
	return math.max(0, p.stateEnd - now)
end

return Extraction
