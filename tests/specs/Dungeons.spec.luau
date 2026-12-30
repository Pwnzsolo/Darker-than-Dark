local Dungeons = require("../../src/shared/Core/Dungeons")
local Layout = require("../../src/shared/Core/Layout")
local G = "../../src/shared/Data/Generated/"
local rows: any = require(G .. "Raid/Dungeons")
local enemies: any = require(G .. "Enemies/Enemies")
local packRows: any = require(G .. "World/LayoutPacks")

return function(T)
	local byId = Dungeons.byId(rows)
	local cellar, mansion = byId.cellar, byId.mansion

	T.test("dungeons: a floor belongs to one dungeon", function()
		T.eq((Dungeons.ofFloor(rows, 1) :: any).id, "mansion")
		T.eq((Dungeons.ofFloor(rows, 3) :: any).id, "mansion")
		T.eq((Dungeons.ofFloor(rows, 4) :: any).id, "cellar")
		T.eq(Dungeons.ofFloor(rows, 5), nil)
		T.eq(Dungeons.depth(mansion, 3), 3)
		T.eq(Dungeons.depth(cellar, 4), 1, "beginners find first-floor loot")
		T.ok(Dungeons.has(cellar, 4) and not Dungeons.has(cellar, 3))
		for floor = 1, 4 do
			for _, off in { -700, 0, 700 } do
				T.eq(Dungeons.floorAt((floor - 1) * 1600 + off, 1600), floor)
			end
		end
	end)

	T.test("dungeons: the cellars take a party with a beginner in it", function()
		T.ok(Dungeons.mayEnter(cellar, { 1 }))
		T.ok(Dungeons.mayEnter(cellar, { 15, 5 }), "a friend comes along to help")
		T.eq(Dungeons.mayEnter(cellar, { 6 }), false)
		T.ok(Dungeons.mayEnter(mansion, { 1 }) and Dungeons.mayEnter(mansion, { 15 }))
	end)

	T.test("dungeons: monsters are weaker in the cellars and as they were in the mansion", function()
		for _, e in enemies do
			T.eq(Dungeons.enemy(mansion, e), e)
			local weak = Dungeons.enemy(cellar, e)
			T.ok(weak.health < e.health and weak.damage < e.damage, e.id)
			T.eq(weak.id, e.id)
		end
	end)

	T.test("dungeons: every cellar is small, calm and has two ropes out", function()
		for seed = 1, 60 do
			local packs = {}
			for _, r in Dungeons.packs(cellar, packRows) do
				if r.enemy == "en_hollowed" or r.enemy == "en_goblin" or r.enemy == "en_ooze_small" then
					table.insert(packs, r)
				end
			end
			local rules = Layout.rules(
				require(G .. "World/LayoutRules") :: any,
				require(G .. "World/LayoutKinds") :: any,
				packs
			)
			rules.p.max_monsters = cellar.max_monsters
			rules.p.ropes_per_16_cells = 1.3 -- shared/Floors
			local layout = Layout.generate(seed, {
				width = cellar.cells,
				height = cellar.cells,
				parties = 4,
				rules = rules,
				noLift = true,
				weights = { shrine = 0 },
			})
			local ropes, monsters = 0, 0
			for _, room in layout.rooms do
				ropes += if room.kind == "rope" then 1 else 0
				T.ok(room.kind ~= "lift" and room.kind ~= "stairs" and room.kind ~= "shrine")
				for _, pack in room.packs do
					monsters += pack.count
					T.ok(pack.count <= cellar.pack_max)
				end
			end
			T.eq(ropes, 2)
			T.eq(#layout.spawns, 4)
			T.ok(monsters >= 4 and monsters <= cellar.max_monsters, "monsters: " .. monsters)
		end
	end)
end
