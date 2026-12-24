--!strict
-- The raid clock and the Murk (SPEC_RAID_AND_EXTRACTION sections 1 and 2, K-20). Pure: no Roblox
-- services. `clock` is always seconds since the raid started, on the server.
--
-- RaidTimeline.advance returns each event once, for announcements and one-time work. Everything else is
-- worked out from the clock alone, so a server that misses a step can never end up in a wrong state.
local Rng = require("./Rng")

local RaidTimeline = {}

-- Kinds are the `event` column of raid_timeline.csv.
export type Event = {
	kind: string,
	layer: number, -- 0 when it is about the whole raid
	at: number, -- when it was due
	leadsTo: number?, -- warnings: when the thing they warn about happens
	site: any?, -- last_light: where the beacon lights
}

export type Rules = { events: { Event }, p: { [string]: number }, layers: number }

export type Timeline = {
	rules: Rules,
	fired: number, -- how many events have been returned
	site: any?, -- where Last Light will be. Server only: players learn it when it lights
}

export type LayerState = "open" | "sealed" | "swallowed"

local LEADS_TO = { murk_warning = "murk_swallow", last_light_warning = "last_light" }

-- Build the rules from the generated Raid/RaidTimeline and Raid/RaidRules tables. `layers`: how many the
-- map has; events about deeper ones are left out.
function RaidTimeline.rules(timelineRows: { any }, ruleRows: { any }, layers: number): Rules
	local rules: Rules = { events = {}, p = {}, layers = layers }
	for _, r in ruleRows do
		rules.p[r.param] = r.value
	end
	for _, r in timelineRows do
		if r.layer <= layers then
			local event: Event = { kind = r.event, layer = r.layer, at = r.time_s, leadsTo = nil, site = nil }
			for _, later in timelineRows do
				if later.event == LEADS_TO[r.event] and later.layer == r.layer then
					event.leadsTo = later.time_s
				end
			end
			table.insert(rules.events, event)
		end
	end
	return rules
end

-- `sites`: ids of the possible Last Light places on layer 1. The seed picks one.
function RaidTimeline.new(rules: Rules, seed: number, sites: { any }): Timeline
	local site = if #sites > 0 then sites[Rng.new(seed):int(1, #sites)] else nil
	return { rules = rules, fired = 0, site = site }
end

-- Events due since the last call, in order, each exactly once.
function RaidTimeline.advance(t: Timeline, clock: number): { Event }
	local out = {}
	while true do
		local event = t.rules.events[t.fired + 1]
		if event == nil or clock < event.at then
			return out
		end
		t.fired += 1
		local copy = table.clone(event)
		if event.kind == "last_light" then
			copy.site = t.site
		end
		table.insert(out, copy)
	end
end

-- When an event is due, or nil if this map doesn't have it.
function RaidTimeline.timeOf(rules: Rules, kind: string, layer: number?): number?
	for _, e in rules.events do
		if e.kind == kind and (layer == nil or e.layer == layer) then
			return e.at
		end
	end
	return nil
end

-- The next event and how long until then, for the HUD timer. nil after the raid ended.
function RaidTimeline.next(rules: Rules, clock: number): (Event?, number)
	for _, e in rules.events do
		if clock < e.at then
			return table.clone(e), e.at - clock
		end
	end
	return nil, 0
end

local function past(rules: Rules, clock: number, kind: string, layer: number?): boolean
	local at = RaidTimeline.timeOf(rules, kind, layer)
	return at ~= nil and clock >= at
end

function RaidTimeline.ended(rules: Rules, clock: number): boolean
	return past(rules, clock, "raid_end")
end

function RaidTimeline.layerState(rules: Rules, layer: number, clock: number): LayerState
	if RaidTimeline.ended(rules, clock) or past(rules, clock, "murk_swallow", layer) then
		return "swallowed" -- at the end the Murk takes everything
	elseif past(rules, clock, "murk_warning", layer) then
		return "sealed"
	end
	return "open"
end

-- May players use a way from one layer to another? Ways down close at the warning; ways up never do.
function RaidTimeline.canEnter(rules: Rules, from: number, to: number, clock: number): boolean
	return to <= from or RaidTimeline.layerState(rules, to, clock) == "open"
end

-- When Rope Climbs open, for Extraction.new.
function RaidTimeline.ropesOpenAt(rules: Rules): number
	return RaidTimeline.timeOf(rules, "rope_climbs_open") or 0
end

function RaidTimeline.lastLightLit(rules: Rules, clock: number): boolean
	return past(rules, clock, "last_light") and not RaidTimeline.ended(rules, clock)
end

-- The Murk ---------------------------------------------------------------------------------------

local RAMP_S = 10 -- damage_ramp is per this many seconds

-- Damage per second after this long inside.
function RaidTimeline.murkRate(rules: Rules, exposure: number): number
	return rules.p.damage_start + rules.p.damage_ramp * math.floor(exposure / RAMP_S)
end

-- One step of one player. `exposure` is how long they have been in the Murk; keep it per player, from 0.
-- Returns the new exposure and the damage for this step. The damage is exact however long the step is.
-- Outside, exposure winds back as fast as it built up, so stepping out for a moment doesn't reset it.
function RaidTimeline.murkStep(rules: Rules, exposure: number, inside: boolean, dt: number): (number, number)
	if not inside then
		return math.max(0, exposure - dt), 0
	end
	local damage, at, stop = 0, exposure, exposure + dt
	while at < stop do
		local upTo = math.min(stop, (math.floor(at / RAMP_S) + 1) * RAMP_S)
		damage += RaidTimeline.murkRate(rules, at) * (upTo - at)
		at = upTo
	end
	return stop, damage
end

-- Light radius and monster damage are multiplied by these on a layer at this time.
function RaidTimeline.murkEffects(
	rules: Rules,
	layer: number,
	clock: number
): { lightRadius: number, monsterDamage: number }
	local murk = RaidTimeline.layerState(rules, layer, clock) == "swallowed"
	return {
		lightRadius = if murk then rules.p.light_radius_mult else 1,
		monsterDamage = if murk then rules.p.monster_damage_mult else 1,
	}
end

return RaidTimeline
