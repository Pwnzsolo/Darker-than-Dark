local Matchmaker = require("../../src/shared/Core/Matchmaker")
local RULES = { raid_parties = 4, queue_wait_s = 25 }

return function(T)
	T.test("queue: four parties start at once, the fifth waits for the next raid", function()
		local s = Matchmaker.new(RULES)
		for i = 1, 5 do
			T.eq(Matchmaker.join(s, { i * 10, i * 10 + 1 }, i), nil)
		end
		local match = Matchmaker.take(s, 5) :: any
		T.eq(#match, 4)
		T.eq(match[1].members[1], 10, "first come, first served")
		T.eq(#s.line, 1)
		T.eq(Matchmaker.take(s, 6), nil, "the fifth is on its own")
		T.eq(Matchmaker.left(s, 6), 24)
	end)

	T.test("queue: a lone party goes in once it has waited long enough", function()
		local s = Matchmaker.new(RULES)
		T.eq(Matchmaker.left(s, 0), nil)
		T.eq(Matchmaker.take(s, 0), nil)
		Matchmaker.join(s, { 1 }, 100)
		Matchmaker.join(s, { 2, 3 }, 110)
		T.eq(Matchmaker.take(s, 124.9), nil)
		T.eq(#(Matchmaker.take(s, 125) :: any), 2, "with whoever joined meanwhile")
		T.eq(#s.line, 0)
	end)

	T.test("queue: nobody is in line twice, and one member leaving takes the party out", function()
		local s = Matchmaker.new(RULES)
		T.eq(Matchmaker.join(s, {}, 0), "nobody")
		Matchmaker.join(s, { 1, 2 }, 0)
		T.eq(Matchmaker.join(s, { 2 }, 1), "already_queued")
		T.eq(#(Matchmaker.leave(s, 2) :: any), 2)
		T.eq(Matchmaker.leave(s, 1), nil)
		T.eq(Matchmaker.join(s, { 1 }, 2), nil)
	end)
end
