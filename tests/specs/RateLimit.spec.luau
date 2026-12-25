local RateLimit = require("../../src/shared/Core/RateLimit")

return function(T)
	T.test("rate limit: quick clicks that arrive together all count, a flood doesn't", function()
		local may = RateLimit.new(10)
		local let = 0
		for _ = 1, 50 do
			if may("a", 5) then
				let += 1
			end
		end
		T.eq(let, 10)
		T.ok(may("b", 5), "someone else isn't held up")
	end)

	T.test("rate limit: over time it never lets more through than its rate", function()
		local may = RateLimit.new(10)
		local let = 0
		for i = 0, 1000 do -- 100 requests a second for 10 s
			if may("a", i / 100) then
				let += 1
			end
		end
		T.ok(let >= 105 and let <= 110, "10 at once and 10 a second: " .. let)
	end)
end
