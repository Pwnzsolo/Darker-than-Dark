--!strict
-- Class levels (SPEC_CLASSES section 6): XP from raids, the abilities a player chooses as they level,
-- talent points, and which loadouts a player may take. Every ability and talent is a sidegrade: the number of slots
-- never depends on level. Pure: no Roblox services. The hub and the raid server both call Progression.validLoadout.
local Abilities = require("./Abilities")
local Profile = require("./Profile")

local Progression = {}

export type Starter = { abilities: { string }, ultimate: string } -- abilities in slot order

export type Db = {
	p: { [string]: number }, -- xp_rules.csv
	curve: { number }, -- XP from each level to the next; 0 at the cap
	enemyXp: { [string]: number },
	classes: { [string]: any },
	rules: Abilities.Rules,
	starters: { [string]: Starter }, -- what a class has from level 1, by class
	pool: { [string]: { string } }, -- what it can choose later: abilities, then ultimates
}

-- What one player did in a raid that ended for them. Don't build one for a crashed raid (D-007).
export type RaidSummary = {
	extracted: boolean,
	seconds: number, -- how long they were alive in the raid
	kills: { [string]: number }, -- enemy id -> how many
}

export type LevelUp = { classId: string, level: number, choice: boolean } -- choice: a new ability to choose

-- Build the lookups from the generated tables: Classes/XpRules, XpCurve and Classes,
-- Enemies/Enemies, and the rules from Abilities.rules.
function Progression.db(
	ruleRows: { any },
	curveRows: { any },
	classRows: { any },
	enemyRows: { any },
	rules: Abilities.Rules
): Db
	local db: Db = { p = {}, curve = {}, enemyXp = {}, classes = {}, rules = rules, starters = {}, pool = {} }
	for _, r in ruleRows do
		db.p[r.param] = r.value
	end
	for _, r in curveRows do
		db.curve[r.level] = r.xp_to_next
	end
	for _, c in classRows do
		db.classes[c.id] = c
		db.starters[c.id] = { abilities = {}, ultimate = "" }
		db.pool[c.id] = {}
	end
	local rows = {}
	for _, a in rules.abilities do
		table.insert(rows, a)
	end
	table.sort(rows, function(a: any, b: any): boolean
		if a.slot ~= b.slot then
			return a.slot == "ability"
		end
		return if a.start == b.start then a.id < b.id else a.start < b.start
	end)
	for _, a in rows do
		if a.start == 0 then
			table.insert(db.pool[a.class], a.id)
		elseif a.slot == "ultimate" then
			db.starters[a.class].ultimate = a.id
		else
			table.insert(db.starters[a.class].abilities, a.id)
		end
	end
	for _, e in enemyRows do
		db.enemyXp[e.id] = e.xp
	end
	return db
end

-- XP a raid is worth. Kills count whether or not the player got out.
function Progression.xpFor(raid: RaidSummary, db: Db): (number?, string?)
	local xp = 0
	if raid.extracted then
		xp += db.p.extraction_xp
	elseif raid.seconds >= db.p.long_raid_min_s then
		xp += db.p.long_raid_death_xp
	end
	for enemy, n in raid.kills do
		if db.enemyXp[enemy] == nil then
			return nil, "unknown enemy: " .. tostring(enemy)
		elseif not (n >= 0 and n < math.huge and n % 1 == 0) then
			return nil, "bad kill count: " .. enemy
		end
		xp += n * db.enemyXp[enemy]
	end
	return xp, nil
end

-- Add a raid's XP to a class. Returns a changed copy of the profile and one entry per level gained.
-- Calling it twice counts the raid twice, so save it together with the player's final RaidResult: if
-- Profile.applyRaidResult refuses that as a repeat, don't call this either.
function Progression.gain(
	profile: Profile.Profile,
	classId: string,
	raid: RaidSummary,
	db: Db
): (Profile.Profile?, { LevelUp }, string?)
	if db.classes[classId] == nil then
		return nil, {}, "unknown class: " .. tostring(classId)
	end
	local xp, err = Progression.xpFor(raid, db)
	if xp == nil then
		return nil, {}, err
	end
	local now = profile.classes[classId] or { level = 1, xp = 0, learned = {} } -- a class added after the last save
	local level, have = now.level, now.xp + xp
	local events: { LevelUp } = {}
	while level < #db.curve and have >= db.curve[level] do
		have -= db.curve[level]
		level += 1
		local choice = Progression.choices(level, db) > Progression.choices(level - 1, db)
		table.insert(events, { classId = classId, level = level, choice = choice })
	end
	if level >= #db.curve then
		have = 0
	end
	local p = table.clone(profile)
	p.classes = table.clone(profile.classes)
	p.classes[classId] = { level = level, xp = have, learned = now.learned }
	return p, events, nil
end

-- How many abilities a class has been able to choose by this level.
function Progression.choices(level: number, db: Db): number
	return level // db.rules.p.ability_every_levels
end

-- How many talent points a class has at this level.
function Progression.points(level: number, db: Db): number
	return level * db.rules.p.talent_points_per_level
end

-- Everything a class can use: what it starts with, then what the player chose.
function Progression.known(
	classId: string,
	learned: { string },
	db: Db
): { abilities: { string }, ultimates: { string } }
	local first = db.starters[classId]
	local out = { abilities = table.clone(first.abilities), ultimates = { first.ultimate } }
	for _, id in learned do
		local a = db.rules.abilities[id]
		if a and a.class == classId and a.start == 0 then
			table.insert(if a.slot == "ultimate" then out.ultimates else out.abilities, id)
		end
	end
	return out
end

-- May a class at this level choose this ability now? nil if so, or why not.
function Progression.cannotLearn(
	classId: string,
	level: number,
	learned: { string },
	id: string,
	db: Db
): string?
	if db.pool[classId] == nil or table.find(db.pool[classId], id) == nil then
		return "unknown_ability"
	elseif table.find(learned, id) then
		return "already_known"
	elseif #learned >= Progression.choices(level, db) then
		return "no_choice_left"
	end
	return nil
end

-- May a class at this level take these abilities, talents and ultimate into a raid? Empty slots are fine.
function Progression.validLoadout(
	classId: string,
	level: number,
	learned: { string },
	abilities: { string },
	talents: { string },
	ultimate: string?,
	db: Db
): (boolean, string?)
	local class = db.classes[classId]
	if class == nil then
		return false, "unknown class: " .. tostring(classId)
	end
	local rules = db.rules
	local problem = Abilities.checkLoadout(abilities, rules.abilities, classId, class.ability_slots)
		or Abilities.checkTalents(talents, rules, classId, Progression.points(level, db))
		or Abilities.checkUltimate(ultimate, rules, classId)
	if problem then
		return false, problem
	end
	local have = Progression.known(classId, learned, db)
	for _, id in abilities do
		if table.find(have.abilities, id) == nil then
			return false, "locked " .. id
		end
	end
	if ultimate and table.find(have.ultimates, ultimate) == nil then
		return false, "locked " .. ultimate
	end
	for _, id in talents do
		local on = rules.talents[id].ability
		if on ~= "" and not table.find(have.abilities, on) and not table.find(have.ultimates, on) then
			return false, "locked " .. id
		end
	end
	return true, nil
end

return Progression
