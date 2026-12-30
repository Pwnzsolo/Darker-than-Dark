--!strict
-- How each emote (shared/Emotes) moves: a pose for every moment since it began. Same angles as client/Poses, plus the
-- legs. `drop` lowers the hips, in studs, for bent knees. WeaponVisuals plays them; the weapon is put away meanwhile.
local Poses = require(script.Parent:WaitForChild("Poses"))

local EmotePoses = {}

local sin, cos, abs, pi = math.sin, math.cos, math.abs, math.pi
type Angles = { [string]: { number } }

local function pose(t: Angles, drop: number?, side: number?): Poses.Pose
	local out: any = table.clone(Poses.make(t))
	if drop or side then
		out.root = CFrame.new(side or 0, -(drop or 0), 0) * (out.root or CFrame.identity)
	end
	return out
end

-- 0 to 1 and back to rest: eases in from `a` over `len` seconds.
local function ease(t: number, a: number, len: number): number
	local x = math.clamp((t - a) / len, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Knees bent by `a` degrees with the feet staying under the body, and how far that lowers the hips.
local LEG = 1.05 -- half a leg, studs
local function squat(t: Angles, a: number): number
	t.rHip, t.lHip = { a }, { a }
	t.rKnee, t.lKnee = { -2 * a }, { -2 * a }
	return 2 * LEG * (1 - cos(math.rad(a)))
end

local PLAY: { [string]: (number) -> Poses.Pose } = {}

function PLAY.wave(t)
	local w = sin(t * 11)
	return pose({
		waist = { 0, 0, 6 },
		neck = { 6, 0, -10 + 3 * w },
		rShoulder = { 165, 0, 14 + 6 * w },
		rElbow = { 22 + 6 * w, 0, 24 * w },
		lShoulder = { -8, 0, -14 },
		lElbow = { 30 },
	})
end

-- Wings flap twice a beat, knees bounce, and the head pecks at every fourth.
function PLAY.chicken(t)
	local beat = t * 2.1 -- beats
	local flap = abs(sin(beat * 2 * pi))
	local peck = math.max(0, sin(beat * pi / 2)) ^ 6
	local sway = sin(beat * pi)
	local a: Angles = {
		waist = { -16 - 14 * peck, 9 * sway, 5 * sway },
		neck = { 14 - 42 * peck, 0, 0 },
		rShoulder = { -14, 0, 30 + 46 * flap },
		rElbow = { 128 },
		lShoulder = { -14, 0, -30 - 46 * flap },
		lElbow = { 128 },
	}
	local drop = squat(a, 22 + 14 * abs(sin(beat * pi)))
	return pose(a, drop, 0.18 * sway)
end

-- Bent double, shaking, one hand slapping the knee.
function PLAY.laugh(t)
	local shake = sin(t * 26)
	local fit = 0.6 + 0.4 * sin(t * 2.3) -- comes in waves
	local slap = math.max(0, sin(t * 9)) ^ 3
	local a: Angles = {
		waist = { -34 * fit - 4 + 5 * shake, 0, 3 * shake },
		neck = { 30 * fit + 6 * shake, 0, 4 * shake },
		rShoulder = { 56 + 26 * slap, 0, 6 },
		rElbow = { 30 + 34 * slap },
		lShoulder = { 34, 0, 24 },
		lElbow = { 98 },
	}
	return pose(a, squat(a, 16 + 6 * fit))
end

-- Both arms, then one side, then the other, with a kiss for the biceps.
function PLAY.flex(t)
	local pump = 8 * sin(t * 8)
	local both = 1 - ease(t, 1.6, 0.35)
	local side = if t < 3.3 then 1 else 1 - 2 * ease(t, 3.3, 0.4)
	local function mix(a: number, b: number): number
		return a * both + b * (1 - both)
	end
	local right, left = math.max(side, 0), math.max(-side, 0) -- whose turn
	local a: Angles = {
		waist = { mix(8, 4), mix(0, 26 * side), 0 },
		neck = { mix(6, -4), mix(0, -62 * side), 0 },
		rShoulder = {
			mix(90, 84 * right), -- palms up, so the fists rise
			0,
			mix(88, 30 + 60 * right),
		},
		rElbow = { mix(112, 50 + 66 * right) + pump },
		lShoulder = { mix(90, 84 * left), 0, -mix(88, 30 + 60 * left) },
		lElbow = { mix(112, 50 + 66 * left) + pump },
	}
	return pose(a, squat(a, 14))
end

-- Hand to the brow, a wobble, and down like a felled tree. A foot twitches at the end.
function PLAY.faint(t)
	local woe = ease(t, 0, 0.5)
	local fall = ease(t, 1.7, 0.55)
	local wobble = 7 * sin(t * 7) * woe * (1 - fall)
	local twitch = if t > 4.2 and t < 4.7 then 24 * abs(sin((t - 4.2) * 4 * pi)) else 0
	local a: Angles = {
		waist = { 12 * woe * (1 - fall), 0, wobble },
		neck = { 26 * woe * (1 - fall) + 10 * fall, 0, 10 * woe },
		rShoulder = { 128 * woe * (1 - fall) + 24 * fall, 0, -18 * woe * (1 - fall) + 74 * fall },
		rElbow = { 112 * woe * (1 - fall) + 14 * fall },
		lShoulder = { -14 * woe * (1 - fall) + 30 * fall, 0, -26 * woe * (1 - fall) - 70 * fall },
		lElbow = { 20 },
		rHip = { 14 * fall + twitch },
		rKnee = { -24 * fall - twitch },
		root = { 88 * fall, 0, wobble },
	}
	return pose(a)
end
EmotePoses.lies = function(id: string, t: number): number -- how far the hips are on their way to the floor
	return if id == "faint" then ease(t, 1.7, 0.55) else 0
end

-- The world's smallest violin, played for whoever is complaining.
function PLAY.violin(t)
	local bow = sin(t * 5) + 0.35 * sin(t * 13)
	local sway = sin(t * 1.7)
	return pose({
		waist = { -4, 12 + 8 * sway, 5 * sway },
		neck = { -14, 26, 16 },
		lShoulder = { 84, 0, 24 },
		lElbow = { 62, 0, 6 * sin(t * 21) },
		rShoulder = { 74, 0, -14 + 18 * bow },
		rElbow = { 92 - 26 * bow },
	})
end

-- No bones at all: a wave that runs up the body and out through the arms.
function PLAY.noodle(t)
	local w = t * 6.5
	local a: Angles = {
		root = { 0, 10 * sin(w / 2), 7 * sin(w) },
		waist = { 6 * cos(w), 14 * sin(w / 2), 18 * sin(w - 0.7) },
		neck = { 8 * cos(w), 0, 24 * sin(w - 1.4) },
		rShoulder = { 30 + 26 * sin(w - 1.6), 0, 62 + 34 * sin(w - 1.6) },
		rElbow = { 42 + 40 * sin(w - 2.6) },
		lShoulder = { 30 - 26 * sin(w - 1.6), 0, -62 + 34 * sin(w - 1.6) },
		lElbow = { 42 - 40 * sin(w - 2.6) },
	}
	local drop = squat(a, 18 + 12 * sin(w * 2) / 2)
	return pose(a, drop, 0.2 * sin(w))
end

-- A flourish of the hand, one leg back, and right down to the floor.
function PLAY.bow(t)
	local down = ease(t, 0.7, 0.6) * (1 - ease(t, 2.9, 0.7))
	local twirl = if t < 1.4 then sin(t * 13) * (1 - ease(t, 0.9, 0.5)) else 0
	return pose({
		waist = { -62 * down, 0, 0 },
		neck = { -8 * down + 6, 0, 0 },
		rShoulder = { 96 - 50 * down, 0, 30 * (1 - down) - 34 * down + 14 * twirl },
		rElbow = { 46 + 40 * down + 30 * twirl },
		lShoulder = { 10 - 64 * down, 0, -26 - 34 * down },
		lElbow = { 24 },
		lHip = { -20 * down },
		lKnee = { -12 * down },
		rHip = { 16 * down },
		rKnee = { -10 * down },
	}, 0.12 * down)
end

-- The pose `t` seconds into this emote, or nil if there is no such emote.
function EmotePoses.at(id: string, t: number): Poses.Pose?
	local play = PLAY[id]
	return if play then play(t) else nil
end

return EmotePoses
