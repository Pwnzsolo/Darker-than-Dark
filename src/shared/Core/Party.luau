--!strict
-- Parties for the raid gate (K-17): form one, invite, join, leave, kick, hand over the lead, and a ready
-- check. Pure: no Roblox services. The town server owns one State for its players; the functions change
-- it in place and return nil when they worked, or why not. Times are seconds from any one clock.
--
-- A player is in at most one party. The leader is always a member. Any change of members cancels a
-- running ready check, so nobody is taken into a raid with a group they didn't agree to.
local Party = {}

export type Check = { ends: number, ready: { [number]: boolean } }

export type Party = {
	id: string,
	leader: number,
	members: { number }, -- in the order they joined
	open: boolean, -- anyone may join from the party board
	check: Check?,
}

export type State = {
	max: number,
	inviteS: number,
	checkS: number,
	nextId: number,
	parties: { [string]: Party },
	of: { [number]: string }, -- userId -> party id
	invites: { [number]: { [string]: number } }, -- userId -> party id -> when it runs out
}

-- `rules` is town_rules.csv as param -> value (Merchant.Db.rules).
function Party.new(rules: { [string]: number }): State
	return {
		max = rules.party_max,
		inviteS = rules.invite_s,
		checkS = rules.ready_check_s,
		nextId = 1,
		parties = {},
		of = {},
		invites = {},
	}
end

function Party.get(s: State, userId: number): Party?
	local id = s.of[userId]
	return if id then s.parties[id] else nil
end

local function led(s: State, userId: number): (Party?, string?)
	local party = Party.get(s, userId)
	if party == nil then
		return nil, "no_party"
	elseif party.leader ~= userId then
		return nil, "not_leader"
	end
	return party, nil
end

local function add(s: State, party: Party, userId: number)
	table.insert(party.members, userId)
	party.check = nil
	s.of[userId] = party.id
	s.invites[userId] = nil
end

local function remove(s: State, party: Party, userId: number)
	table.remove(party.members, assert(table.find(party.members, userId)))
	party.check = nil
	s.of[userId] = nil
	if #party.members == 0 then
		s.parties[party.id] = nil
		for user, list in s.invites do
			list[party.id] = nil
			if next(list) == nil then
				s.invites[user] = nil
			end
		end
	elseif party.leader == userId then
		party.leader = party.members[1] -- who has been there longest
	end
end

function Party.create(s: State, userId: number): string?
	if s.of[userId] then
		return "in_party"
	end
	local party: Party = { id = "p" .. s.nextId, leader = userId, members = {}, open = false, check = nil }
	s.nextId += 1
	s.parties[party.id] = party
	add(s, party, userId)
	return nil
end

-- Leader only. A player without a party gets one first.
function Party.invite(s: State, from: number, to: number, now: number): string?
	if from == to then
		return "yourself"
	elseif s.of[from] == nil then
		Party.create(s, from)
	end
	local party, why = led(s, from)
	if party == nil then
		return why
	elseif s.of[to] == party.id then
		return "already_member"
	elseif s.of[to] ~= nil then
		return "in_party"
	elseif #party.members >= s.max then
		return "full"
	end
	s.invites[to] = s.invites[to] or {}
	s.invites[to][party.id] = now + s.inviteS
	return nil
end

-- The parties that want this player, soonest to run out first.
function Party.invitesFor(s: State, userId: number, now: number): { Party }
	local list = s.invites[userId] or {}
	local out: { Party } = {}
	for id, ends in list do
		if now < ends then
			table.insert(out, s.parties[id])
		end
	end
	table.sort(out, function(a: Party, b: Party): boolean
		return if list[a.id] == list[b.id] then a.id < b.id else list[a.id] < list[b.id]
	end)
	return out
end

local function join(s: State, userId: number, party: Party): string?
	if s.of[userId] then
		return "in_party"
	elseif #party.members >= s.max then
		return "full"
	end
	add(s, party, userId)
	return nil
end

function Party.accept(s: State, userId: number, partyId: string, now: number): string?
	local ends = (s.invites[userId] or {})[partyId]
	if ends == nil or now >= ends then
		return "no_invite"
	end
	return join(s, userId, s.parties[partyId])
end

function Party.decline(s: State, userId: number, partyId: string)
	local list = s.invites[userId]
	if list then
		list[partyId] = nil
		if next(list) == nil then
			s.invites[userId] = nil
		end
	end
end

-- The party board ----------------------------------------------------------------------------------

function Party.setOpen(s: State, userId: number, open: boolean): string?
	local party, why = led(s, userId)
	if party == nil then
		return why
	end
	party.open = open
	return nil
end

-- Open parties with room, oldest first.
function Party.board(s: State): { Party }
	local out: { Party } = {}
	for _, party in s.parties do
		if party.open and #party.members < s.max then
			table.insert(out, party)
		end
	end
	table.sort(out, function(a: Party, b: Party): boolean
		return #a.id < #b.id or (#a.id == #b.id and a.id < b.id)
	end)
	return out
end

function Party.joinOpen(s: State, userId: number, partyId: string): string?
	local party = s.parties[partyId]
	if party == nil then
		return "no_party"
	elseif not party.open then
		return "not_open"
	end
	return join(s, userId, party)
end

-- Leaving ------------------------------------------------------------------------------------------

function Party.leave(s: State, userId: number): string?
	local party = Party.get(s, userId)
	if party == nil then
		return "no_party"
	end
	remove(s, party, userId)
	return nil
end

-- A player left the game: out of their party, and their invites are gone.
function Party.disconnect(s: State, userId: number)
	Party.leave(s, userId)
	s.invites[userId] = nil
end

function Party.kick(s: State, by: number, userId: number): string?
	local party, why = led(s, by)
	if party == nil then
		return why
	elseif by == userId then
		return "yourself"
	elseif s.of[userId] ~= party.id then
		return "not_member"
	end
	remove(s, party, userId)
	return nil
end

function Party.handOff(s: State, by: number, to: number): string?
	local party, why = led(s, by)
	if party == nil then
		return why
	elseif s.of[to] ~= party.id then
		return "not_member"
	end
	party.leader = to
	return nil
end

-- Ready check for the raid gate --------------------------------------------------------------------

-- "none", "waiting", "ready" (everyone said yes) or "expired".
function Party.checkState(party: Party, now: number): string
	local check = party.check
	if check == nil then
		return "none"
	end
	for _, member in party.members do
		if not check.ready[member] then
			return if now >= check.ends then "expired" else "waiting"
		end
	end
	return "ready"
end

-- The leader asks, and counts as ready. A player on their own is ready at once.
function Party.startCheck(s: State, userId: number, now: number): string?
	local party, why = led(s, userId)
	if party == nil then
		return why
	elseif Party.checkState(party, now) == "waiting" then
		return "already_checking"
	end
	party.check = { ends = now + s.checkS, ready = { [userId] = true } }
	return nil
end

-- Saying no ends the check for everyone.
function Party.answer(s: State, userId: number, yes: boolean, now: number): string?
	local party = Party.get(s, userId)
	if party == nil then
		return "no_party"
	elseif Party.checkState(party, now) ~= "waiting" then
		return "no_check"
	end
	if yes then
		assert(party.check).ready[userId] = true
	else
		party.check = nil
	end
	return nil
end

-- Take the party through the gate: the members to queue, or nil and why not. Uses the check up, so
-- one check can't start two raids. Queue the players in the same step, before anything can yield.
function Party.launch(s: State, userId: number, now: number): ({ number }?, string?)
	local party, why = led(s, userId)
	if party == nil then
		return nil, why
	elseif Party.checkState(party, now) ~= "ready" then
		return nil, "not_ready"
	end
	party.check = nil
	return table.clone(party.members), nil
end

return Party
