--!strict
-- The dungeons to choose from (Data/Raid/dungeons.csv). Pure. The mansion is the real raid; the cellars are where a new
-- player learns the game: weaker monsters, lent gear and nobody to fear but them. Every dungeon owns some of the
-- floors in shared/Floors, so a floor number alone says which dungeon it is.
local Dungeons = {}

export type Dungeon = {
	id: string,
	name: string,
	first_floor: number,
	floors: number,
	cells: number, -- side of the map
	parties: number,
	queue_wait_s: number,
	max_monsters: number, -- on one floor
	pack_max: number, -- most monsters standing together; 0 = as the packs say
	enemy_health: number, -- multipliers
	enemy_damage: number,
	level_max: number, -- a party needs somebody of this level or lower; 0 = open to all
	lent_gear: number, -- 1: your own things stay at home
	friendly_fire: number, -- 0: players can't hurt each other at all, and everyone is one team
}

function Dungeons.byId(rows: { any }): { [string]: Dungeon }
	local out = {}
	for _, r in rows do
		out[r.id] = r
	end
	return out
end

function Dungeons.ofFloor(rows: { any }, floor: number): Dungeon?
	for _, r in rows do
		if floor >= r.first_floor and floor < r.first_floor + r.floors then
			return r
		end
	end
	return nil
end

function Dungeons.has(d: Dungeon, floor: number): boolean
	return floor >= d.first_floor and floor < d.first_floor + d.floors
end

-- How deep a floor lies in its own dungeon, from 1. Deeper floors hold better loot.
function Dungeons.depth(d: Dungeon, floor: number): number
	return floor - d.first_floor + 1
end

-- Floors stand side by side along x, `apart` studs from middle to middle.
function Dungeons.floorAt(x: number, apart: number): number
	return math.floor(x / apart + 0.5) + 1
end

-- May a party with these class levels go in? One beginner is enough: friends come along to help.
function Dungeons.mayEnter(d: Dungeon, levels: { number }): boolean
	if d.level_max == 0 then
		return true
	end
	for _, level in levels do
		if level <= d.level_max then
			return true
		end
	end
	return false
end

-- An enemy as it is in this dungeon.
function Dungeons.enemy(d: Dungeon, row: any): any
	if d.enemy_health == 1 and d.enemy_damage == 1 then
		return row
	end
	local out = table.clone(row)
	out.health = math.max(1, math.round(row.health * d.enemy_health))
	out.damage = math.max(1, math.round(row.damage * d.enemy_damage))
	return out
end

-- The packs (layout_packs.csv) as they are in this dungeon.
function Dungeons.packs(d: Dungeon, rows: { any }): { any }
	if d.pack_max == 0 then
		return rows
	end
	local out = {}
	for _, r in rows do
		local c = table.clone(r)
		c.pack_max = math.min(r.pack_max, d.pack_max)
		c.pack_min = math.min(r.pack_min, c.pack_max)
		table.insert(out, c)
	end
	return out
end

return Dungeons
