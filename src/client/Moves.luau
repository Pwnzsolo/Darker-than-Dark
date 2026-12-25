--!strict
-- How ability blows are posed (T-051): the wind-up while the server says the character is casting, then the
-- strike from the moment it lands. Third person (WeaponVisuals) and first person (ViewModel) ask the same
-- question, so both show the same moment. Another class adds its blows to MOVES and their poses to Poses,
-- WeaponVisuals.GRIP and ViewModel.POSE.
local Moves = {}

-- `pose`: the wind-up, through and active poses with this ending. `strike`: seconds from the wind-up to the end
-- of the arc. `follow`: seconds it stays there, so the weight of it is seen.
type Move = { pose: string, strike: number, follow: number }
local MOVES: { [string]: Move } = {
	war_cleave = { pose = "cleave", strike = 0.2, follow = 0.14 },
	war_crush = { pose = "crush", strike = 0.17, follow = 0.24 },
	war_groundbreaker = { pose = "crush", strike = 0.17, follow = 0.34 },
}
Moves.CONTACT = 0.45 -- share of the strike at which the weapon meets its target (Poses.strike)

type Strike = { move: Move, at: number, pause: number }
local strikes: { [Model]: Strike } = setmetatable({}, { __mode = "k" }) :: any

-- An ability went off. Returns the seconds until its weapon lands, or nil if it isn't a blow.
function Moves.released(m: Model, id: string): number?
	local move = MOVES[id]
	if not move then
		return nil
	end
	strikes[m] = { move = move, at = os.clock(), pause = 0 }
	return move.strike * Moves.CONTACT
end

-- Hit-stop: the weapon stops in what it hit for a moment.
function Moves.pause(m: Model, seconds: number)
	local s = strikes[m]
	if s then
		s.pause = math.max(s.pause, seconds)
	end
end

-- The pose to show now: its key ("windup_cleave", "active_cleave"), the phase, and progress through the strike.
-- nil when no blow is under way.
function Moves.current(m: Model): (string?, string, number)
	local s = strikes[m]
	if s then
		local t = os.clock() - s.at
		local contact = s.move.strike * Moves.CONTACT
		if t > contact then
			t = math.max(contact, t - s.pause)
		end
		if t < s.move.strike + s.move.follow and m:GetAttribute("CombatPhase") ~= "stagger" then
			return "active_" .. s.move.pose, "active", math.min(1, t / s.move.strike)
		end
		strikes[m] = nil
	end
	local casting = m:GetAttribute("Casting") :: string?
	local move = casting and MOVES[casting]
	if move then
		return "windup_" .. move.pose, "windup", 0
	end
	return nil, "idle", 0
end

return Moves
