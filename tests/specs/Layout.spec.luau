local Layout = require("../../src/shared/Core/Layout")
local W = "../../src/shared/Data/Generated/World/"
local rules =
	Layout.rules(require(W .. "LayoutRules"), require(W .. "LayoutKinds"), require(W .. "LayoutPacks"))

local SEEDS = 1000
local SIZES = { { 4, 4 }, { 5, 4 }, { 5, 5 }, { 6, 6 }, { 8, 8 } }

local function make(seed: number, w: number?, h: number?, parties: number?, extra: any?)
	local params: any = { width = w or 4, height = h or 4, parties = parties or 4, rules = rules }
	for k, v in extra or {} do
		params[k] = v
	end
	return Layout.generate(seed, params)
end

-- Seeds 1 to 1,000 cycling through the grid sizes and 1 to 4 parties, plus 1,000 of the tightest case
-- (4x4 with four parties). Built once and shared by the tests that only read them.
local built: { any } = {}
local function each(check: (any, string) -> ())
	if #built == 0 then
		for seed = 1, SEEDS do
			local size = SIZES[seed % #SIZES + 1]
			table.insert(built, make(seed, size[1], size[2], seed // #SIZES % 4 + 1))
			table.insert(built, make(seed))
		end
	end
	for _, l in built do
		check(l, string.format("seed %d, %dx%d, %d parties", l.seed, l.width, l.height, #l.spawns))
	end
end

-- Every value in a layout, written in a stable order.
local function dump(v: any): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local out = {}
	for _, k in keys do
		table.insert(out, tostring(k) .. "=" .. dump(v[k]))
	end
	return "{" .. table.concat(out, ",") .. "}"
end

return function(T)
	T.test("layout: rooms fill the grid without overlapping", function()
		each(function(l, at)
			local owner = {}
			for i, r in l.rooms do
				T.eq(r.id, i, at)
				for z = r.z, r.z + r.d - 1 do
					for x = r.x, r.x + r.w - 1 do
						T.ok(
							x >= 0 and z >= 0 and x < l.width and z < l.height,
							at .. ": room outside the grid"
						)
						local key = z * l.width + x
						T.eq(owner[key], nil, at .. ": cell used twice")
						owner[key] = i
					end
				end
			end
			for key = 0, l.width * l.height - 1 do
				T.ok(owner[key], at .. ": empty cell")
			end
		end)
	end)

	T.test("layout: every room is reachable and every spawn has a path to an exit", function()
		each(function(l, at)
			T.ok(#l.exits >= 2, at .. ": wants a lift and a rope")
			T.eq(l.rooms[l.exits[1]].kind, "lift", at)
			for i = 2, #l.exits do
				T.eq(l.rooms[l.exits[i]].kind, "rope", at)
			end
			for _, s in l.spawns do
				local hops = Layout.hops(l, s)
				for i in l.rooms do
					T.ok(hops[i], at .. ": room " .. i .. " is cut off")
				end
				for _, e in l.exits do
					T.ok(hops[e] >= 1, at .. ": no path from spawn to exit")
				end
			end
		end)
	end)

	T.test("layout: every party starts alone in its own corner, two parties across the map", function()
		each(function(l, at)
			local kinds = 0
			for _, r in l.rooms do
				kinds += if r.kind == "spawn" then 1 else 0
			end
			T.eq(kinds, #l.spawns, at)
			for i, s in l.spawns do
				local a = l.rooms[s]
				T.eq(a.w * a.d, 1, at)
				T.ok(a.x == 0 or a.x == l.width - 1, at .. ": not in a corner")
				T.ok(a.z == 0 or a.z == l.height - 1, at .. ": not in a corner")
				for j = i + 1, #l.spawns do
					T.ok(l.spawns[j] ~= s, at .. ": two parties in one corner")
				end
			end
			if #l.spawns >= 2 then
				local a, b = l.rooms[l.spawns[1]], l.rooms[l.spawns[2]]
				T.ok(a.x ~= b.x and a.z ~= b.z, at .. ": the first two are not diagonal")
			end
		end)
		for parties = 1, 4 do
			T.eq(#make(5, 4, 4, parties).spawns, parties)
		end
	end)

	T.test(
		"layout: on the raid's 8x8 floors ropes are far from the stairs and entrances from each other",
		function()
			for seed = 1, 400 do
				for layer = 1, 3 do
					local at = "seed " .. seed .. ", floor " .. layer
					local l = make(seed * 3 + layer, 8, 8, 4, { stairs = layer < 3, noLift = layer > 1 })
					local stairs, ropes = nil, {}
					for i, r in l.rooms do
						if r.kind == "stairs" then
							stairs = i
						elseif r.kind == "rope" then
							table.insert(ropes, i)
						end
					end
					T.eq(#ropes, 2, at)
					T.ok(Layout.apart(l, ropes[1], ropes[2]) >= 2, at .. ": ropes side by side")
					for _, rope in ropes do
						if stairs then
							T.ok(Layout.apart(l, stairs, rope) >= 3, at .. ": a rope near the stairs")
						end
						for _, s in l.spawns do
							T.ok(Layout.hops(l, s)[rope] >= 2, at .. ": a rope beside an entrance")
						end
					end
					for i, s in l.spawns do
						local hops = Layout.hops(l, s)
						for j = i + 1, #l.spawns do
							T.ok(hops[l.spawns[j]] >= 4, at .. ": parties start close together")
						end
					end
				end
			end
		end
	)

	T.test("layout: the same seed gives the same layout, other seeds differ", function()
		local seen, distinct = {}, 0
		for seed = 1, SEEDS do
			local l = make(seed)
			local text = dump(l.rooms) .. dump(l.doors)
			l = make(seed)
			T.eq(dump(l.rooms) .. dump(l.doors), text, "seed " .. seed)
			if not seen[text] then
				seen[text] = true
				distinct += 1
			end
		end
		T.ok(distinct > SEEDS * 0.99, distinct .. " distinct layouts")
	end)

	T.test("layout: doorways fit inside the wall their two rooms share, one per pair", function()
		each(function(l, at)
			local pairsSeen = {}
			for _, d in l.doors do
				local key = d.a .. "-" .. d.b
				T.eq(pairsSeen[key], nil, at .. ": two doors between the same rooms")
				pairsSeen[key] = true
				local a, b = l.rooms[d.a], l.rooms[d.b]
				local along, across, size, depth = "x", "z", "w", "d"
				if d.axis == "z" then
					along, across, size, depth = "z", "x", "d", "w"
				end
				-- the wall is the far side of one room and the near side of the other
				local low, high = a, b
				if a[across] > b[across] then
					low, high = b, a
				end
				T.eq((low[across] + low[depth]) * l.cell, d.line, at)
				T.eq(high[across] * l.cell, d.line, at)
				T.eq(d.from, math.max(a[along], b[along]) * l.cell, at)
				T.eq(d.to, math.min(a[along] + a[size], b[along] + b[size]) * l.cell, at)
				T.ok(d.at - d.width / 2 > d.from and d.at + d.width / 2 < d.to, at .. ": door off its wall")
			end
		end)
	end)

	T.test("layout: spawns have two ways out and corridors lead somewhere", function()
		each(function(l, at)
			local count = {}
			for _, d in l.doors do
				count[d.a] = (count[d.a] or 0) + 1
				count[d.b] = (count[d.b] or 0) + 1
			end
			for i, r in l.rooms do
				if r.kind == "spawn" or r.kind == "corridor" then
					T.ok(count[i] >= 2, at .. ": " .. r.kind .. " with one door")
				end
			end
		end)
	end)

	T.test("layout: contents stay inside their room and clear of doorways and each other", function()
		each(function(l, at)
			for _, r in l.rooms do
				local hx, hz = r.w * l.cell / 2, r.d * l.cell / 2
				local cx, cz = Layout.centre(l, r)
				local used = {}
				local function place(x: number, z: number, margin: number)
					T.ok(
						math.abs(x) <= hx - margin and math.abs(z) <= hz - margin,
						at .. ": outside the room"
					)
					T.eq(used[x .. "," .. z], nil, at .. ": two things in one place")
					used[x .. "," .. z] = true
				end
				if r.kind == "spawn" then
					T.eq(#r.packs, 0, at .. ": monsters in a spawn room")
				end
				for _, m in r.packs do
					place(m.x, m.z, 4)
					T.ok(m.count >= 1, at)
				end
				for _, c in r.chests do
					place(c.x, c.z, rules.p.wall_inset)
					-- the front (-z at yaw 0) looks into the room, not at the wall
					local fx, fz = -math.sin(c.yaw), -math.cos(c.yaw)
					local step = l.cell / 4
					T.ok(
						math.abs(c.x + fx * step) < hx and math.abs(c.z + fz * step) < hz,
						at .. ": faces a wall"
					)
					for _, d in l.doors do
						if d.a == r.id or d.b == r.id then
							local dx, dz = d.at - (cx + c.x), d.line - (cz + c.z)
							if d.axis == "z" then
								dx, dz = d.line - (cx + c.x), d.at - (cz + c.z)
							end
							local gap = math.max(math.abs(dx), math.abs(dz))
							T.ok(gap > d.width / 2 + 2.3, at .. ": chest in a doorway")
						end
					end
				end
			end
		end)
	end)

	T.test("layout: rooms next to a spawn hold at most one pack", function()
		each(function(l, at)
			for _, s in l.spawns do
				for i, h in Layout.hops(l, s) do
					if h == 1 then
						T.ok(#l.rooms[i].packs <= rules.p.near_spawn_packs, at)
					end
				end
			end
		end)
	end)

	T.test("layout: the monster count stays inside the AI budget", function()
		local most = 0
		each(function(l, at)
			local n = 0
			for _, r in l.rooms do
				for _, m in r.packs do
					n += m.count
				end
			end
			most = math.max(most, n)
			T.ok(n <= rules.p.max_monsters, at .. ": " .. n .. " monsters")
		end)
		T.ok(most > rules.p.max_monsters * 0.8, "the 8x8 seeds come close to the budget, got " .. most)
	end)

	T.test("layout: monsters that need space only appear in halls", function()
		local archers = 0
		each(function(l, at)
			for _, r in l.rooms do
				for _, m in r.packs do
					if m.enemy == "en_bonewright" then
						archers += 1
						T.ok(r.w * r.d >= 2, at .. ": archer in a single room")
					end
				end
			end
		end)
		T.ok(archers > 0)
	end)

	T.test(
		"layout: three linked floors: one stairwell down on all but the last, the Lift on the first only",
		function()
			for seed = 1, 400 do
				for layer = 1, 3 do
					local at = "seed " .. seed .. ", floor " .. layer
					local l = make(seed * 3 + layer, 4, 4, 4, { stairs = layer < 3, noLift = layer > 1 })
					local count: { [string]: number } = {}
					for _, r in l.rooms do
						count[r.kind] = (count[r.kind] or 0) + 1
					end
					T.eq(count.stairs or 0, if layer < 3 then 1 else 0, at)
					T.eq(count.lift or 0, if layer == 1 then 1 else 0, at)
					T.ok((count.rope or 0) >= 1, at .. ": a rope up")
					local hops = Layout.hops(l, l.spawns[1])
					for i, r in l.rooms do
						T.ok(hops[i] < math.huge, at .. ": every room can be reached")
						if r.kind == "stairs" then
							for _, s in l.spawns do
								T.ok(Layout.hops(l, s)[i] >= 1, at .. ": not an entrance")
							end
							-- the hole in the middle (10 by 16 studs, Greybox) stays clear
							for _, m in r.packs do
								T.ok(
									math.abs(m.x) > 7 or math.abs(m.z) > 10,
									at .. ": monsters over the hole"
								)
							end
							for _, c in r.chests do
								T.ok(math.abs(c.x) > 8 or math.abs(c.z) > 11, at .. ": chest over the hole")
							end
						end
					end
				end
			end
		end
	)

	T.test("layout: weights choose the room kinds", function()
		for seed = 1, 50 do
			local l = make(seed, 5, 5, 4, { weights = { combat = 0, loot = 1, shrine = 0, corridor = 0 } })
			for _, r in l.rooms do
				T.ok(r.kind ~= "combat" and r.kind ~= "shrine" and r.kind ~= "corridor", "got " .. r.kind)
			end
		end
	end)

	T.test("layout: refuses grids and player counts it cannot guarantee", function()
		T.eq((pcall(make, 1, 3, 4)), false)
		T.eq((pcall(make, 1, 4, 4, 5)), false)
		T.eq((pcall(make, 1, 4, 4, 0)), false)
	end)

	T.test(
		"layout: the boss gets a big hall away from the entrances, and nothing else changes place",
		function()
			for seed = 1, 200 do
				local with = make(seed, 8, 8, 4, { stairs = true, boss = true })
				local without = make(seed, 8, 8, 4, { stairs = true })
				local at = "seed " .. seed
				T.eq(without.boss, nil)
				local id = with.boss
				T.ok(id, at .. ": no boss")
				local room = with.rooms[id]
				T.eq(room.kind, "boss")
				T.eq(room.w * room.d, 4, at .. ": the hall is too small")
				T.eq(#room.packs + #room.chests, 0, at)
				for _, s in with.spawns do
					T.ok(Layout.hops(with, s)[id] >= 2, at .. ": beside an entrance")
				end
				local bosses = 0
				for i, r in with.rooms do
					bosses += if r.kind == "boss" then 1 else 0
					T.eq(r.w * r.d, without.rooms[i].w * without.rooms[i].d)
				end
				T.eq(bosses, 1, at)
				T.eq(
					table.concat(with.exits, ","),
					table.concat(without.exits, ","),
					at .. ": the exits moved"
				)
			end
		end
	)
end
