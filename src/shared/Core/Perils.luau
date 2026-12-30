--!strict
-- Where shrines stand and what is wrong with a chest. Pure: no Roblox services.
--
-- Shrines come from the map's seed, so one seed always gives the same floor. Chests must not: the seed is no secret to
-- the players' own devices, so the server rolls each chest with a generator of its own (ChestService).
local Layout = require("./Layout")
local Rng = require("./Rng")

local Perils = {}

export type Shrine = {
	id: string,
	name: string,
	kind: string, -- "heal" | "swift" | "ward" | "embers" | "return"
	per_floor: number,
	channel_s: number,
	uses: number, -- for everyone together; each player gets one, except at a Shrine of Return
	value: number,
	seconds: number,
	burn_s: number,
	noise_m: number,
	color_hex: string,
	action: string,
}

export type Peril = {
	id: string, -- "none" | "darts" | "fire" | "alarm" | "mimic"
	weight_small: number,
	weight_large: number,
	fuse_s: number, -- from the click to the harm: the time to get away
	damage: number,
	over_time: number, -- damage a second
	over_time_s: number,
	reach_m: number,
	layer_bonus: number, -- its loot is rolled as if it lay this many floors deeper
}

export type Placed = { room: number, shrine: Shrine }

-- Rooms a shrine may stand in the middle of. The others have something there already.
local ROOMS: { [string]: boolean } = { combat = true, loot = true, shrine = true }
local FROM_ENTRANCE = 2 -- rooms to walk from the nearest entrance, where the map allows it
local APART = 4 -- cells between two shrines of one kind; further is no better

-- The shrines of a floor that has fewer of them than usual: `counts` says how many of each.
function Perils.only(rows: { Shrine }, counts: { [string]: number }?): { Shrine }
	if not counts then
		return rows
	end
	local out = {}
	for _, row in rows do
		local n = counts[row.id]
		if n then
			local own = table.clone(row)
			own.per_floor = n
			table.insert(out, own)
		end
	end
	return out
end

-- One shrine to a room at most. Those of one kind stand apart, so no corner of the map owns them all.
function Perils.shrines(seed: number, layout: Layout.Layout, rows: { Shrine }): { Placed }
	local rng = Rng.new(seed + 104729) -- not the generator that made the map, or every known seed would change
	local near: { [number]: number } = {}
	for _, s in layout.spawns do
		for room, hops in Layout.hops(layout, s) do
			near[room] = math.min(near[room] or math.huge, hops)
		end
	end
	local taken: { [number]: boolean } = {}
	local out: { Placed } = {}
	local function place(shrine: Shrine)
		local best: number?, bestScore = nil, -math.huge
		for _, room in layout.rooms do
			if ROOMS[room.kind] and not taken[room.id] then
				local alike, any = APART, APART / 2
				local x, z = Layout.centre(layout, room)
				for _, p in out do
					local px, pz = Layout.centre(layout, layout.rooms[p.room])
					local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) / layout.cell
					any = math.min(any, d)
					if p.shrine.kind == shrine.kind then
						alike = math.min(alike, d)
					end
				end
				local score = math.min(near[room.id] or 0, FROM_ENTRANCE) * 10
					+ alike * 3
					+ any
					+ (if room.kind == "shrine" then 2 else 0)
					+ rng:next() * 3
				if score > bestScore then
					best, bestScore = room.id, score
				end
			end
		end
		if best then
			taken[best] = true
			table.insert(out, { room = best, shrine = shrine })
		end
	end
	for _, shrine in rows do
		for _ = 1, shrine.per_floor do
			place(shrine)
		end
	end
	return out
end

-- What is wrong with a chest. `safe`: it stands where people arrive, and is always an ordinary one.
function Perils.chest(rng: Rng.Rng, rows: { Peril }, large: boolean, safe: boolean): Peril
	local function weight(p: Peril): number
		return if large then p.weight_large else p.weight_small
	end
	local total, ordinary = 0, rows[1]
	for _, p in rows do
		total += weight(p)
		if p.id == "none" then
			ordinary = p
		end
	end
	if safe then
		return ordinary
	end
	local roll = rng:next() * total
	for _, p in rows do
		roll -= weight(p)
		if roll < 0 then
			return p
		end
	end
	return ordinary
end

-- Darts fly out of the chest's front in a fan: is this spot in their way? `ahead` is how far in front of the chest it
-- lies and `aside` how far to either side, in metres.
function Perils.inDarts(p: Peril, ahead: number, aside: number): boolean
	return ahead >= 0 and ahead <= p.reach_m and math.abs(aside) <= 0.7 + ahead * 0.35
end

return Perils
