--!strict
-- Opening, saving and closing players' progress (D-046). Pure: the stores, the clock and waiting are handed in, so the
-- tests run it on a stand-in that fails on purpose (tests/FakeStore). Services/SaveService gives it the real ones.
--
-- A visit is one player's stay on one server. Everything goes through the changes in Core/SaveRecord.
local Profile = require("./Profile")
local SaveRecord = require("./SaveRecord")

local Saves = {}

-- update: like UpdateAsync, but returns false when it failed. `change` may run more than once and must not wait.
export type Store = {
	update: (key: string, change: (any) -> any?, userId: number?) -> boolean,
	remove: (key: string) -> boolean,
}

export type Env = {
	players: Store,
	raids: Store,
	deals: Store,
	now: () -> number, -- seconds, the same on every server
	wait: (number) -> (),
	newId: () -> string,
	log: (string) -> (),
	db: Profile.Db,
}

export type Visit = {
	id: string,
	userId: number,
	state: "open" | "closing" | "closed" | "lost", -- lost: another server took over
	profile: Profile.Profile, -- as it was opened; later on, the last one given to Saves.save
	new: boolean, -- nothing was saved for this player before
	aside: { Profile.Aside },
	wanted: number, -- counts the calls to save
	saved: number, -- the last one that arrived
	savedAt: number,
	busy: boolean,
}

-- Why a player's progress can't be opened.
export type Why = "busy" | "newer" | "broken" | "unavailable" | "left"

local TRIES = 4 -- for one request, waiting 1, 2 and 4 s in between
local LOCKED_WAIT_S = 3

local function playerKey(userId: number): string
	return "player_" .. userId
end

local function raidKey(raidId: string): string
	return "raid_" .. raidId
end

-- One change, tried a few times. `run` sets what the caller wants to know; the last run is the one that counted.
local function change(
	env: Env,
	store: Store,
	key: string,
	run: (any) -> any?,
	userId: number?,
	tries: number
): boolean
	for try = 1, tries do
		if store.update(key, run, userId) then
			return true
		end
		if try < tries then
			env.wait(2 ^ (try - 1))
		end
	end
	return false
end

-- Write what the visit wants saved now. Every save goes through here, one at a time.
local function write(env: Env, v: Visit, release: boolean, tries: number): boolean
	while v.busy do
		env.wait(0.05)
	end
	if v.state == "lost" or v.state == "closed" then
		return false
	end
	v.busy = true
	local wanted: number, profile: Profile.Profile?, aside = v.wanted, v.profile, v.aside
	local ok, why = Profile.validate(profile, env.db)
	if not ok then
		-- a bug somewhere: keep all of it that makes sense
		local mended, more, still = Profile.repair(v.profile, env.db, v.aside)
		env.log(
			`progress of {v.userId} was wrong ({why}); {if mended then "repaired" else `not saved: {still}`}`
		)
		profile, aside = mended, more
	end
	local status: SaveRecord.Status = "ok"
	local arrived = change(env, env.players, playerKey(v.userId), function(raw)
		local out
		out, status = SaveRecord.write(raw, v.id, env.now(), profile, aside, release)
		return out
	end, v.userId, tries)
	v.busy = false
	if not arrived then
		return false
	elseif status ~= "ok" then
		v.state = "lost"
		env.log(`another server has taken over the progress of {v.userId}`)
		return false
	end
	if release then
		v.state = "closed"
	end
	v.savedAt = env.now()
	if profile == nil then
		return false
	end
	v.saved = math.max(v.saved, wanted)
	return true
end

-- Save this profile. True once it, or a later one, has arrived.
function Saves.save(env: Env, v: Visit, profile: Profile.Profile): boolean
	if v.state ~= "open" then
		return false
	end
	v.profile = profile
	v.wanted += 1
	local mine = v.wanted
	while v.busy do
		env.wait(0.05)
	end
	return v.saved >= mine or write(env, v, false, TRIES)
end

-- The last save, and let go. `giveUp` says when to stop trying; the lock then runs out by itself.
function Saves.close(env: Env, v: Visit, profile: Profile.Profile, giveUp: () -> boolean): boolean
	if v.state ~= "open" then
		return false
	end
	v.state = "closing"
	v.profile = profile
	v.wanted += 1
	repeat
		if write(env, v, true, 1) then
			return true
		end
		if v.state ~= "closing" then
			return false
		end
		env.wait(2)
	until giveUp()
	env.log(`the last save of {v.userId} did not arrive`)
	return false
end

-- Give back what a crashed raid still has of theirs, unless someone carried it out (D-007).
local function comeBack(env: Env, raw: Profile.Profile): Profile.Profile?
	local p = raw
	for _, raidId in Profile.raidsOf(raw) do
		local uids = {}
		for uid, item: any in p.items do
			if type(item) == "table" and item.raid == raidId then
				table.insert(uids, uid)
			end
		end
		local left: { [string]: number } = {}
		if #uids > 0 then
			local ok = change(env, env.raids, raidKey(raidId), function(record)
				local out
				out, left = SaveRecord.takeBack(record, uids)
				return out
			end, nil, TRIES)
			if not ok then
				return nil
			end
		end
		p = Profile.unmark(p, raidId, left)
	end
	return p
end

-- Deals between players ------------------------------------------------------------------------------
--
-- Two saves can't be written as one, so a trade goes in three steps:
--   1. both saves get their half of the deal written in; nothing has changed hands;
--   2. the record of the deal says "done": from this one write on it has happened, before it nothing has;
--   3. both players get what was agreed, and their saves say so.
-- Whatever breaks, the next one to open a save with a deal in it asks the record. If there is none, they call the deal
-- off right there, and step 2 can't happen any more. So both saves always come to the same answer.

local function dealKey(id: string): string
	return "deal_" .. id
end

-- nil: the store didn't answer, so nobody knows.
local function decide(env: Env, id: string, want: "done" | "off"): ("done" | "off")?
	local how: "done" | "off" = want
	local ok = change(env, env.deals, dealKey(id), function(raw)
		local out
		out, how = SaveRecord.decide(raw, want, env.now())
		return out
	end, nil, TRIES)
	return if ok then how else nil
end

-- One player of a trade. `get` and `set` reach the profile the server plays with, `save` saves it and waits.
export type Party = {
	get: () -> Profile.Profile,
	set: (Profile.Profile) -> (),
	save: () -> boolean,
}

-- Carry out a trade. `halves` are the two profiles with their half written in (Profile.sign). Nothing else may change
-- the players' things until it returns. "unknown": the store stopped answering at the worst moment; both must leave,
-- with the deal still in their saves, and learn how it went when they come back.
function Saves.deal(
	env: Env,
	id: string,
	parties: { Party },
	halves: { Profile.Profile }
): "done" | "off" | "unknown"
	for i, p in parties do
		p.set(halves[i])
	end
	local signed = true
	for _, p in parties do
		signed = signed and p.save()
	end
	-- not both signed: nobody will ever write "done", so it is off without asking
	local how = if signed then decide(env, id, "done") else "off"
	if how == nil then
		return "unknown"
	end
	for _, p in parties do
		p.set(Profile.finishDeal(p.get(), env.db, how == "done"))
	end
	local settled = true
	for _, p in parties do
		settled = p.save() and settled
	end
	if settled and signed then
		env.deals.remove(dealKey(id)) -- nobody can ask about it any more
	end
	return how
end

-- Open a player's progress for a visit to this server. Waits while another server still has it, and takes over once
-- that one has been silent for too long. `giveUp` is asked between tries. `raidId`: the raid this server runs, if the
-- player was sent here for it; its marks stay.
function Saves.open(env: Env, userId: number, giveUp: () -> boolean, raidId: string?): (Visit?, Why?)
	local id, p = env.newId(), env.db.p
	local key = playerKey(userId)
	local stored: any = nil
	local status: SaveRecord.Status = "ok"
	local begun, failed = env.now(), 0
	local why: Why? = nil :: Why?

	local function letGo()
		change(env, env.players, key, function(raw)
			return (SaveRecord.write(raw, id, env.now(), nil, nil, true))
		end, userId, 2)
	end

	repeat
		local arrived = env.players.update(key, function(raw)
			local out
			out, status = SaveRecord.open(raw, id, env.now(), p.lock_stale_s, Profile.VERSION)
			stored = out
			return out
		end, userId)
		if arrived and status == "ok" then
			break
		elseif arrived and status == "newer" then
			return nil, "newer"
		elseif giveUp() then
			why = "left" :: Why
		elseif arrived then
			failed = 0
			-- whatever the other server is, its lock has run out by then
			if env.now() - begun > p.lock_stale_s + 2 * LOCKED_WAIT_S then
				why = "busy" :: Why
			else
				env.wait(LOCKED_WAIT_S)
			end
		else
			failed += 1
			if failed >= TRIES then
				why = "unavailable" :: Why
			else
				env.wait(2 ^ (failed - 1))
			end
		end
	until why ~= nil
	if why ~= nil then
		letGo() -- a try we were told had failed may have taken the lock
		return nil, why :: Why
	end

	local profile: Profile.Profile? = Profile.new(userId, env.db)
	local aside: { Profile.Aside } = stored.aside or {}
	local new = stored.profile == nil
	if not new then
		local current, bad = Profile.migrate(stored.profile)
		if current and type(current.items) == "table" and type(current.stash) == "table" then
			local deal: any = current.deal
			if deal ~= nil then
				local known = type(deal) == "table" and type(deal.id) == "string"
				local how = if known then decide(env, deal.id, "off") else "off"
				if how == nil then
					letGo()
					return nil, "unavailable"
				end
				current = Profile.endDeal(current, how == "done")
			end
			if current.activeRaid ~= raidId or raidId == nil then
				local back = comeBack(env, current)
				if back == nil then
					letGo()
					return nil, "unavailable"
				end
				current = back
			end
			profile, aside, bad = Profile.repair(current :: Profile.Profile, env.db, aside)
			if #aside > #(stored.aside or {}) then
				env.log(
					`{#aside} parts of the progress of {userId} can't be used by this version and are kept aside`
				)
			end
		else
			profile = nil
		end
		if profile == nil or profile.userId ~= userId then
			-- never write over it: someone has to look at it
			env.log(`the progress of {userId} can't be read: {bad or "damaged"}`)
			letGo()
			return nil, "broken"
		end
	end
	if giveUp() then
		letGo()
		return nil, "left"
	end
	return {
		id = id,
		userId = userId,
		state = "open" :: any,
		profile = profile :: Profile.Profile,
		new = new,
		aside = aside,
		wanted = 0,
		saved = 0,
		savedAt = env.now(),
		busy = false,
	},
		nil
end

-- Claim what someone carries out that came from other players (Core/RaidClaims). Returns the ids they can't keep: all of
-- them if the store didn't answer, because then the owners may get them back.
function Saves.claim(env: Env, raidId: string, need: { [string]: number }): { [string]: boolean }
	local refused: { [string]: boolean } = {}
	local ok = change(env, env.raids, raidKey(raidId), function(record)
		local out
		out, refused = SaveRecord.claim(record, need)
		return out
	end, nil, TRIES)
	if not ok then
		refused = {}
		for uid in need do
			refused[uid] = true
		end
	end
	return refused
end

-- Nobody can ask about this raid any more.
function Saves.forgetRaid(env: Env, raidId: string)
	env.raids.remove(raidKey(raidId))
end

return Saves
