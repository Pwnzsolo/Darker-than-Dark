--!strict
-- One doorway's door: open or closed, and locked or not. Pure. Anyone can turn the lock from either side, which takes
-- a few seconds (the server times it), so a lock buys time but never keeps players out for good. Monsters can't
-- open, unlock or break doors: a closed door keeps them out (D-041). A Warrior can bar one for a while: until the bar
-- falls nobody opens or unlocks it, from either side.
local Door = {}

export type Door = {
	open: boolean,
	locked: boolean,
	barred: boolean,
}

function Door.new(): Door
	return { open = false, locked = false, barred = false }
end

-- Open or close it. False if it is locked.
function Door.use(d: Door): boolean
	if d.locked then
		return false
	end
	d.open = not d.open
	return true
end

-- Lock or unlock it. False if it is open, which can't be locked, or barred.
function Door.turnLock(d: Door): boolean
	if d.open or d.barred then
		return false
	end
	d.locked = not d.locked
	return true
end

-- Slam it shut and bar it. False if it is barred already.
function Door.bar(d: Door): boolean
	if d.barred then
		return false
	end
	d.open, d.locked, d.barred = false, true, true
	return true
end

-- The bar falls, and with it the lock.
function Door.unbar(d: Door)
	if d.barred then
		d.locked, d.barred = false, false
	end
end

return Door
