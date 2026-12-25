--!strict
-- One doorway's door: open or closed, and locked or not. Pure. Anyone can turn the lock from either side, which takes
-- a few seconds (the server times it), so a lock buys time but never keeps players out for good. Monsters can't
-- open, unlock or break doors: a closed door keeps them out (D-041).
local Door = {}

export type Door = {
	open: boolean,
	locked: boolean,
}

function Door.new(): Door
	return { open = false, locked = false }
end

-- Open or close it. False if it is locked.
function Door.use(d: Door): boolean
	if d.locked then
		return false
	end
	d.open = not d.open
	return true
end

-- Lock or unlock it. False if it is open: an open door can't be locked.
function Door.turnLock(d: Door): boolean
	if d.open then
		return false
	end
	d.locked = not d.locked
	return true
end

return Door
