--!strict
-- Dodge roll rules (K-13, D-030). Pure: no Roblox services. The server owns one Dodge state per
-- character next to their Combat.Fighter, and moves the character along the path a roll returns.
-- Distances are metres, times are milliseconds on the server clock, as in Core/Combat. y is up; a roll
-- is flat. Numbers come from Data/Combat/combat_rules.csv (dodge_*).
local Combat = require("./Combat")

local Dodge = {}

export type Vec = { x: number, y: number, z: number }

export type State = {
	usesStamina: boolean,
	startedAt: number,
	endsAt: number,
	readyAt: number,
}

export type Weight = "light" | "medium" | "heavy"

-- Where the player wants to go: `move` is their movement input (nil or zero when standing still) and
-- `facing` the way the character looks. Neither needs a particular length.
export type Dir = { from: Vec, move: Vec?, facing: Vec }

export type Path = { from: Vec, dir: Vec, distance: number, duration: number }

-- `resource` is the class's resource (classes.csv). Fighter.stamina holds that resource, so only classes
-- that really have stamina pay with it; the others wait longer between rolls.
function Dodge.new(resource: string): State
	return {
		usesStamina = resource == "stamina",
		startedAt = -math.huge,
		endsAt = -math.huge,
		readyAt = -math.huge,
	}
end

-- Weight class of a chest armour family (item_templates.csv); nil is no armour.
function Dodge.weight(family: string?): Weight
	return if family == "plate" then "heavy" elseif family == "mail" then "medium" else "light"
end

local function flat(v: Vec?): Vec?
	if v == nil then
		return nil
	end
	local len = math.sqrt(v.x * v.x + v.z * v.z)
	if not (len > 1e-3 and len < math.huge) then -- also catches NaN
		return nil
	end
	return { x = v.x / len, y = 0, z = v.z / len }
end

-- Start a roll. Returns the path to move along, or nil and why not. A raised guard drops.
function Dodge.try(
	s: State,
	f: Combat.Fighter,
	rules: Combat.Rules,
	dir: Dir,
	weight: Weight,
	now: number
): (Path?, string?)
	local p = rules.p
	Combat.update(f, rules, now)
	if f.dead then
		return nil, "dead"
	elseif f.casting then
		return nil, "casting"
	elseif f.phase == "stagger" then
		return nil, "staggered"
	elseif f.phase ~= "idle" then
		return nil, "attacking"
	elseif now < s.endsAt or now < s.readyAt then
		return nil, "cooldown"
	end
	local cost = p.dodge_stamina * (if f.plate then p.plate_stamina_mult else 1)
	if s.usesStamina and f.stamina < cost then
		return nil, "no stamina"
	end
	local to = flat(dir.move)
	if to == nil then
		local ahead = flat(dir.facing)
		if ahead == nil then
			return nil, "no direction"
		end
		to = { x = -ahead.x, y = 0, z = -ahead.z }
	end

	Combat.stopBlock(f, rules, now)
	if s.usesStamina then
		Combat.spendStamina(f, rules, p.dodge_stamina, now)
	end
	local distance, duration = p.dodge_distance_m, p.dodge_duration_ms
	if weight ~= "light" then
		distance *= p["dodge_distance_mult_" .. weight]
		duration *= p["dodge_duration_mult_" .. weight]
	end
	s.startedAt = now
	s.endsAt = now + duration
	s.readyAt = now + (if s.usesStamina then p.dodge_cooldown_ms else p.dodge_cooldown_free_ms)
	return { from = dir.from, dir = to :: Vec, distance = distance, duration = duration }, nil
end

-- Mid-roll: no attacking, blocking or casting.
function Dodge.rolling(s: State, now: number): boolean
	return now >= s.startedAt and now < s.endsAt
end

-- Hits pass through right now. Ask for the moment the hit connects: with lag compensation that is the
-- rewound time, not the time it is judged.
function Dodge.invulnerable(s: State, rules: Combat.Rules, now: number): boolean
	local from = s.startedAt + rules.p.dodge_invuln_from_ms
	return now >= from and now < from + rules.p.dodge_invuln_ms and now < s.endsAt
end

-- Something stopped the roll: a stagger after the safe part, a wall, or death. The cooldown stays.
function Dodge.stop(s: State, now: number)
	s.endsAt = math.min(s.endsAt, now)
end

-- Where the character should be on its path: quick at first, then easing out.
function Dodge.at(path: Path, elapsed: number): Vec
	local t = math.clamp(elapsed / path.duration, 0, 1)
	local d = path.distance * (1 - (1 - t) * (1 - t))
	return { x = path.from.x + path.dir.x * d, y = path.from.y, z = path.from.z + path.dir.z * d }
end

-- Milliseconds until the next roll.
function Dodge.cooldownLeft(s: State, now: number): number
	return math.max(0, s.readyAt - now)
end

return Dodge
