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
	restUntil: number,
	at: Vec?, -- where it last got somewhere, and when: a servant caught behind a corner gives up walking
	movedAt: number,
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
local STEP_M = 0.6 -- less than this in STUCK_S is not getting anywhere
local FLOOR_M = 5 -- more than this up or down is another floor

function Servant.new(place: number, now: number): Brain
	return { place = place, target = nil, restUntil = 0, at = nil, movedAt = now }
end

local function flat(a: Vec, b: Vec): number
	local x, z = a.x - b.x, a.z - b.z
	return math.sqrt(x * x + z * z)
end

-- Its spot beside its master: they stand round them in a ring.
local function beside(b: Brain, master: Vec): Vec
	local a = b.place * 2.4
	return {
		x = master.x + math.cos(a) * Servant.FOLLOW_M,
		y = master.y,
		z = master.z + math.sin(a) * Servant.FOLLOW_M,
	}
end

-- `reach`: how far its arms go. A target is kept for as long as it is still among the foes and within the leash.
local function choose(b: Brain, p: Rules, self: Vec, master: Vec, foes: { Foe }): Foe?
	local best: Foe?, bestD = nil, p.servant_sight_m
	for _, f in foes do
		if flat(f.pos, master) <= p.servant_leash_m then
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

function Servant.step(
	b: Brain,
	p: Rules,
	now: number,
	self: Vec,
	master: Vec,
	foes: { Foe },
	reach: number,
	busy: boolean
): Intent
	if flat(self, master) > p.servant_lost_m or math.abs(self.y - master.y) > FLOOR_M then
		b.target = nil
		rest(b, now)
		return { recall = true }
	end
	local foe = choose(b, p, self, master, foes)
	b.target = if foe then foe.id else nil
	if foe then
		if flat(foe.pos, self) <= reach then
			rest(b, now)
			if busy or now < b.restUntil then
				return { stop = true }
			end
			b.restUntil = now + p.servant_rest_s
			return { stop = true, attack = foe.id }
		elseif stuck(b, self, now) and not busy then
			b.target = nil
			rest(b, now)
			return { recall = true }
		end
		return { moveTo = foe.pos }
	end
	local spot = beside(b, master)
	if flat(spot, self) <= Servant.SLACK_M then
		rest(b, now)
		return { stop = true }
	elseif stuck(b, self, now) then
		rest(b, now)
		-- its spot is inside a wall, but it is with its master all the same
		return if flat(self, master) <= Servant.FOLLOW_M * 2 then { stop = true } else { recall = true }
	end
	return { moveTo = spot }
end

return Servant
