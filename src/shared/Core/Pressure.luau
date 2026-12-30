--!strict
-- How hard a pack presses one player (Data/Enemies/floor_pressure.csv, D-062): how many strike at once, how far apart their
-- blows fall, how long a warning each one gives. On the first floor a pack takes turns, so a new player can see each
-- blow coming and answer it; deeper down they learn to do without. Only against players: servants get no such mercy.
-- Pure. Metres and seconds.
local Hollowed = require("./Hollowed")

local Pressure = {}

type Vec = Hollowed.Vec
type Scored = { one: One, score: number }

export type Row = {
	floor: number,
	attackers: number, -- most that go for one player at a time; each player of a party has their own
	blow_gap_s: number, -- between the start of one monster's blow at a player and the next one's
	first_blow_s: number, -- a monster that has just reached a player waits this long
	windup_mult: number, -- how much longer the wind-up of an everyday blow is
	strike_speed: number, -- share of its speed while it strikes: stepping back is an answer
	reach_mult: number, -- share of its reach an everyday blow has: whoever has stepped back is out of it
	entrance_pack: number, -- most together in a room next to an entrance, one more in the rooms behind; 0 = as they come
	pack_max: number, -- most in any pack; 0 = as layout_packs.csv says
	room_max: number, -- most in one room, however big; 0 = no limit
}

export type One = {
	id: any,
	order: number, -- never the same for two of them: settles a tie
	target: any, -- the player it is after
	d: number, -- how far away they are
	elite: boolean,
	busy: boolean, -- in the middle of a blow
}

export type State = {
	turns: { [any]: any }, -- monster -> the player it may go for
	metAt: { [any]: { target: any, at: number } }, -- since when it is within reach of them
	blowAt: { [any]: number }, -- player -> when the last blow at them began
}

Pressure.NEAR_M = 7 -- only those this near compete for a turn
Pressure.HOLD_M = 3.4 -- where the others wait
Pressure.LET_GO_M = 5.5 -- further off than this it isn't fighting them yet
local KEEP_M = 1.2 -- whoever has the turn keeps it unless another is nearer by this much
local ELITE_M = 3 -- an elite goes first, as if it were this much nearer

-- One row for each floor.
function Pressure.rows(rows: { any }): { [number]: Row }
	local out = {}
	for _, r in rows do
		out[r.floor] = r
	end
	return out
end

function Pressure.new(): State
	return { turns = {}, metAt = {}, blowAt = {} }
end

-- Share out the turns among everyone who is after a player.
function Pressure.assign(s: State, rows: (One) -> Row?, list: { One })
	local by: { [any]: { Scored } } = {}
	for _, one in list do
		if one.d <= Pressure.NEAR_M then
			local score = one.d
			if s.turns[one.id] == one.target then
				score -= KEEP_M
			end
			if one.elite then
				score -= ELITE_M
			end
			if one.busy then
				score -= 100
			end
			by[one.target] = by[one.target] or {}
			table.insert(by[one.target], { one = one, score = score })
		end
	end
	local turns = {}
	for target, all in by do
		table.sort(all, function(a: Scored, b: Scored): boolean
			if a.score ~= b.score then
				return a.score < b.score
			end
			return a.one.order < b.one.order
		end)
		for i, x in all do
			local row = rows(x.one)
			if row == nil or i <= row.attackers then
				turns[x.one.id] = target
			end
		end
	end
	s.turns = turns
	-- forget whoever is gone, or has turned to somebody else
	local after = {}
	for _, one in list do
		after[one.id] = one
	end
	for id, met in s.metAt do
		local one = after[id]
		if not one or one.target ~= met.target or one.d > Pressure.LET_GO_M then
			s.metAt[id] = nil
		end
	end
	local hunted = {}
	for _, one in list do
		hunted[one.target] = true
	end
	for target in s.blowAt do
		if not hunted[target] then
			s.blowAt[target] = nil
		end
	end
end

function Pressure.may(s: State, id: any, target: any): boolean
	return s.turns[id] == target
end

-- It is within reach and wants to strike. True if the blow may begin now; then it counts as begun.
function Pressure.blow(s: State, row: Row, now: number, id: any, target: any): boolean
	local met = s.metAt[id]
	if not met or met.target ~= target then
		met = { target = target, at = now }
		s.metAt[id] = met
	end
	local last = s.blowAt[target]
	if now - met.at < row.first_blow_s or (last ~= nil and now - last < row.blow_gap_s) then
		return false
	end
	s.blowAt[target] = now
	return true
end

-- Where one without a turn goes: nil to stay where it is. It lets the others by and doesn't crowd the player.
function Pressure.hold(self: Vec, target: Vec): Vec?
	local x, z = self.x - target.x, self.z - target.z
	local d = math.sqrt(x * x + z * z)
	if d >= Pressure.HOLD_M - 0.6 then
		return nil
	elseif d < 1e-3 then
		x, z, d = 1, 0, 1
	end
	local k = Pressure.HOLD_M / d
	return { x = target.x + x * k, y = self.y, z = target.z + z * k }
end

-- A pack of `count` in a room `doors` doors from the nearest entrance, with `there` monsters in it already: how many
-- of them stand there, and whether they may be of the big kind.
function Pressure.pack(row: Row?, doors: number, count: number, there: number): (number, boolean)
	if not row then
		return count, true
	end
	local big = true
	if row.pack_max > 0 then
		count = math.min(count, row.pack_max)
	end
	if row.entrance_pack > 0 and doors <= 2 then
		count = math.min(count, row.entrance_pack + math.max(doors, 1) - 1)
		big = doors > 1
	end
	if row.room_max > 0 then
		count = math.min(count, math.max(0, row.room_max - there))
	end
	return count, big
end

return Pressure
