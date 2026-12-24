local Hollowed = require("../../src/shared/Core/Hollowed")
local Lampwraith = require("../../src/shared/Core/Lampwraith")
local G = "../../src/shared/Data/Generated/"
local r = Hollowed.rules(require(G .. "Enemies/AiRules"))

local function v(x: number, z: number)
	return { x = x, y = 0, z = z }
end

local function player(id: string, x: number, light: number?)
	return { id = id, pos = v(x, 0), light = light }
end

local function lamp(id: string, x: number, brightness: number)
	return { id = id, pos = v(x, 0), brightness = brightness }
end

local function new()
	return Lampwraith.new(v(0, 0), 7)
end

return function(T)
	T.test("lampwraith: ignores players in darkness, even right next to it", function()
		local b = new()
		for t = 0, 60 do
			local i = Lampwraith.step(b, r, t, v(0, 0), {}, { player("dark", 1), player("out", 3, 0) })
			T.eq(i.state, "wander")
			T.eq(i.attack, nil)
			T.ok(i.moveTo and Hollowed.dist(i.moveTo, v(0, 0)) <= r.wander_radius_m + 1e-9)
		end
	end)

	T.test("E2: lampwraith picks the torch carrier over a dark player standing closer", function()
		local b = new()
		local i = Lampwraith.step(b, r, 0, v(0, 0), {}, { player("dark", 3), player("torch", 12, 1) })
		T.eq(i.state, "drift")
		T.eq(b.target, "torch")
		T.eq((i.moveTo :: any).x, 12 - r.keep_distance_m, "stops short of the carrier")
		T.eq(i.stop, false)
	end)

	T.test("lampwraith: goes for the brightest light, then the nearest of equals", function()
		local b = new()
		Lampwraith.step(b, r, 0, v(0, 0), {}, { player("torch", 5, 1) }, { lamp("brazier", 20, 2) })
		T.eq(b.target, "brazier")
		Lampwraith.step(b, r, 1, v(0, 0), {}, { player("torch", 5, 2) }, { lamp("brazier", 20, 2) })
		T.eq(b.target, "torch")
	end)

	T.test("lampwraith: lights out of range, behind walls or already dark do nothing", function()
		local b = new()
		local far = lamp("far", r.lampwraith_light_range_m + 1, 5)
		local hidden = { id = "hidden", pos = v(5, 0), brightness = 5, visible = false }
		local i = Lampwraith.step(b, r, 0, v(0, 0), {}, {}, { far, hidden, lamp("dead", 5, 0) })
		T.eq(i.state, "wander")
	end)

	T.test("lampwraith: snuffs a light it reaches, after a moment, then hits whoever is nearest", function()
		local b = new()
		local people = { player("dark", 4), player("torch", 1, 1) }
		T.eq(Lampwraith.step(b, r, 0, v(0, 0), {}, people).snuff, nil)
		T.eq(Lampwraith.step(b, r, 0.5, v(0, 0), {}, people).snuff, nil)
		T.eq(Lampwraith.step(b, r, r.lampwraith_snuff_s, v(0, 0), {}, people).snuff, "torch")
		-- the torch is out now: both players are in the dark, but it is angry
		people = { player("dark", 4), player("torch", 1) }
		local i = Lampwraith.step(b, r, 1.2, v(0, 0), {}, people)
		T.eq(i.state, "hunt")
		T.eq(i.snuff, nil, "snuffs once")
		T.eq(i.attack, "torch")
		T.eq(i.attackId, "lampwraith_touch")
		T.eq(i.stop, true, "close enough to stand still")
		T.eq(i.moveTo, nil)
		people = { player("dark", 4) }
		i = Lampwraith.step(b, r, 1.4, v(0, 0), {}, people)
		T.eq(i.attack, nil, "out of reach")
		T.eq((i.moveTo :: any).x, 4 - r.keep_distance_m, "chases the next one")
		i = Lampwraith.step(b, r, 1 + r.lampwraith_anger_s, v(0, 0), {}, people)
		T.eq(i.state, "wander", "calms down and ignores the dark again")
	end)

	T.test("lampwraith: snuffing a fixture with nobody near goes on to the next light", function()
		local b = new()
		local a, c = lamp("a", 1, 2), lamp("c", 10, 1)
		Lampwraith.step(b, r, 0, v(0, 0), {}, {}, { a, c })
		T.eq(Lampwraith.step(b, r, 1, v(0, 0), {}, {}, { a, c }).snuff, "a")
		local i = Lampwraith.step(b, r, 1.2, v(0, 0), {}, {}, { c })
		T.eq(i.state, "drift")
		T.eq(b.target, "c")
	end)

	T.test("lampwraith: dousing the light or walking off saves it", function()
		local b = new()
		Lampwraith.step(b, r, 0, v(0, 0), {}, { player("torch", 1, 1) })
		T.eq(b.state, "snuff")
		local i = Lampwraith.step(b, r, 0.9, v(0, 0), {}, { player("torch", 1) })
		T.eq(i.state, "wander", "doused")
		T.eq(b.target, nil)
		-- stepping out of reach restarts the timer
		Lampwraith.step(b, r, 2, v(0, 0), {}, { player("torch", 1, 1) })
		Lampwraith.step(b, r, 2.9, v(0, 0), {}, { player("torch", 5, 1) })
		T.eq(b.state, "drift")
		T.eq(Lampwraith.step(b, r, 3.1, v(4, 0), {}, { player("torch", 5, 1) }).snuff, nil)
	end)

	T.test("lampwraith: nothing to see at all is fine, and noise means nothing", function()
		local b = new()
		local noise = { pos = v(5, 0), radius = 20, at = 0 }
		T.eq(Lampwraith.step(b, r, 0, v(0, 0), { noise }, {}).state, "wander")
	end)
end
