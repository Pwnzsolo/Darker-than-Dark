--!strict
-- Procedural raid layouts (K-1, SPEC_MAP_SUNKEN_ABBEY). Pure: returns a description of rooms, doors,
-- monster packs and chests, which the server turns into parts. The same seed and params always give the
-- same layout.
--
-- Coordinates are studs on the floor plane. Layout space starts at the map's low corner (0, 0) and grows
-- along +x and +z. Room contents are room-local: (0, 0) is the middle of that room's floor.
--
-- Steps: halls and rooms fill the grid -> one party entrance in each corner -> doors (a spanning tree, so
-- every room is reachable, plus loops) -> stairs far from the entrances, ropes far from the stairs, the
-- boss's hall near the middle -> room kinds -> contents.
local Rng = require("./Rng")

local Layout = {}

export type Kind = "spawn" | "combat" | "loot" | "shrine" | "corridor" | "lift" | "rope" | "stairs" | "boss"

export type Pack = { x: number, z: number, enemy: string, count: number }
export type Chest = { x: number, z: number, yaw: number, large: boolean } -- yaw in radians, front faces the room

export type Room = {
	id: number, -- index in layout.rooms
	x: number, -- grid cell of the low corner, from 0
	z: number,
	w: number, -- size in cells
	d: number,
	kind: Kind,
	theme: string, -- light_palettes.csv id
	packs: { Pack },
	chests: { Chest },
}

-- A doorway in the wall shared by rooms a and b. axis is the direction the wall runs: an "x" wall lies at
-- z = line and spans x = from..to. `at` is the middle of the doorway along that span.
export type Door = {
	a: number,
	b: number,
	axis: "x" | "z",
	line: number,
	from: number,
	to: number,
	at: number,
	width: number,
}

export type Layout = {
	seed: number,
	width: number, -- cells
	height: number,
	cell: number, -- studs per cell
	rooms: { Room },
	doors: { Door },
	spawns: { number }, -- room ids of the corner entrances, one per party; the first two are diagonal
	boss: number?, -- room id of the boss's hall
	exits: { number }, -- room ids: the stairs, the Lift, then the ropes (those the map has)
}

export type Rules = {
	p: { [string]: number },
	kinds: { [string]: any },
	kindOrder: { string }, -- CSV order, so weighted picks are deterministic
	monsters: { any },
}

export type Params = {
	width: number,
	height: number,
	parties: number, -- 1 to 4, each starting in its own corner
	rules: Rules,
	noLift: boolean?, -- floors below the first have no Lift
	stairs: boolean?, -- a stairwell down to the next floor, as far from the entrances as the map allows
	boss: boolean?, -- a hall for the floor's boss
	weights: { [string]: number }?, -- overrides the weight column of layout_kinds.csv
}

-- A wall shared by two rooms, before deciding whether it gets a doorway.
type Link = { a: number, b: number, axis: "x" | "z", line: number, from: number, to: number }

local MIN_GRID = 4
local MAX_PARTIES = 4

-- Build rules from the generated LayoutRules, LayoutKinds and LayoutPacks tables.
function Layout.rules(ruleRows: { any }, kindRows: { any }, monsterRows: { any }): Rules
	local r: Rules = { p = {}, kinds = {}, kindOrder = {}, monsters = monsterRows }
	for _, row in ruleRows do
		r.p[row.param] = row.value
	end
	for _, row in kindRows do
		r.kinds[row.kind] = row
		table.insert(r.kindOrder, row.kind)
	end
	return r
end

local function shuffle<T>(rng: Rng.Rng, list: { T })
	for i = #list, 2, -1 do
		local j = rng:int(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

-- Index of a weighted pick, or nil when no weight is positive.
local function pick(rng: Rng.Rng, weights: { number }): number?
	local total = 0
	for _, w in weights do
		total += w
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:next() * total
	local last: number? = nil
	for i, w in weights do
		if w > 0 then
			last = i
			roll -= w
			if roll < 0 then
				return i
			end
		end
	end
	return last
end

-- Rooms ------------------------------------------------------------------------------------------

local function placeRooms(rng: Rng.Rng, width: number, height: number, p: { [string]: number }): { Room }
	local rooms: { Room } = {}
	local taken: { [number]: boolean } = {}

	local function free(x: number, z: number, w: number, d: number): boolean
		if x + w > width or z + d > height then
			return false
		end
		for cz = z, z + d - 1 do
			for cx = x, x + w - 1 do
				local corner = (cx == 0 or cx == width - 1) and (cz == 0 or cz == height - 1)
				-- corners stay single rooms: the parties' entrances
				if taken[cz * width + cx] or (corner and w * d > 1) then
					return false
				end
			end
		end
		return true
	end

	local function add(x: number, z: number, w: number, d: number)
		for cz = z, z + d - 1 do
			for cx = x, x + w - 1 do
				taken[cz * width + cx] = true
			end
		end
		local room: Room = {
			id = #rooms + 1,
			x = x,
			z = z,
			w = w,
			d = d,
			kind = "combat",
			theme = "",
			packs = {},
			chests = {},
		}
		table.insert(rooms, room)
	end

	local function halls(count: number, sizes: { { number } })
		local spots = {}
		for z = 0, height - 1 do
			for x = 0, width - 1 do
				for _, s in sizes do
					table.insert(spots, { x, z, s[1], s[2] })
				end
			end
		end
		shuffle(rng, spots)
		for _, s in spots do
			if count <= 0 then
				return
			end
			if free(s[1], s[2], s[3], s[4]) then
				add(s[1], s[2], s[3], s[4])
				count -= 1
			end
		end
	end

	local area = width * height / 16
	halls(math.round(area * p.halls_2x2_per_16_cells), { { 2, 2 } })
	halls(math.round(area * p.halls_2x1_per_16_cells), { { 2, 1 }, { 1, 2 } })
	for z = 0, height - 1 do
		for x = 0, width - 1 do
			if free(x, z, 1, 1) then
				add(x, z, 1, 1)
			end
		end
	end
	return rooms
end

-- Every pair of rooms that shares a wall, with the shared span.
local function findLinks(rooms: { Room }, cell: number): { Link }
	local links: { Link } = {}
	for i, a in rooms do
		for j = i + 1, #rooms do
			local b = rooms[j]
			local x0, x1 = math.max(a.x, b.x), math.min(a.x + a.w, b.x + b.w)
			local z0, z1 = math.max(a.z, b.z), math.min(a.z + a.d, b.z + b.d)
			local link: Link? = nil
			if x0 == x1 and z0 < z1 then
				link = { a = i, b = j, axis = "z", line = x0 * cell, from = z0 * cell, to = z1 * cell }
			elseif z0 == z1 and x0 < x1 then
				link = { a = i, b = j, axis = "x", line = z0 * cell, from = x0 * cell, to = x1 * cell }
			end
			if link then
				table.insert(links, link)
			end
		end
	end
	return links
end

-- Number of rooms walked from `from` to every other room (0 for itself), over doors or shared walls.
local function hopsOver(
	count: number,
	edges: { { a: number, b: number } },
	from: number
): { [number]: number }
	local near: { { number } } = {}
	for i = 1, count do
		near[i] = {}
	end
	for _, e in edges do
		table.insert(near[e.a], e.b)
		table.insert(near[e.b], e.a)
	end
	local hops: { [number]: number } = { [from] = 0 }
	local queue = { from }
	local head = 1
	while head <= #queue do
		local at = queue[head]
		head += 1
		for _, n in near[at] do
			if hops[n] == nil then
				hops[n] = hops[at] + 1
				table.insert(queue, n)
			end
		end
	end
	return hops
end

-- Rooms walked through doors from room `from` to each room that can be reached.
function Layout.hops(layout: Layout, from: number): { [number]: number }
	return hopsOver(#layout.rooms, layout.doors :: any, from)
end

-- Middle of a room in layout space.
function Layout.centre(layout: Layout, room: Room): (number, number)
	return (room.x + room.w / 2) * layout.cell, (room.z + room.d / 2) * layout.cell
end

-- How far apart two rooms are, in cells: the shorter of the walk through doors and the straight line, so rooms
-- that only a wall keeps apart don't count as far. `hops` are the walks from room `from`.
local function apart(layout: Layout, hops: { [number]: number }, from: number, to: number): number
	local ax, az = Layout.centre(layout, layout.rooms[from])
	local bx, bz = Layout.centre(layout, layout.rooms[to])
	return math.min(hops[to], math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) / layout.cell)
end

function Layout.apart(layout: Layout, from: number, to: number): number
	return apart(layout, Layout.hops(layout, from), from, to)
end

-- Spawns -----------------------------------------------------------------------------------------

-- The corner rooms. A random corner comes first and the one across the map from it second, so two parties always
-- start as far apart as the map allows.
local function pickSpawns(
	rng: Rng.Rng,
	rooms: { Room },
	width: number,
	height: number,
	parties: number
): { number }
	local function at(x: number, z: number): number
		for i, r in rooms do
			if r.x == x and r.z == z then
				return i
			end
		end
		error("no room in the corner")
	end
	local round = { at(0, 0), at(width - 1, 0), at(width - 1, height - 1), at(0, height - 1) }
	local first = rng:int(0, 3)
	local side = if rng:next() < 0.5 then 1 else 3
	local chosen: { number } = {}
	for i, turn in { 0, 2, side, side + 2 } do
		if i <= parties then
			table.insert(chosen, round[(first + turn) % 4 + 1])
		end
	end
	return chosen
end

-- Doors ------------------------------------------------------------------------------------------

local function cutDoor(rng: Rng.Rng, rooms: { Room }, link: Link, cell: number, p: { [string]: number }): Door
	local a, b = rooms[link.a], rooms[link.b]
	local width = p.door_width
	if a.w * a.d == 4 or b.w * b.d == 4 then
		width = p.door_width_wide
	elseif rng:next() < p.narrow_door_chance then
		width = p.door_width_narrow
	end
	-- near the middle of one cell edge, so the wall at cell corners stays free for chests
	local edge = rng:int(0, math.round((link.to - link.from) / cell) - 1)
	local shift = rng:int(-p.door_jitter, p.door_jitter)
	return {
		a = link.a,
		b = link.b,
		axis = link.axis,
		line = link.line,
		from = link.from,
		to = link.to,
		at = link.from + (edge + 0.5) * cell + shift,
		width = width,
	}
end

local function openDoors(
	rng: Rng.Rng,
	rooms: { Room },
	links: { Link },
	spawns: { number },
	cell: number,
	p: { [string]: number }
): { Door }
	local order = table.clone(links)
	shuffle(rng, order)
	local group: { number } = {}
	for i in rooms do
		group[i] = i
	end
	local function root(i: number): number
		while group[i] ~= i do
			i = group[i]
		end
		return i
	end

	local doors: { Door } = {}
	local doorCount: { [number]: number } = {}
	local function open(link: Link)
		doorCount[link.a] = (doorCount[link.a] or 0) + 1
		doorCount[link.b] = (doorCount[link.b] or 0) + 1
		table.insert(doors, cutDoor(rng, rooms, link, cell, p))
	end

	local spare: { Link } = {}
	for _, link in order do
		local a, b = root(link.a), root(link.b)
		if a ~= b then
			group[a] = b
			open(link)
		else
			table.insert(spare, link)
		end
	end
	for _, link in spare do
		-- a spawn with a single door could be camped, so it always gets a second
		local trapped = false
		for _, s in spawns do
			if (link.a == s or link.b == s) and doorCount[s] < 2 then
				trapped = true
			end
		end
		if trapped or rng:next() < p.extra_door_chance then
			open(link)
		end
	end
	return doors
end

-- Kinds ------------------------------------------------------------------------------------------

local function assignKinds(rng: Rng.Rng, layout: Layout, params: Params, toSpawn: { number })
	local rules = params.rules
	local p = rules.p
	local kindOf: { [number]: Kind } = {}
	for _, s in layout.spawns do
		kindOf[s] = "spawn"
	end

	local order: { number } = {}
	for i in layout.rooms do
		table.insert(order, i)
	end
	shuffle(rng, order)
	-- Each exit takes the free room that scores best.
	local function placeExit(kind: Kind, score: (number) -> number): number?
		local best: number? = nil
		local bestScore = -math.huge
		for _, i in order do
			local r = layout.rooms[i]
			if kindOf[i] == nil and r.w * r.d <= rules.kinds[kind].max_cells then
				local s = score(i)
				if s > bestScore then
					best, bestScore = i, s
				end
			end
		end
		if best then
			kindOf[best] = kind
			table.insert(layout.exits, best)
		end
		return best
	end
	-- Everyone wants the stairs down, so they are as far from every entrance as the map allows.
	local stairs = if params.stairs
		then placeExit("stairs", function(i)
			return toSpawn[i]
		end)
		else nil
	local fromStairs = if stairs then Layout.hops(layout, stairs) else {}
	local function clearOfStairs(i: number): number
		return if stairs then math.min(apart(layout, fromStairs, stairs, i), p.exit_cells_from_stairs) else 0
	end
	-- The Lift is loud and contested: far from the entrances too, but not beside the stairs.
	if not params.noLift then
		placeExit("lift", function(i)
			return toSpawn[i] + clearOfStairs(i)
		end)
	end
	-- Ropes: not beside an entrance, then far from the stairs, then away from each other.
	local ropes: { { id: number, hops: { [number]: number } } } = {}
	for _ = 1, math.max(1, math.round(layout.width * layout.height / 16 * p.ropes_per_16_cells)) do
		local id = placeExit("rope", function(i)
			local others = p.exit_cells_from_stairs
			for _, rope in ropes do
				others = math.min(others, apart(layout, rope.hops, rope.id, i))
			end
			return math.min(toSpawn[i], p.exit_hops_from_spawn) * 100 + clearOfStairs(i) * 10 + others * 5
		end)
		if id then
			table.insert(ropes, { id = id, hops = Layout.hops(layout, id) })
		end
	end

	-- The boss holds the biggest hall, away from the entrances and near the middle, so every party passes by it.
	if params.boss then
		local mx, mz = layout.width * layout.cell / 2, layout.height * layout.cell / 2
		local best: number?, bestScore = nil, -math.huge
		for _, i in order do
			local r = layout.rooms[i]
			if kindOf[i] == nil then
				local x, z = Layout.centre(layout, r)
				local off = math.sqrt((x - mx) ^ 2 + (z - mz) ^ 2) / layout.cell
				local s = math.min(toSpawn[i], p.boss_hops_from_spawn) * 1000 + r.w * r.d * 100 - off
				if s > bestScore then
					best, bestScore = i, s
				end
			end
		end
		if best then
			kindOf[best] = "boss"
			layout.boss = best
		end
	end

	local doorCount: { [number]: number } = {}
	for _, d in layout.doors do
		doorCount[d.a] = (doorCount[d.a] or 0) + 1
		doorCount[d.b] = (doorCount[d.b] or 0) + 1
	end
	for i, r in layout.rooms do
		if kindOf[i] == nil then
			local weights: { number } = {}
			for k, kind in rules.kindOrder do
				local row = rules.kinds[kind]
				local w = (params.weights and params.weights[kind]) or row.weight
				if
					kind == "spawn"
					or kind == "lift"
					or kind == "rope"
					or kind == "stairs"
					or kind == "boss"
					or r.w * r.d > row.max_cells
				then
					w = 0
				elseif doorCount[i] == 1 then
					if kind == "corridor" then
						w = 0
					elseif kind == "loot" then
						w *= p.dead_end_loot_mult
					end
				end
				weights[k] = w
			end
			local k = pick(rng, weights)
			kindOf[i] = if k then rules.kindOrder[k] :: Kind else "combat"
		end
	end

	for i, r in layout.rooms do
		r.kind = kindOf[i]
		local themes = rules.kinds[r.kind].themes
		r.theme = themes[rng:int(1, #themes)]
	end
end

-- Contents ---------------------------------------------------------------------------------------

-- Wall spots at cell corners, which doorways never reach, facing into the room.
local function chestSpots(room: Room, cell: number, inset: number): { Chest }
	local hx, hz = room.w * cell / 2, room.d * cell / 2
	local spots: { Chest } = {}
	for i = 0, room.w do
		for j = 0, room.d do
			local sx = if i == 0 then -1 elseif i == room.w then 1 else 0
			local sz = if j == 0 then -1 elseif j == room.d then 1 else 0
			if sx ~= 0 or sz ~= 0 then
				table.insert(spots, {
					x = -hx + i * cell - sx * inset,
					z = -hz + j * cell - sz * inset,
					yaw = math.atan2(sx, sz), -- a front that looks along -z at yaw 0 (Roblox) now looks inward
					large = false,
				})
			end
		end
	end
	return spots
end

local function packSpots(room: Room, cell: number, offset: number): { { number } }
	local spots = {}
	for i = 0, room.w - 1 do
		for j = 0, room.d - 1 do
			local cx, cz = (i + 0.5 - room.w / 2) * cell, (j + 0.5 - room.d / 2) * cell
			for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				table.insert(spots, { cx + s[1] * offset, cz + s[2] * offset })
			end
		end
	end
	return spots
end

-- Returns how many monsters it added; `budget` is how many the map may still hold.
local function fill(
	rng: Rng.Rng,
	room: Room,
	rules: Rules,
	cell: number,
	nearSpawn: boolean,
	budget: number
): number
	local p = rules.p
	local row = rules.kinds[room.kind]
	local cells = room.w * room.d

	local packs = rng:int(row.packs_min, row.packs_max)
	if packs > 0 then
		packs += math.floor((cells - 1) * p.packs_per_extra_cell)
	end
	if nearSpawn then
		packs = math.min(packs, p.near_spawn_packs)
	end
	local weights: { number } = {}
	for i, m in rules.monsters do
		weights[i] = if cells >= m.min_cells then m.weight else 0
	end
	local where = packSpots(room, cell, p.monster_offset)
	shuffle(rng, where)
	local added = 0
	for i = 1, math.min(packs, #where) do
		local k = pick(rng, weights)
		if k then
			local m = rules.monsters[k]
			local count = rng:int(m.pack_min, m.pack_max)
			if added + count <= budget then
				added += count
				table.insert(room.packs, { x = where[i][1], z = where[i][2], enemy = m.enemy, count = count })
			end
		end
	end

	local chests = rng:int(row.chests_min, row.chests_max)
	if chests > 0 then
		chests += math.floor((cells - 1) * p.chests_per_extra_cell)
	end
	local spots = chestSpots(room, cell, p.wall_inset)
	shuffle(rng, spots)
	for i = 1, math.min(chests, #spots) do
		spots[i].large = rng:next() < row.large_chest_chance
		table.insert(room.chests, spots[i])
	end
	return added
end

-- Generate ---------------------------------------------------------------------------------------

function Layout.generate(seed: number, params: Params): Layout
	local width, height, parties = params.width, params.height, params.parties
	assert(width >= MIN_GRID and height >= MIN_GRID, "the grid must be at least 4x4")
	assert(parties >= 1 and parties <= MAX_PARTIES, "1 to 4 parties")
	local rules = params.rules
	local p = rules.p
	local cell = p.cell_studs
	local rng = Rng.new(seed)

	local rooms = placeRooms(rng, width, height, p)
	local links = findLinks(rooms, cell)
	local spawns = pickSpawns(rng, rooms, width, height, parties)
	local layout: Layout = {
		seed = seed,
		width = width,
		height = height,
		cell = cell,
		rooms = rooms,
		doors = openDoors(rng, rooms, links, spawns, cell, p),
		spawns = spawns,
		boss = nil,
		exits = {},
	}

	-- rooms walked to the nearest spawn
	local toSpawn: { number } = table.create(#rooms, math.huge)
	for _, s in spawns do
		local hops = Layout.hops(layout, s)
		for i in rooms do
			toSpawn[i] = math.min(toSpawn[i], hops[i])
		end
	end
	assignKinds(rng, layout, params, toSpawn)
	-- in random order, so a full monster budget doesn't always leave the same corner empty
	local order: { number } = {}
	for i in rooms do
		table.insert(order, i)
	end
	shuffle(rng, order)
	local budget = p.max_monsters
	for _, i in order do
		budget -= fill(rng, rooms[i], rules, cell, toSpawn[i] == 1, budget)
	end
	return layout
end

return Layout
