local Layout = require("../../src/shared/Core/Layout")
local Perils = require("../../src/shared/Core/Perils")
local Rng = require("../../src/shared/Core/Rng")
local W = "../../src/shared/Data/Generated/"
local shrines = require(W .. "Raid/Shrines") :: any
local chests = require(W .. "Raid/ChestPerils") :: any
local rules = Layout.rules(
	require(W .. "World/LayoutRules") :: any,
	require(W .. "World/LayoutKinds") :: any,
	require(W .. "World/LayoutPacks") :: any
)

local function floor(seed: number, size: number): Layout.Layout
	return Layout.generate(seed, { width = size, height = size, parties = 4, rules = rules, stairs = true })
end

return function(T)
	T.test(
		"shrines: every floor has all of them, one to a room, never where something else stands",
		function()
			local want = 0
			for _, s in shrines do
				want += s.per_floor
			end
			for seed = 1, 60 do
				local l = floor(seed, 8)
				local placed = Perils.shrines(seed, l, shrines)
				T.eq(#placed, want, "seed " .. seed)
				local used = {}
				for _, p in placed do
					local kind = l.rooms[p.room].kind
					T.ok(kind == "combat" or kind == "loot" or kind == "shrine", "stands in " .. kind)
					T.ok(not used[p.room], "two in one room")
					used[p.room] = true
					for _, s in l.spawns do
						T.ok(Layout.hops(l, s)[p.room] >= 2, "right beside an entrance")
					end
				end
			end
		end
	)

	T.test("shrines: the beginners' floor gets a healing one and a way to bring a friend back", function()
		local few = Perils.only(shrines, { sh_mending = 1, sh_return = 1 })
		for seed = 1, 60 do
			local kinds = {}
			for _, p in Perils.shrines(seed, floor(seed, 5), few) do
				table.insert(kinds, p.shrine.kind)
			end
			table.sort(kinds)
			T.eq(table.concat(kinds, " "), "heal return", "seed " .. seed)
		end
		T.eq(Perils.only(shrines, nil), shrines)
	end)

	T.test("shrines: the two Shrines of Return are far from each other", function()
		for seed = 1, 60 do
			local l = floor(seed, 8)
			local at = {}
			for _, p in Perils.shrines(seed, l, shrines) do
				if p.shrine.kind == "return" then
					table.insert(at, p.room)
				end
			end
			T.eq(#at, 2)
			T.ok(Layout.apart(l, at[1], at[2]) >= 2, "seed " .. seed)
		end
	end)

	T.test("shrines: a seed always gives the same ones, and a small map takes what fits", function()
		local l = floor(9, 8)
		local a, b = Perils.shrines(9, l, shrines), Perils.shrines(9, l, shrines)
		for i, p in a do
			T.eq(p.room, b[i].room)
			T.eq(p.shrine.id, b[i].shrine.id)
		end
		for seed = 1, 20 do
			Perils.shrines(seed, floor(seed, 4), shrines)
		end
	end)

	T.test("chests: the shares are those of the table, and large ones are riskier", function()
		local rng = Rng.new(5)
		local n = 40000
		local function share(large: boolean): { [string]: number }
			local count: { [string]: number } = {}
			for _ = 1, n do
				local p = Perils.chest(rng, chests, large, false)
				count[p.id] = (count[p.id] or 0) + 1
			end
			return count
		end
		local small, large = share(false), share(true)
		local totalSmall, totalLarge = 0, 0
		for _, p in chests do
			totalSmall += p.weight_small
			totalLarge += p.weight_large
		end
		for _, p in chests do
			T.ok(math.abs(small[p.id] / n - p.weight_small / totalSmall) < 0.01, p.id)
			T.ok(math.abs(large[p.id] / n - p.weight_large / totalLarge) < 0.01, p.id)
		end
		T.ok(large.none < small.none)
	end)

	T.test("chests: one where people arrive is always ordinary", function()
		local rng = Rng.new(6)
		for _ = 1, 500 do
			T.eq(Perils.chest(rng, chests, true, true).id, "none")
		end
	end)

	T.test("chests: darts reach those in front, not behind or well aside", function()
		local darts
		for _, p in chests do
			if p.id == "darts" then
				darts = p
			end
		end
		T.ok(Perils.inDarts(darts, 1.5, 0))
		T.ok(Perils.inDarts(darts, 4, 1.5))
		T.ok(not Perils.inDarts(darts, -1, 0))
		T.ok(not Perils.inDarts(darts, 1, 2.5), "a side step is enough")
		T.ok(not Perils.inDarts(darts, darts.reach_m + 1, 0))
	end)
end
