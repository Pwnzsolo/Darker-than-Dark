--!strict
-- A fallen teammate's way back. Pure: no Roblox services.
--
-- Someone who dies while a teammate still stands doesn't leave the dungeon yet. Their soul lies where they fell. A
-- teammate picks it up and carries it to a Shrine of Return, which spends the soul and stands them up again with empty
-- hands: what they carried stays on their body. If whoever carries a soul dies, leaves or gets out, it stays where they
-- were. Once nobody of their party is left standing, the fallen go home.
local Souls = {}

export type Soul = {
	owner: number, -- user id
	party: string,
	carrier: number?,
	order: number, -- the first to fall is the first to return
}

export type Book = { souls: { [number]: Soul }, fallen: number }

function Souls.new(): Book
	return { souls = {}, fallen = 0 }
end

function Souls.fall(book: Book, owner: number, party: string)
	book.fallen += 1
	book.souls[owner] = { owner = owner, party = party, carrier = nil, order = book.fallen }
end

-- Returned, gave up, or left the game.
function Souls.gone(book: Book, owner: number)
	book.souls[owner] = nil
end

-- Returns why not, or nil when `by` carries it now.
function Souls.take(book: Book, owner: number, by: number, party: string?): string?
	local soul = book.souls[owner]
	if soul == nil or soul.carrier ~= nil then
		return "gone"
	elseif by == owner or soul.party ~= party then
		return "not_yours"
	end
	soul.carrier = by
	return nil
end

function Souls.drop(book: Book, owner: number)
	local soul = book.souls[owner]
	if soul then
		soul.carrier = nil
	end
end

-- The souls someone carries, the longest fallen first.
function Souls.carried(book: Book, by: number): { Soul }
	local out: { Soul } = {}
	for _, soul in book.souls do
		if soul.carrier == by then
			table.insert(out, soul)
		end
	end
	table.sort(out, function(a: Soul, b: Soul)
		return a.order < b.order
	end)
	return out
end

-- Whom a fallen player watches: the teammate after `current`, round and round; the first when `current` is gone. With
-- `stay` they keep the one they have while that one stands.
function Souls.watch(standing: { number }, current: number?, stay: boolean): number?
	local at = if current then table.find(standing, current) else nil
	if at == nil then
		return standing[1]
	elseif stay then
		return current
	end
	return standing[at % #standing + 1]
end

return Souls
