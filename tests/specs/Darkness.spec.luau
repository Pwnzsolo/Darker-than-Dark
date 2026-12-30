local Darkness = require("../../src/shared/Core/Darkness")
local Layout = require("../../src/shared/Core/Layout")
local rows: any = require("../../src/shared/Data/Generated/Raid/Darkness")
local W = "../../src/shared/Data/Generated/World/"
local rules =
	Layout.rules(require(W .. "LayoutRules"), require(W .. "LayoutKinds"), require(W .. "LayoutPacks"))

local EXIT: { [string]: string } = { stairs = "stairs", rope = "rope_climb" }

-- The floors as Greybox builds them: stairs on 1 and 2, ropes on all three.
local function floorOf(seed: number, layer: number): (any, any)
	local l = Layout.generate(seed, {
		width = 8,
		height = 8,
		parties = 4,
		rules = rules,
		noLift = layer > 1,
		stairs = layer < 3,
		boss = true,
	})
	local exits = {}
	for _, id in l.exits do
		local kind = EXIT[l.rooms[id].kind]
		if kind then
			local x, z = Layout.centre(l, l.rooms[id])
			table.insert(exits, { kind = kind, x = x, z = z })
		end
	end
	local half = l.width * l.cell / 2
	return { x = half, z = half, half = half, cell = l.cell, exits = exits }, l
end

return function(T)
	T.test("darkness: covers nothing at first and everything in the end, on every floor", function()
		for layer = 1, 3 do
			local f = floorOf(layer, layer)
			local plan = Darkness.plan(rows, layer, f, 1)
			T.eq(Darkness.at(plan, 0).state, "calm")
			T.eq(Darkness.at(plan, 0).circle, nil)
			local first = Darkness.at(plan, plan[1].from)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local x, z = f.x + sx * (f.half - 1), f.z + sz * (f.half - 1)
					T.ok(not Darkness.covers(first.circle, x, z), "a corner starts in the dark")
				end
			end
			local over = Darkness.at(plan, plan[#plan].to)
			T.eq(over.state, "gone")
			T.ok(Darkness.covers(over.circle, f.x, f.z))
			local last = plan[#plan].stop
			T.ok(Darkness.covers(over.circle, last.x, last.z), "even the last spot goes")
		end
	end)

	T.test("darkness: what has gone dark stays dark", function()
		for seed = 1, 60 do
			local layer = seed % 3 + 1
			local f = floorOf(seed, layer)
			local plan = Darkness.plan(rows, layer, f, seed)
			local dark: { [number]: boolean } = {}
			for clock = plan[1].from, plan[#plan].to, 5 do
				local c = Darkness.at(plan, clock).circle
				for i = 0, 63 do
					local x, z = (i % 8 + 0.5) * f.cell, (i // 8 + 0.5) * f.cell
					local now = Darkness.covers(c, x, z)
					T.ok(now or not dark[i], `seed {seed}: a room came back into the light`)
					dark[i] = now
				end
			end
		end
	end)

	T.test("darkness: the last light is at the stairs, or at a rope on the last floor", function()
		local both, n = 0, 0
		for seed = 1, 150 do
			local layer = seed % 3 + 1
			local f = floorOf(seed, layer)
			local plan = Darkness.plan(rows, layer, f, seed)
			local want = if layer == 3 then "rope_climb" else "stairs"
			for i = 1, #plan - 1 do
				local found, ropes = false, 0
				for _, e in f.exits do
					if not Darkness.covers(plan[i].stop, e.x, e.z) then
						found = found or e.kind == want
						ropes += if e.kind == "rope_climb" then 1 else 0
					end
				end
				T.ok(found, `seed {seed}, stage {i}: the last way out is already dark`)
				if i == 1 then
					n += 1
					both += if ropes >= (if layer == 3 then 2 else 1) then 1 else 0
				end
			end
			local last = plan[#plan].stop
			local at = false
			for _, e in f.exits do
				at = at or (e.kind == want and e.x == last.x and e.z == last.z)
			end
			T.ok(at, `seed {seed}: ends away from a way out`)
		end
		-- mostly there is a second exit inside the first circle
		T.ok(both / n >= 0.8, `only {both} of {n} first circles hold two ways out`)
	end)

	T.test("darkness: a floor starts to close only once the one above is gone", function()
		local gone = -math.huge
		for layer = 1, 3 do
			local plan = Darkness.plan(rows, layer, floorOf(9, layer), 9)
			T.ok(plan[1].from >= gone + 60)
			gone = plan[#plan].to
		end
	end)

	T.test("darkness: the clock on the screen counts to the next change", function()
		local plan = Darkness.plan(rows, 1, floorOf(4, 1), 4)
		local a = Darkness.at(plan, plan[1].from - 30)
		T.eq(a.left, 30)
		local b = Darkness.at(plan, plan[1].from)
		T.eq(b.state, "closing")
		T.eq(b.left, plan[1].to - plan[1].from)
		T.eq(Darkness.at(plan, plan[1].to).state, "waiting")
		T.eq(Darkness.at({}, 99).state, "calm")
	end)

	T.test("darkness: it says how far the light is and which way", function()
		local d, x, z = Darkness.back({ x = 0, z = 0, r = 10 }, 30, 0)
		T.eq(d, 20)
		T.eq(x, -1)
		T.eq(z, 0)
		T.eq((Darkness.back({ x = 0, z = 0, r = 10 }, 4, 0)), 0)
	end)
end
