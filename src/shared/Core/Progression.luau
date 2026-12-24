--!strict
-- Class levels (SPEC_CLASSES section 6): XP from raids, what each level unlocks, and which loadouts a
-- player may take. Every unlock is a sidegrade: the number of slots never depends on level. Pure: no
-- Roblox services. The hub and the raid server both call Progression.validLoadout.
local Abilities = require("./Abilities")
local Profile = require("./Profile")

local Progression = {}

type Unlock = { level: number, unlock: string }

export type Db = {
	p: { [string]: number }, -- xp_rules.csv
	curve: { number }, -- XP from each level to the next; 0 at the cap
	enemyXp: { [string]: number },
	classes: { [string]: any },
	rules: Abilities.Rules,
	unlocks: { [string]: { Unlock } }, -- by class, lowest level first
}

-- What one player did in a raid that ended for them. Don't build one for a crashed raid (D-007).
export type RaidSummary = {
	extracted: boolean,
	seconds: number, -- how long they were alive in the raid
	kills: { [string]: number }, -- enemy id -> how many
}

export type LevelUp = { classId: string, level: number, unlocked: { string } }

-- Build the lookups from the generated tables: Classes/XpRules, XpCurve, Unlocks and Classes,
-- Enemies/Enemies, and the rules from Abilities.rules.
function Progression.db(
	ruleRows: { any },
	curveRows: { any },
	unlockRows: { any },
	classRows: { any },
	enemyRows: { any },
	rules: Abilities.Rules
): Db
	local db: Db = { p = {}, curve = {}, enemyXp = {}, classes = {}, rules = rules, unlocks = {} }
	for _, r in ruleRows do
		db.p[r.param] = r.value
	end
	for _, r in curveRows do
		db.curve[r.level] = r.xp_to_next
	end
	for _, c in classRows do
		db.classes[c.id] = c
		db.unlocks[c.id] = {}
	end
	for _, r in unlockRows do
		table.insert(db.unlocks[r.class], { level = r.level, unlock = r.unlock })
	end
	for _, list in db.unlocks do
		table.sort(list, function(a: Unlock, b: Unlock)
			return if a.level == b.level then a.unlock < b.unlock else a.level < b.level
		end)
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
	local now = profile.classes[classId] or { level = 1, xp = 0 } -- a class added after the last save
	local level, have = now.level, now.xp + xp
	local events: { LevelUp } = {}
	while level < #db.curve and have >= db.curve[level] do
		have -= db.curve[level]
		level += 1
		local new = {}
		for _, u in db.unlocks[classId] do
			if u.level == level then
				table.insert(new, u.unlock)
			end
		end
		table.insert(events, { classId = classId, level = level, unlocked = new })
	end
	if level >= #db.curve then
		have = 0
	end
	local p = table.clone(profile)
	p.classes = table.clone(profile.classes)
	p.classes[classId] = { level = level, xp = have }
	return p, events, nil
end

-- Everything a class has at a level, in the order it was unlocked.
function Progression.unlocked(
	classId: string,
	level: number,
	db: Db
): { abilities: { string }, ultimates: { string }, perks: { string } }
	local out = { abilities = {}, ultimates = {}, perks = {} }
	for _, u in db.unlocks[classId] or {} do
		if u.level <= level then
			local a = db.rules.abilities[u.unlock]
			local list = if a == nil
				then out.perks
				elseif a.slot == "ultimate" then out.ultimates
				else out.abilities
			table.insert(list, u.unlock)
		end
	end
	return out
end

-- May a class at this level take these abilities, perks and ultimate into a raid? Empty slots are fine.
function Progression.validLoadout(
	classId: string,
	level: number,
	abilities: { string },
	perks: { string },
	ultimate: string?,
	db: Db
): (boolean, string?)
	local class = db.classes[classId]
	if class == nil then
		return false, "unknown class: " .. tostring(classId)
	end
	local rules = db.rules
	local problem = Abilities.checkLoadout(abilities, rules.abilities, classId, class.ability_slots)
		or Abilities.checkLoadout(perks, rules.perks, classId, class.perk_slots)
		or Abilities.checkUltimate(ultimate, rules, classId)
	if problem then
		return false, problem
	end
	local have = Progression.unlocked(classId, level, db)
	local paths, pathCount = {}, 0
	local function check(ids: { string }, open: { string }, rows: { [string]: any }): string?
		for _, id in ids do
			if table.find(open, id) == nil then
				return "locked " .. id
			end
			local path = rows[id].path
			if path ~= "any" and not paths[path] then
				paths[path] = true
				pathCount += 1
			end
		end
		return nil
	end
	problem = check(abilities, have.abilities, rules.abilities)
		or check(perks, have.perks, rules.perks)
		or check({ ultimate :: any }, have.ultimates, rules.abilities)
	if problem == nil and pathCount > rules.p.max_paths then
		problem = "too many paths"
	end
	return problem == nil, problem
end

return Progression
