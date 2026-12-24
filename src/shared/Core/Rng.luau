--!strict
-- Deterministic, seedable random number generator (mulberry32). Same sequence on Roblox servers,
-- in Lune tests and in any replay tool, which Roblox's Random does not guarantee across hosts.

local Rng = {}
Rng.__index = Rng

export type Rng = typeof(setmetatable({} :: { state: number }, Rng))

-- 32-bit multiply without losing precision in doubles.
local function imul(a: number, b: number): number
	local aHi, aLo = bit32.rshift(a, 16), bit32.band(a, 0xFFFF)
	local bHi, bLo = bit32.rshift(b, 16), bit32.band(b, 0xFFFF)
	local hi = bit32.band(aHi * bLo + aLo * bHi, 0xFFFF)
	return bit32.band(aLo * bLo + bit32.lshift(hi, 16), 0xFFFFFFFF)
end

function Rng.new(seed: number): Rng
	return setmetatable({ state = bit32.band(math.floor(seed), 0xFFFFFFFF) }, Rng)
end

-- Returns a float in [0, 1).
function Rng.next(self: Rng): number
	self.state = bit32.band(self.state + 0x6D2B79F5, 0xFFFFFFFF)
	local t = self.state
	t = imul(bit32.bxor(t, bit32.rshift(t, 15)), bit32.bor(t, 1))
	t = bit32.bxor(t, t + imul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)))
	t = bit32.band(t, 0xFFFFFFFF)
	return bit32.bxor(t, bit32.rshift(t, 14)) / 4294967296
end

-- Returns an integer in [lo, hi].
function Rng.int(self: Rng, lo: number, hi: number): number
	return lo + math.floor(self:next() * (hi - lo + 1))
end

return Rng
