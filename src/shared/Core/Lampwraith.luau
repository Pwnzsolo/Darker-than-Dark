--!strict
-- Lampwraith behaviour (SPEC_ENEMIES_ABBEY): drifts to the brightest light, snuffs it, then lashes out at
-- whoever is nearest. Players in darkness are ignored, so dousing your light is the counter.
-- Pure decision logic in the same shape as Core/Hollowed. Positions are metres, times are seconds.
--
--   wander --light in range--> drift --reaches it--> snuff --light goes out--> hunt
--      ^                         |                     |                         |
--      +------ light gone -------+---------------------+------ calms down -------+
local Hollowed = require("./Hollowed")
local Wander = require("./Wander")

local Lampwraith = {}

type Vec = Hollowed.Vec
type Noise = Hollowed.Noise

-- `light`: brightness of the light this player carries, nil or 0 in darkness.
-- `visible`: false when a wall hides the light; nil counts as visible.
export type Target = { id: any, pos: Vec, light: number?, visible: boolean? }

-- A light in the world. Leave out the ones that are already dark, or give them brightness 0.
export type Fixture = { id: any, pos: Vec, brightness: number, visible: boolean? }

export type Brain = {
	state: "wander" | "drift" | "snuff" | "hunt",
	wander: Wander.Wander,
	target: any?, -- id of the light source or the player it is after
	snuffSince: number,
	huntUntil: number,
}

export type Intent = {
	moveTo: Vec?,
	stop: boolean, -- close enough: cancel the last move
	attack: any?, -- player id
	attackId: string?, -- attacks.csv id, set with `attack`
	snuff: any?, -- id of a fixture, or of the player whose light goes out
	state: string,
}

function Lampwraith.new(home: Vec, seed: number?): Brain
	return {
		state = "wander",
		wander = Wander.new(home, seed),
		target = nil,
		snuffSince = 0,
		huntUntil = 0,
	}
end

-- The brightest light it can see; the nearer one when two are equally bright.
local function brightest(
	r: { [string]: number },
	pos: Vec,
	players: { Target },
	fixtures: { Fixture }
): (any?, Vec?)
	local id: any? = nil
	local at: Vec? = nil
	local best, bestDist = 0, math.huge
	local function consider(lightId: any, lightPos: Vec, brightness: number, visible: boolean?)
		local d = Hollowed.dist(pos, lightPos)
		if visible == false or brightness <= 0 or d > r.lampwraith_light_range_m then
			return
		end
		if brightness > best or (brightness == best and d < bestDist) then
			id, at, best, bestDist = lightId, lightPos, brightness, d
		end
	end
	for _, p in players do
		consider(p.id, p.pos, p.light or 0, p.visible)
	end
	for _, f in fixtures do
		consider(f.id, f.pos, f.brightness, f.visible)
	end
	return id, at
end

-- Walk to a point keep_distance_m short of the goal, as the Hollowed do, so it doesn't overshoot.
local function approach(intent: Intent, r: { [string]: number }, pos: Vec, goal: Vec)
	local d = Hollowed.dist(pos, goal)
	if d <= r.keep_distance_m then
		intent.stop = true
		return
	end
	local k = (d - r.keep_distance_m) / d
	intent.moveTo = { x = pos.x + (goal.x - pos.x) * k, y = goal.y, z = pos.z + (goal.z - pos.z) * k }
end

-- `_noises` keeps the shape of the other brains: a Lampwraith is deaf.
function Lampwraith.step(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	_noises: { Noise },
	players: { Target },
	fixtures: { Fixture }?
): Intent
	local intent: Intent =
		{ moveTo = nil, stop = false, attack = nil, attackId = nil, snuff = nil, state = "wander" }

	-- 1. Just snuffed a light: attack whoever is nearest, lit or not, until it calms down.
	if b.state == "hunt" then
		local nearest: Target? = nil
		local nearestDist = r.lampwraith_anger_range_m
		for _, p in players do
			local d = Hollowed.dist(pos, p.pos)
			if p.visible ~= false and d <= nearestDist then
				nearest, nearestDist = p, d
			end
		end
		if nearest and now < b.huntUntil then
			b.target = nearest.id
			approach(intent, r, pos, nearest.pos)
			if nearestDist <= r.lunge_range_m then
				intent.attack, intent.attackId = nearest.id, "lampwraith_touch"
			end
			intent.state = b.state
			return intent
		end
		b.state, b.target = "wander", nil
	end

	-- 2. Drawn to light.
	local id, at = brightest(r, pos, players, fixtures or {})
	if at == nil then
		if b.state ~= "wander" then
			b.state, b.target = "wander", nil
			b.wander.nextMove = now
		end
		intent.moveTo = Wander.step(b.wander, r, now)
		return intent
	end
	approach(intent, r, pos, at) -- also while snuffing, to stay with a carrier who walks away
	if Hollowed.dist(pos, at) > r.lampwraith_snuff_range_m then
		b.state, b.target = "drift", id
	else
		if b.state ~= "snuff" or b.target ~= id then
			b.state, b.target, b.snuffSince = "snuff", id, now
		end
		if now - b.snuffSince >= r.lampwraith_snuff_s then
			intent.snuff = id
			b.state, b.huntUntil = "hunt", now + r.lampwraith_anger_s
		end
	end
	intent.state = b.state
	return intent
end

return Lampwraith
