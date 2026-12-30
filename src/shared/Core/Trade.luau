--!strict
-- Two players at a table in the village: what each puts in, and when both agree (D-054). Pure: no Roblox services.
-- Nothing changes hands here. Trade.halves works out what each side's save has to say, and Saves.deal carries it out.
--
-- Against tricks: any change takes back both players' yes, nobody can say yes for a moment after a change, and a yes
-- counts only for the table the player was looking at (`rev`).
local Profile = require("./Profile")
local RaidLedger = require("./RaidLedger")

local Trade = {}

export type Side = { userId: number, items: { [string]: number }, gold: number, ready: boolean }

export type Table = {
	id: string,
	sides: { Side }, -- two
	rev: number, -- goes up with every change
	changedAt: number,
	busy: boolean, -- being carried out: nothing can change
}

function Trade.new(id: string, a: number, b: number, now: number): Table
	local function side(userId: number): Side
		return { userId = userId, items = {}, gold = 0, ready = false }
	end
	return { id = id, sides = { side(a), side(b) }, rev = 1, changedAt = now, busy = false }
end

-- This player's side, then the other one.
function Trade.sides(t: Table, userId: number): (Side, Side)
	if t.sides[1].userId == userId then
		return t.sides[1], t.sides[2]
	end
	return t.sides[2], t.sides[1]
end

local function changed(t: Table, now: number)
	t.rev += 1
	t.changedAt = now
	for _, s in t.sides do
		s.ready = false
	end
end

-- Put `units` of an item on the table; 0 takes it off. `inUse`: what the player wears or carries.
function Trade.put(
	t: Table,
	userId: number,
	uid: string,
	units: number,
	profile: Profile.Profile,
	inUse: { [string]: boolean },
	most: number,
	now: number
): string?
	local mine = Trade.sides(t, userId)
	if t.busy then
		return "trading"
	elseif units == 0 then
		if mine.items[uid] then
			mine.items[uid] = nil
			changed(t, now)
		end
		return nil
	end
	local item = profile.items[uid]
	if item == nil then
		return "not_owned"
	elseif item.raid ~= nil then
		return "in_raid"
	elseif inUse[uid] then
		return "in_use"
	elseif not (units >= 1 and units <= item.quantity) or units % 1 ~= 0 then
		return "bad_quantity"
	end
	if mine.items[uid] == nil then
		local n = 0
		for _ in mine.items do
			n += 1
		end
		if n >= most then
			return "table_full"
		end
	end
	if mine.items[uid] ~= units then
		mine.items[uid] = units
		changed(t, now)
	end
	return nil
end

function Trade.gold(t: Table, userId: number, gold: number, profile: Profile.Profile, now: number): string?
	local mine = Trade.sides(t, userId)
	if t.busy then
		return "trading"
	elseif not (gold >= 0) or gold % 1 ~= 0 then
		return "bad_quantity"
	elseif gold > profile.gold then
		return "not_enough_gold"
	end
	if mine.gold ~= gold then
		mine.gold = gold
		changed(t, now)
	end
	return nil
end

-- Say yes to the table as it was at `rev`, or take it back.
function Trade.ready(t: Table, userId: number, yes: boolean, rev: number, now: number, waitS: number): string?
	local mine = Trade.sides(t, userId)
	if t.busy then
		return "trading"
	elseif not yes then
		mine.ready = false
		return nil
	elseif rev ~= t.rev or now - t.changedAt < waitS then
		return "look_again"
	end
	local any = false
	for _, s in t.sides do
		any = any or s.gold > 0 or next(s.items) ~= nil
	end
	if not any then
		return "nothing"
	end
	mine.ready = true
	return nil
end

function Trade.agreed(t: Table): boolean
	return t.sides[1].ready and t.sides[2].ready
end

-- Both profiles with their half of the deal written in, or why not and whose side it is about. A whole item keeps its
-- id; part of a stack gets a new one.
function Trade.halves(
	t: Table,
	profiles: { Profile.Profile },
	db: Profile.Db,
	newUid: () -> string
): ({ Profile.Profile }?, string?, number?)
	local moved: { { RaidLedger.Item } } = { {}, {} } -- what each side gives
	for i, side in t.sides do
		for uid, units in side.items do
			local item = profiles[i].items[uid]
			if item == nil or item.raid ~= nil or units > item.quantity then
				return nil, "not_owned", side.userId
			end
			local copy = table.clone(item)
			copy.affixes = if item.affixes then table.clone(item.affixes) else nil
			copy.quantity = units
			if units < item.quantity then
				copy.uid = newUid()
			end
			table.insert(moved[i], copy)
		end
	end
	local out: { Profile.Profile } = {}
	for i, side in t.sides do
		local other = 3 - i
		local signed, why = Profile.sign(profiles[i], db, {
			id = t.id,
			give = table.clone(side.items),
			get = moved[other],
			gold = t.sides[other].gold - side.gold,
		})
		if signed == nil then
			return nil, why, side.userId
		end
		out[i] = signed
	end
	return out, nil, nil
end

return Trade
