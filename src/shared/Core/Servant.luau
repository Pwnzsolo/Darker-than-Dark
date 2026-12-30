--!strict
-- What a Necromancer's servant does next: stay by its master, go for the nearest enemy it can see, and give up a
-- chase that leads too far away. Pure decision logic, like the monsters' brains; ServantService moves the model.
-- Metres and seconds. Distances come from class_rules.csv (servant_*).
local Hollowed = require("./Hollowed")

local Servant = {}

type Vec = Hollowed.Vec
type Rules = { [string]: number }

export type Foe = { id: any, pos: Vec } -- only those it can see

export type Brain = {
	place: number, -- which of its master's servants it is, so they don't all stand on one spot
	target: any?,
	foeAt: Vec?, -- where it last saw its target, and when
	foeSeen: number,
	shun: any?, -- an enemy it couldn't get to, and until when it leaves them be
	shunUntil: number,
	restUntil: number,
	at: Vec?, -- where it last got somewhere, and when: a servant caught behind a corner gives up walking
	movedAt: number,
	trail: { Vec }, -- its master's footsteps since it lost sight of them
	anchor: Vec?, -- where its master stood when the heading was last taken
	heading: Vec, -- the way they were walking, length 1
	settled: boolean, -- it has found its place, until its master walks on
}

export type Intent = {
	moveTo: Vec?,
	stop: boolean?,
	attack: any?,
	recall: boolean?, -- too far off, or stuck: it comes out of the floor beside its master
}

Servant.FOLLOW_M = 2.6 -- how near its master it stands
Servant.SLACK_M = 1.2 -- and how far that may be off before it bothers to walk
Servant.STUCK_S = 2.5
Servant.MEMORY_S = 2 -- it goes on to where its target was last seen for this long
Servant.SHUN_S = 4
local FOOTSTEP_M = 1
local THERE_M = 0.8 -- near enough to a footstep to go on to the next
local STEP_M = 0.6 -- less than this in STUCK_S is not getting anywhere
local FLOOR_M = 5 -- more than this up or down is another floor

function Servant.new(place: number, now: number): Brain
	return {
		place = place,
		target = nil,
		foeAt = nil,
		foeSeen = -math.huge,
		shun = nil,
		shunUntil = -math.huge,
		restUntil = 0,
		at = nil,
		movedAt = now,
		trail = {},
		anchor = nil,
		heading = { x = 0, y = 0, z = -1 },
		settled = false,
	}
end

local function flat(a: Vec, b: Vec): number
	local x, z = a.x - b.x, a.z - b.z
	return math.sqrt(x * x + z * z)
end

-- Its spot: behind its master and to the sides, as they walk, never in front of them where they aim.
local function beside(b: Brain, master: Vec): Vec
	local a = math.pi + math.rad(((b.place * 0.382) % 1 - 0.5) * 220)
	local h = b.heading
	return {
		x = master.x + (h.x * math.cos(a) - h.z * math.sin(a)) * Servant.FOLLOW_M,
		y = master.y,
		z = master.z + (h.x * math.sin(a) + h.z * math.cos(a)) * Servant.FOLLOW_M,
	}
end

-- Watch the master walk: which way, and by which footsteps once they are out of sight.
local function watch(b: Brain, self: Vec, master: Vec, sees: boolean)
	local anchor = b.anchor
	if anchor == nil then
		b.anchor = master
	else
		local d = flat(anchor, master)
		if d >= FOOTSTEP_M then
			b.heading = { x = (master.x - anchor.x) / d, y = 0, z = (master.z - anchor.z) / d }
			b.anchor, b.settled = master, false
		end
	end
	if sees then
		b.trail = { self, master } -- back to where it stood, if a chase leads it out of sight
	elseif #b.trail == 0 or flat(b.trail[#b.trail], master) >= FOOTSTEP_M then
		table.insert(b.trail, master)
	end
end

-- `reach`: how far its arms go. A target is kept for as long as it is still among the foes and within the leash.
local function choose(
	b: Brain,
	p: Rules,
	now: number,
	self: Vec,
	master: Vec,
	foes: { Foe },
	reach: number
): Foe?
	local best: Foe?, bestD = nil, p.servant_sight_m
	for _, f in foes do
		local shunned = f.id == b.shun and now < b.shunUntil and flat(f.pos, self) > reach
		if flat(f.pos, master) <= p.servant_leash_m and not shunned then
			if f.id == b.target then
				return f
			end
			local d = flat(f.pos, self)
			if d <= bestD then
				best, bestD = f, d
			end
		end
	end
	return best
end

-- Walking, but is it getting anywhere?
local function stuck(b: Brain, self: Vec, now: number): boolean
	if b.at == nil or flat(b.at, self) >= STEP_M then
		b.at, b.movedAt = self, now
	end
	return now - b.movedAt >= Servant.STUCK_S
end

local function rest(b: Brain, now: number)
	b.at, b.movedAt = nil, now
end

local function forget(b: Brain)
	b.target, b.foeAt = nil, nil
end

-- `sees`: whether its master is in plain view; if not it follows their footsteps, round the corner and through the
-- door they took.
function Servant.step(
	b: Brain,
	p: Rules,
	now: number,
	self: Vec,
	master: Vec,
	foes: { Foe },
	reach: number,
	busy: boolean,
	sees: boolean?
): Intent
	watch(b, self, master, sees ~= false)
	if flat(self, master) > p.servant_lost_m or math.abs(self.y - master.y) > FLOOR_M then
		forget(b)
		rest(b, now)
		b.trail, b.settled = {}, false
		return { recall = true }
	end
	local foe = choose(b, p, now, self, master, foes, reach)
	if foe then
		b.target, b.foeAt, b.foeSeen, b.settled = foe.id, foe.pos, now, false
		if flat(foe.pos, self) <= reach then
			rest(b, now)
			if busy or now < b.restUntil then
				return { stop = true }
			end
			b.restUntil = now + p.servant_rest_s
			return { stop = true, attack = foe.id }
		elseif stuck(b, self, now) and not busy then
			-- something is in the way: leave them be for a while, or it would run at it again and again
			b.shun, b.shunUntil = foe.id, now + Servant.SHUN_S
			forget(b)
			rest(b, now)
			return { recall = true }
		end
		return { moveTo = foe.pos }
	end
	-- out of sight for a moment, behind a pillar or a door frame: on to where they were
	local last = b.foeAt
	if b.target ~= nil and last then
		local open = true
		for _, f in foes do
			open = open and f.id ~= b.target -- in plain view, so it was the leash
		end
		if
			open
			and now - b.foeSeen <= Servant.MEMORY_S
			and flat(last, self) > THERE_M
			and flat(last, master) <= p.servant_leash_m
			and not stuck(b, self, now)
		then
			return { moveTo = last }
		end
		rest(b, now)
	end
	forget(b)
	if sees == false then
		while #b.trail > 1 and flat(b.trail[1], self) <= THERE_M do
			table.remove(b.trail, 1)
		end
		if stuck(b, self, now) then
			rest(b, now)
			b.trail = {}
			return { recall = true }
		end
		return { moveTo = b.trail[1] or master }
	end
	local spot = beside(b, master)
	if b.settled and flat(self, master) <= Servant.FOLLOW_M * 2 then
		rest(b, now)
		return { stop = true }
	elseif flat(spot, self) <= Servant.SLACK_M then
		rest(b, now)
		b.settled = true
		return { stop = true }
	elseif stuck(b, self, now) then
		rest(b, now)
		if flat(self, master) <= Servant.FOLLOW_M * 2 then
			b.settled = true -- its spot is inside a wall, but it is with its master all the same
			return { stop = true }
		end
		return { recall = true }
	end
	-- from afar straight to its master, the way it can see: its own spot may be round the corner again
	return { moveTo = if flat(self, master) > Servant.FOLLOW_M * 1.6 then master else spot }
end

export type Kept = { strength: number, left: number } -- a share of a full servant, and the seconds it has

-- Which servant makes room for another: the one with the least left in it, not simply the oldest, so a weak skeleton
-- goes before a strong one. Its index.
function Servant.weakest(list: { Kept }): number?
	local best: number?, bestWorth = nil, math.huge
	for i, one in list do
		local worth = one.strength * one.left
		if worth < bestWorth then
			best, bestWorth = i, worth
		end
	end
	return best
end

return Servant
