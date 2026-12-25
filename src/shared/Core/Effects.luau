--!strict
-- Timed effects on a player or monster (SPEC_CLASSES section 7, K-22): one plain list per character, used by
-- abilities, potions, ancestry and monster touches alike. Pure: no Roblox services. Times are in
-- milliseconds on the server clock, as in Core/Combat; durations given to `give` are in seconds.
--
-- Effects on the same stat never add up: the strongest counts. When it ends, a weaker one that is still
-- running takes over. The same source refreshes its own effect instead of adding a second one.
local Effects = {}

export type Status = {
	ability: string, -- what it came from: an ability, item, monster or "ancestry"
	stat: string,
	value: number,
	until_: number, -- math.huge: until dropped
	from: number?, -- when it began
}

export type List = { Status }

-- Damage over time by stat, with the stat that makes it hurt more or less.
local DAMAGE = {
	burn_per_s = "burn_taken_pct",
	poison_per_s = "poison_taken_pct",
	bleed_per_s = "bleed_taken_pct",
}
local HEAL = "health_per_s"

-- Reading ------------------------------------------------------------------------------------------

-- The strongest live effect on a stat, or 0. Two slows are only as bad as the worse one.
function Effects.strongest(list: List, stat: string, now: number): number
	local best = 0
	for _, s in list do
		if s.stat == stat and now < s.until_ and math.abs(s.value) > math.abs(best) then
			best = s.value
		end
	end
	return best
end

function Effects.has(list: List, stat: string, now: number): boolean
	return Effects.strongest(list, stat, now) ~= 0
end

-- Milliseconds until nothing on this stat is left, for an icon with a timer. math.huge if it stays.
function Effects.left(list: List, stat: string, now: number): number
	local last = now
	for _, s in list do
		if s.stat == stat then
			last = math.max(last, s.until_)
		end
	end
	return last - now
end

export type Modifiers = {
	speed: number, -- multiply movement speed; 0 while rooted
	damageTaken: number, -- multiply damage on its way in
	healing: number, -- multiply healing received
	stagger: number, -- multiply how long staggers last
	hidden: boolean, -- nobody can see them. Being revealed beats it
	revealed: boolean,
}

-- What everything together does now.
function Effects.modifiers(list: List, now: number): Modifiers
	local function mult(stat: string): number
		return math.max(0, 1 + Effects.strongest(list, stat, now) / 100)
	end
	local slow = math.clamp(Effects.strongest(list, "slow_pct", now), 0, 100)
	local revealed = Effects.has(list, "revealed", now)
	return {
		speed = if Effects.has(list, "root", now) then 0 else mult("move_speed_pct") * (1 - slow / 100),
		damageTaken = mult("damage_taken_pct"),
		healing = mult("healing_taken_pct"),
		stagger = mult("stagger_taken_pct"),
		hidden = not revealed and (Effects.has(list, "unseen", now) or Effects.has(list, "hidden", now)),
		revealed = revealed,
	}
end

-- Changing -----------------------------------------------------------------------------------------

-- Drop what has run out. Call it once per step, after `tick`.
function Effects.expire(list: List, now: number)
	for i = #list, 1, -1 do
		if now >= list[i].until_ then
			table.remove(list, i)
		end
	end
end

-- Give an effect for some seconds (math.huge: until dropped). The same source on the same stat starts
-- again with the new value and time.
function Effects.give(list: List, source: string, stat: string, value: number, seconds: number, now: number)
	for i = #list, 1, -1 do
		if list[i].ability == source and list[i].stat == stat then
			table.remove(list, i)
		end
	end
	table.insert(
		list,
		{ ability = source, stat = stat, value = value, until_ = now + seconds * 1000, from = now }
	)
end

-- Bonuses that are simply always there: ancestry (Core/Ancestry.bonuses), gear, a talent.
function Effects.always(list: List, source: string, bonuses: { [string]: number }, now: number)
	for stat, value in bonuses do
		Effects.give(list, source, stat, value, math.huge, now)
	end
end

-- End everything from one source.
function Effects.drop(list: List, source: string)
	for i = #list, 1, -1 do
		if list[i].ability == source then
			table.remove(list, i)
		end
	end
end

-- End everything on one stat, whoever it came from: an antidote takes "poison_per_s" away. Returns
-- whether there was anything.
function Effects.cure(list: List, stat: string): boolean
	local found = false
	for i = #list, 1, -1 do
		if list[i].stat == stat then
			table.remove(list, i)
			found = true
		end
	end
	return found
end

-- Over time ----------------------------------------------------------------------------------------

export type Tick = { damage: number, heal: number, by: { [string]: number } } -- by: damage per stat

-- Damage and healing between two moments, with resistances worked in. Exact for any step length, also
-- when an effect begins, ends or changes on the way. Call it every step with the time of the last call,
-- and before giving new effects in the same step.
function Effects.tick(list: List, from: number, to: number): Tick
	local out: Tick = { damage = 0, heal = 0, by = {} }
	local any = false
	for _, s in list do
		any = any or DAMAGE[s.stat] ~= nil or s.stat == HEAL
	end
	if not any or to <= from then
		return out
	end
	-- Between these moments nothing changes.
	local cuts = { from, to }
	for _, s in list do
		for _, at in { s.from or from, s.until_ } do
			if at > from and at < to then
				table.insert(cuts, at)
			end
		end
	end
	table.sort(cuts)
	for i = 2, #cuts do
		local a, b = cuts[i - 1], cuts[i]
		if b > a then
			local live: List = {}
			for _, s in list do
				if (s.from or from) <= a and s.until_ >= b then
					table.insert(live, s)
				end
			end
			-- `live` holds for the whole stretch, so any moment inside it will do
			local at, seconds = (a + b) / 2, (b - a) / 1000
			for stat, taken in DAMAGE do
				local rate = Effects.strongest(live, stat, at)
				if rate > 0 then
					local n = rate * seconds * math.max(0, 1 + Effects.strongest(live, taken, at) / 100)
					out.by[stat] = (out.by[stat] or 0) + n
					out.damage += n
				end
			end
			local heal = Effects.strongest(live, HEAL, at)
			if heal > 0 then
				out.heal += heal * seconds * Effects.modifiers(live, at).healing
			end
		end
	end
	return out
end

return Effects
