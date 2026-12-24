local Rng = require("../../src/shared/Core/Rng")

return function(T)
	T.test("rng is deterministic per seed", function()
		local a, b = Rng.new(42), Rng.new(42)
		for _ = 1, 100 do
			T.eq(a:next(), b:next())
		end
		T.ok(Rng.new(1):next() ~= Rng.new(2):next(), "different seeds differ")
	end)
	T.test("rng ints stay in range and cover it", function()
		local r = Rng.new(7)
		local seen = {}
		for _ = 1, 5000 do
			local v = r:int(1, 6)
			T.ok(v >= 1 and v <= 6, "out of range: " .. v)
			seen[v] = true
		end
		for i = 1, 6 do
			T.ok(seen[i], "never rolled " .. i)
		end
	end)
	T.test("rng floats are roughly uniform", function()
		local r = Rng.new(99)
		local sum = 0
		for _ = 1, 20000 do
			local v = r:next()
			T.ok(v >= 0 and v < 1)
			sum += v
		end
		T.ok(math.abs(sum / 20000 - 0.5) < 0.01, "mean " .. sum / 20000)
	end)
end
