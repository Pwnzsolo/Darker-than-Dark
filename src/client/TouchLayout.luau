--!strict
-- Where every fight button sits on a touch screen. Numbers only, so tests can check that nothing overlaps
-- (tests/specs/TouchUi.spec). The abilities lie in an arc around Attack, all within reach of the right thumb.
local TouchLayout = {}

-- The middle of a button from the bottom right corner of the screen (so x and y are negative), and its width.
export type Spot = { x: number, y: number, size: number }
export type Layout = {
	spots: { [string]: Spot },
	promptRight: number, -- the prompt buttons' right end, from the right edge
	promptBottom: number, -- and the lowest one's bottom, from the bottom edge
	promptScale: number,
}

-- From the middle of Roblox's jump button, on a phone.
local ARC: { [string]: Spot } = {
	Attack = { x = -90, y = -25, size = 84 },
	Block = { x = 8, y = -75, size = 60 },
	ability1 = { x = -175, y = -2, size = 50 },
	ability2 = { x = -168, y = -66, size = 50 },
	ability3 = { x = -119, y = -108, size = 50 },
	ability4 = { x = -54, y = -105, size = 50 },
	ability5 = { x = -176, y = -130, size = 58 },
	Dodge = { x = 10, y = -141, size = 54 },
	Sprint = { x = -52, y = -167, size = 50 },
}
local TOP = { "Bag", "Emote", "View" } -- along the top edge, out of the fight; View only in the village
local BELT, GAP, EDGE = 44, 6, 10

-- Where Roblox puts its jump button's middle: 70 px in the corner on phones, 120 px further in on tablets.
function TouchLayout.jump(small: boolean): (number, number)
	if small then
		return -60, -55
	end
	return -110, -150
end

-- `w` and `h`: the screen without its notch; `jumpX`, `jumpY`: the jump button's middle from the bottom right corner.
function TouchLayout.at(w: number, h: number, small: boolean, jumpX: number, jumpY: number): Layout
	local spread, grow = if small then 1 else 1.5, if small then 1 else 1.35
	local spots: { [string]: Spot } = {}
	local left = 0
	for name, s in ARC do
		local spot = { x = jumpX + s.x * spread, y = jumpY + s.y * spread, size = s.size * grow }
		spots[name] = spot
		left = math.min(left, spot.x - spot.size / 2)
	end
	local top = if small then 44 else 54
	for i, name in TOP do
		spots[name] = { x = -EDGE - top / 2 - (i - 1) * (top + 8), y = -h + 8 + top / 2, size = top }
	end
	-- the belt in a row beside the arc, in two on a narrow phone, where a row would reach the thumbstick
	local belt = if small then BELT else BELT * 1.25
	local columns = if w >= 640 then 5 else 3
	local right = left - 12
	for i = 1, 5 do
		local col, row = (i - 1) % columns, (i - 1) // columns
		spots["belt" .. i] = {
			x = right - belt / 2 - (columns - 1 - col) * (belt + GAP),
			y = -EDGE - belt / 2 - row * (belt + GAP),
			size = belt,
		}
	end
	local rows = math.ceil(5 / columns)
	return {
		spots = spots,
		promptRight = right,
		promptBottom = -EDGE - rows * (belt + GAP) - 2,
		promptScale = if small then 1 else 1.25,
	}
end

return TouchLayout
