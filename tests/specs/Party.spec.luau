local Party = require("../../src/shared/Core/Party")
local Rng = require("../../src/shared/Core/Rng")
local rules = {}
for _, r in require("../../src/shared/Data/Generated/Town/TownRules") do
	rules[r.param] = r.value
end

-- A party led by 1 with members 1 to n.
local function party(n: number): (any, string)
	local s: any = Party.new(rules)
	assert(Party.create(s, 1) == nil)
	for id = 2, n do
		assert(Party.invite(s, 1, id, 0) == nil)
		assert(Party.accept(s, id, s.of[1], 0) == nil)
	end
	return s, s.of[1]
end

local function members(s: any, userId: number): string
	local p = Party.get(s, userId)
	return if p then table.concat(p.members, ",") else ""
end

-- Everything that must always hold.
local function check(s: any)
	for id, p in s.parties do
		assert(#p.members >= 1 and #p.members <= s.max, "party size")
		assert(table.find(p.members, p.leader), "the leader is a member")
		local seen = {}
		for _, user in p.members do
			assert(not seen[user], "twice in a party")
			seen[user] = true
			assert(s.of[user] == id, "party of a member")
		end
	end
	for user, id in s.of do
		assert(s.parties[id] and table.find(s.parties[id].members, user), "in a party that lost them")
	end
	for user, list in s.invites do
		assert(next(list), "empty invite list")
		assert(s.of[user] == nil, "invites of a member")
		for id in list do
			assert(s.parties[id], "invite to a party that is gone")
		end
	end
end

return function(T)
	T.test("party: invite, accept, and at most four", function()
		local s, id = party(4)
		T.eq(members(s, 3), "1,2,3,4")
		T.eq(Party.invite(s, 1, 5, 0), "full")
		T.eq(Party.invite(s, 1, 2, 0), "already_member")
		T.eq(Party.invite(s, 2, 5, 0), "not_leader")
		T.eq(Party.create(s, 1), "in_party")
		T.eq(Party.invite(s, 5, 1, 0), "in_party", "5 gets a party of their own, but 1 has one")
		T.eq(Party.accept(s, 6, id, 0), "no_invite")
	end)

	T.test("party: the last place goes to whoever accepts first", function()
		local s, id = party(3)
		T.eq(Party.invite(s, 1, 8, 0), nil)
		T.eq(Party.invite(s, 1, 9, 0), nil)
		T.eq(Party.accept(s, 9, id, 1), nil)
		T.eq(Party.accept(s, 8, id, 1), "full")
	end)

	T.test("party: invites run out, can be declined, and end with the party", function()
		local s, id = party(1)
		Party.invite(s, 1, 2, 0)
		T.eq(#Party.invitesFor(s, 2, 59), 1)
		T.eq(#Party.invitesFor(s, 2, 60), 0)
		T.eq(Party.accept(s, 2, id, 60), "no_invite")
		Party.invite(s, 1, 2, 60)
		Party.decline(s, 2, id)
		T.eq(Party.accept(s, 2, id, 61), "no_invite")
		Party.invite(s, 1, 2, 62)
		Party.leave(s, 1)
		T.eq(Party.accept(s, 2, id, 63), "no_invite")
		T.eq(next(s.parties), nil)
	end)

	T.test("party: leaving, kicking and handing over the lead", function()
		local s = party(4)
		T.eq(Party.handOff(s, 1, 3), nil)
		T.eq(Party.kick(s, 1, 2), "not_leader")
		T.eq(Party.kick(s, 3, 1), nil)
		T.eq(Party.kick(s, 3, 3), "yourself")
		T.eq(Party.kick(s, 3, 1), "not_member")
		T.eq(Party.handOff(s, 3, 1), "not_member")
		T.eq(members(s, 3), "2,3,4")
		Party.disconnect(s, 3)
		T.eq(Party.get(s, 2).leader, 2, "the longest-standing member leads")
		T.eq(Party.leave(s, 3), "no_party")
	end)

	T.test("party: the board shows open parties with room", function()
		local s, id = party(3)
		T.eq(Party.joinOpen(s, 9, id), "not_open")
		T.eq(Party.setOpen(s, 2, true), "not_leader")
		Party.setOpen(s, 1, true)
		T.eq(#Party.board(s), 1)
		T.eq(Party.joinOpen(s, 9, id), nil)
		T.eq(#Party.board(s), 0, "full")
		T.eq(Party.joinOpen(s, 10, id), "full")
		T.eq(Party.joinOpen(s, 10, "p99"), "no_party")
	end)

	T.test("party: a ready check needs everyone, once", function()
		local s = party(3)
		T.eq(select(2, Party.launch(s, 1, 0)), "not_ready")
		T.eq(Party.startCheck(s, 2, 0), "not_leader")
		T.eq(Party.startCheck(s, 1, 0), nil)
		T.eq(Party.startCheck(s, 1, 1), "already_checking")
		Party.answer(s, 2, true, 5)
		T.eq(select(2, Party.launch(s, 1, 6)), "not_ready")
		Party.answer(s, 3, true, 7)
		T.eq(select(2, Party.launch(s, 2, 8)), "not_leader")
		local who = Party.launch(s, 1, 8)
		T.eq(table.concat(who :: any, ","), "1,2,3")
		T.eq(select(2, Party.launch(s, 1, 8)), "not_ready", "used up")
	end)

	T.test("party: no, too late or a changed group ends the check", function()
		local s = party(3)
		Party.startCheck(s, 1, 0)
		Party.answer(s, 2, false, 1)
		T.eq(Party.checkState(Party.get(s, 1), 1), "none")
		Party.startCheck(s, 1, 2)
		T.eq(Party.checkState(Party.get(s, 1), 32), "expired")
		T.eq(Party.answer(s, 2, true, 32), "no_check")
		T.eq(Party.startCheck(s, 1, 33), nil, "ask again")
		Party.answer(s, 2, true, 34)
		Party.answer(s, 3, true, 34)
		Party.invite(s, 1, 4, 35)
		Party.accept(s, 4, s.of[1], 36)
		T.eq(select(2, Party.launch(s, 1, 37)), "not_ready", "4 never agreed")
	end)

	T.test("party: a player alone is ready at once", function()
		local s = party(1)
		Party.startCheck(s, 1, 0)
		T.eq(#(Party.launch(s, 1, 0) :: any), 1)
	end)

	T.test("party: 40,000 random actions keep every party valid", function()
		local rng = Rng.new(17)
		local s: any = Party.new(rules)
		local launches = 0
		for now = 1, 40000 do
			local a, b, id = rng:int(1, 9), rng:int(1, 9), "p" .. math.max(1, s.nextId - rng:int(1, 6))
			local roll = rng:int(1, 12)
			if roll == 1 then
				Party.create(s, a)
			elseif roll <= 3 then
				Party.invite(s, a, b, now)
			elseif roll <= 5 then
				Party.accept(s, a, id, now)
			elseif roll == 6 then
				Party.decline(s, a, id)
			elseif roll == 7 then
				if rng:int(1, 2) == 1 then
					Party.leave(s, a)
				else
					Party.disconnect(s, a)
				end
			elseif roll == 8 then
				Party.kick(s, a, b)
			elseif roll == 9 then
				Party.handOff(s, a, b)
			elseif roll == 10 then
				Party.setOpen(s, a, true)
				Party.joinOpen(s, b, id)
			elseif roll == 11 then
				Party.startCheck(s, a, now)
			else
				for user = 1, 9 do
					Party.answer(s, user, rng:int(1, 9) > 1, now)
				end
				if Party.launch(s, a, now) then
					launches += 1
				end
			end
			check(s)
		end
		T.ok(launches > 100, "launches: " .. launches)
	end)
end
