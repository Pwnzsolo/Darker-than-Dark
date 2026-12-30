--!strict
-- The dungeon queue. Pure: no Roblox services. Groups (a party, or one player alone) wait in line, and a raid takes the
-- groups at the front, one for each corner of the map: as soon as there are enough, or once the first has waited
-- `queue_wait_s`. Every dungeon has its own line. Times are seconds from any one clock.
local Matchmaker = {}

export type Group = { id: number, members: { number }, since: number }

export type State = {
	parties: number, -- groups in a full raid
	waitS: number,
	nextId: number,
	line: { Group }, -- in the order they joined
}

-- `rules` is a row of dungeons.csv.
function Matchmaker.new(rules: { parties: number, queue_wait_s: number }): State
	return { parties = rules.parties, waitS = rules.queue_wait_s, nextId = 1, line = {} }
end

function Matchmaker.groupOf(s: State, userId: number): Group?
	for _, g in s.line do
		if table.find(g.members, userId) then
			return g
		end
	end
	return nil
end

function Matchmaker.join(s: State, members: { number }, now: number): string?
	if #members == 0 then
		return "nobody"
	end
	for _, m in members do
		if Matchmaker.groupOf(s, m) then
			return "already_queued"
		end
	end
	table.insert(s.line, { id = s.nextId, members = table.clone(members), since = now })
	s.nextId += 1
	return nil
end

-- One member leaving takes the whole group out: a party raids together or not at all. Returns who was in it.
function Matchmaker.leave(s: State, userId: number): { number }?
	for i, g in s.line do
		if table.find(g.members, userId) then
			table.remove(s.line, i)
			return g.members
		end
	end
	return nil
end

-- Seconds until the raid at the front starts with whoever is there; nil when nobody waits.
function Matchmaker.left(s: State, now: number): number?
	local first = s.line[1]
	if first == nil then
		return nil
	elseif #s.line >= s.parties then
		return 0
	end
	return math.max(0, first.since + s.waitS - now)
end

-- The groups for the next raid, taken out of the line, or nil while it is still filling.
function Matchmaker.take(s: State, now: number): { Group }?
	if Matchmaker.left(s, now) ~= 0 then
		return nil
	end
	local groups = {}
	for _ = 1, math.min(s.parties, #s.line) do
		table.insert(groups, table.remove(s.line, 1) :: Group)
	end
	return groups
end

return Matchmaker
