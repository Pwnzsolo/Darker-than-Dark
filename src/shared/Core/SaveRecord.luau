--!strict
-- What lies in the DataStores, and every change made to it (D-046). Pure: each function takes the stored value and
-- returns the new one, or nil to leave it alone, and is meant to run inside UpdateAsync. So two servers can never both
-- win, and running a change twice (Roblox may do that, and we retry) does no harm.
--
-- One record per player: the profile with a lock. Only the visit that holds the lock may write. A server renews it with
-- every save; when it has been silent for `lock_stale_s` another server may take over.
--
-- One record per raid, only written when needed: who may still have an item that went into the raid. A server that lets
-- someone carry out another player's item claims it here first. A server that gives a player their gear back after a
-- crash takes it back here first. Whoever comes first gets it, the other goes without.
--
-- One record per trade between players: whether it went through. It is decided once and never changes (Saves.deal).
local SaveRecord = {}

SaveRecord.FORMAT = 1

export type Lock = { visit: string, at: number }

export type Player = {
	format: number,
	profile: any?, -- Core/Profile, of any version up to the current one
	aside: { any }?, -- Profile.Aside
	lock: Lock?,
	last: string?, -- the visit that let go of it last
	savedAt: number?,
}

export type Raid = {
	left: { [string]: number }, -- units that may still go back to the owner; 0: carried out by someone else
	back: { [string]: boolean }, -- given back to the owner: nobody else may have it any more
}

export type Deal = { how: "done" | "off", at: number }

export type Status = "ok" | "locked" | "newer" | "lost"

local function copy(raw: any): any
	return if raw then table.clone(raw) else { format = SaveRecord.FORMAT }
end

-- Take the lock for this visit. Refused while another one holds it, or when a newer version of the game wrote it.
function SaveRecord.open(
	raw: Player?,
	visit: string,
	now: number,
	staleS: number,
	version: number
): (Player?, Status)
	if raw then
		local saved = raw.profile
		local made = if type(saved) == "table" then saved.version else nil
		if raw.format > SaveRecord.FORMAT or (type(made) == "number" and made > version) then
			return nil, "newer"
		end
		local lock = raw.lock
		if lock and lock.visit ~= visit and now - lock.at < staleS then
			return nil, "locked"
		end
	end
	local out = copy(raw)
	out.lock = { visit = visit, at = now }
	return out, "ok"
end

-- Save, and keep the lock or let go of it. Without a profile only the lock changes. "lost": another server took over,
-- and its data is newer than ours.
function SaveRecord.write(
	raw: Player?,
	visit: string,
	now: number,
	profile: any?,
	aside: { any }?,
	release: boolean
): (Player?, Status)
	local lock = raw and raw.lock
	if raw == nil or lock == nil or lock.visit ~= visit then
		-- our last save may have arrived although we were told it failed
		local done = release and raw ~= nil and lock == nil and raw.last == visit
		return nil, if done then "ok" else "lost"
	end
	local out = copy(raw)
	if profile then
		out.profile, out.savedAt = profile, now
		out.aside = if aside and #aside > 0 then aside else nil
	end
	if release then
		out.lock, out.last = nil, visit
	else
		out.lock = { visit = visit, at = now }
	end
	return out, "ok"
end

local function raidCopy(raw: Raid?): Raid
	return {
		left = if raw and raw.left then table.clone(raw.left) else {},
		back = if raw and raw.back then table.clone(raw.back) else {},
	}
end

-- Someone is about to keep things that came from other players: `left` says what those players may still get back.
-- Returns the ids that went back to their owner already; those can't be kept.
function SaveRecord.claim(raw: Raid?, left: { [string]: number }): (Raid, { [string]: boolean })
	local out = raidCopy(raw)
	local refused = {}
	for uid, units in left do
		if out.back[uid] then
			refused[uid] = true
		else
			out.left[uid] = math.min(units, out.left[uid] or math.huge)
		end
	end
	return out, refused
end

-- The raid's server is gone and the owner is back: these go back to them, as far as nobody carried them out.
function SaveRecord.takeBack(raw: Raid?, uids: { string }): (Raid, { [string]: number })
	local out = raidCopy(raw)
	local left = {}
	for _, uid in uids do
		left[uid] = out.left[uid]
		out.back[uid] = true
	end
	return out, left
end

-- Decide a trade, unless that has been done already. Returns what it is now.
function SaveRecord.decide(raw: Deal?, want: "done" | "off", now: number): (Deal?, "done" | "off")
	if raw then
		return nil, raw.how
	end
	return { how = want, at = now }, want
end

return SaveRecord
