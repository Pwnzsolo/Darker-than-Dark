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
	rog_ambush = { pose = "stab", strike = 0.13, follow = 0.16 },
	rog_smoke_vial = { pose = "cast", strike = 0.15, follow = 0.1 },
	rog_nightfall = { pose = "raise", strike = 0.15, follow = 0.25 },
	rng_break_away = { pose = "shove", strike = 0.12, follow = 0.12 },
	rng_black_rain = { pose = "raise", strike = 0.15, follow = 0.25 },
	mag_kindle = { pose = "cast", strike = 0.16, follow = 0.16 },
	mag_firebolt = { pose = "cast", strike = 0.14, follow = 0.2 },
	mag_flame_wall = { pose = "raise", strike = 0.18, follow = 0.25 },
	mag_frost_lance = { pose = "cast", strike = 0.14, follow = 0.2 },
	mag_chain_lightning = { pose = "cast", strike = 0.14, follow = 0.2 },
	mag_winters_hold = { pose = "crush", strike = 0.17, follow = 0.3 },
	mag_false_dawn = { pose = "raise", strike = 0.18, follow = 0.3 },
	mag_ward = { pose = "cast", strike = 0.16, follow = 0.2 },
	cle_hallow = { pose = "crush", strike = 0.17, follow = 0.24 },
	cle_rebuke = { pose = "shove", strike = 0.14, follow = 0.24 },
	cle_lifeline = { pose = "cast", strike = 0.14, follow = 0.3 },
	cle_judgement = { pose = "raise", strike = 0.16, follow = 0.4 },
	cle_kindred_ward = { pose = "cast", strike = 0.16, follow = 0.2 },
	cle_binding_chain = { pose = "cast", strike = 0.14, follow = 0.2 },
	cle_last_light = { pose = "raise", strike = 0.2, follow = 0.45 },
	war_brace = { pose = "shove", strike = 0.15, follow = 0.25 },
	war_hook = { pose = "cast", strike = 0.14, follow = 0.3 },
	war_leap = { pose = "crush", strike = 0.45, follow = 0.25 },
	mag_undertow = { pose = "raise", strike = 0.16, follow = 0.3 },
	rog_caltrops = { pose = "cast", strike = 0.15, follow = 0.1 },
	rog_decoy = { pose = "cast", strike = 0.15, follow = 0.1 },
	rog_swap = { pose = "cast", strike = 0.12, follow = 0.15 },
	cle_intercede = { pose = "shove", strike = 0.3, follow = 0.2 },
	cle_light_wall = { pose = "raise", strike = 0.18, follow = 0.3 },
	cle_great_bell = { pose = "crush", strike = 0.17, follow = 0.34 },
	nec_raise = { pose = "raise", strike = 0.18, follow = 0.3 },
	nec_grasp = { pose = "crush", strike = 0.17, follow = 0.24 },
	nec_spear = { pose = "cast", strike = 0.14, follow = 0.2 },
	nec_burst = { pose = "cast", strike = 0.14, follow = 0.24 },
	nec_army = { pose = "raise", strike = 0.2, follow = 0.45 },
	nec_upon = { pose = "shove", strike = 0.13, follow = 0.2 },
	nec_miasma = { pose = "raise", strike = 0.18, follow = 0.25 },
	nec_siphon = { pose = "cast", strike = 0.14, follow = 0.24 },
	nec_giant = { pose = "raise", strike = 0.2, follow = 0.45 },
	pal_radiance = { pose = "raise", strike = 0.16, follow = 0.25 },
	pal_smite = { pose = "crush", strike = 0.17, follow = 0.24 },
	pal_shield = { pose = "cleave", strike = 0.16, follow = 0.16 },
	pal_banner = { pose = "crush", strike = 0.17, follow = 0.3 },
	pal_wings = { pose = "crush", strike = 0.5, follow = 0.3 },
	pal_lay = { pose = "cast", strike = 0.14, follow = 0.3 },
	pal_lance = { pose = "shove", strike = 0.3, follow = 0.2 },
	pal_blind = { pose = "shove", strike = 0.14, follow = 0.24 },
	pal_hammer = { pose = "cleave", strike = 0.18, follow = 0.16 },
	pal_sanctum = { pose = "raise", strike = 0.2, follow = 0.4 },
	shk_dusk = { pose = "raise", strike = 0.15, follow = 0.2 },
	shk_reap = { pose = "cleave", strike = 0.2, follow = 0.16 },
	shk_spikes = { pose = "crush", strike = 0.17, follow = 0.24 },
	shk_eclipse = { pose = "raise", strike = 0.18, follow = 0.4 },
	shk_price = { pose = "shove", strike = 0.14, follow = 0.2 },
	shk_lance = { pose = "cast", strike = 0.14, follow = 0.2 },
	shk_chains = { pose = "crush", strike = 0.17, follow = 0.3 },
	shk_terror = { pose = "shove", strike = 0.14, follow = 0.3 },
	shk_blade = { pose = "raise", strike = 0.16, follow = 0.3 },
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
