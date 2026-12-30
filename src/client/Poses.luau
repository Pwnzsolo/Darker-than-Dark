--!strict
-- Upper-body keyframe poses for code-driven combat animation (third person). Player characters are
-- predicted under Server Authority, so AnimationTracks played outside the simulation don't run on
-- them; WeaponVisuals writes these poses to the R15 joints' Transform inside the simulation step.
--
-- Each pose gives a rotation per joint (missing joints = rest). Strikes are keyframe tracks:
-- wind-up -> through -> follow-through, sampled by the phase's progress (SwingTiming).
-- Angles: X raises an arm forward / bends an elbow / tips the torso back (+) or forward (-);
-- Y twists (+ = to the character's left); Z rolls.
local A = CFrame.Angles
local rad = math.rad

local Poses = {}

Poses.JOINTS = table.freeze({
	{ key = "waist", part = "UpperTorso", name = "Waist" },
	{ key = "neck", part = "Head", name = "Neck" },
	{ key = "rShoulder", part = "RightUpperArm", name = "RightShoulder" },
	{ key = "rElbow", part = "RightLowerArm", name = "RightElbow" },
	{ key = "lShoulder", part = "LeftUpperArm", name = "LeftShoulder" },
	{ key = "lElbow", part = "LeftLowerArm", name = "LeftElbow" },
	{ key = "root", part = "LowerTorso", name = "Root" }, -- the whole body
	-- only emotes move the legs (EmotePoses); every other pose leaves them to the walk
	{ key = "rHip", part = "RightUpperLeg", name = "RightHip" },
	{ key = "rKnee", part = "RightLowerLeg", name = "RightKnee" },
	{ key = "lHip", part = "LeftUpperLeg", name = "LeftHip" },
	{ key = "lKnee", part = "LeftLowerLeg", name = "LeftKnee" },
})

export type Pose = { [string]: CFrame }

local function P(t: { [string]: { number } }): Pose
	local out: Pose = {}
	for k, v in t do
		out[k] = A(rad(v[1] or 0), rad(v[2] or 0), rad(v[3] or 0))
	end
	return table.freeze(out)
end
Poses.make = P

Poses.POSE = (
	table.freeze({
		idle = P({}),
		-- tucked low for a dodge roll
		roll = P({
			waist = { 55, 0, 0 },
			neck = { 30, 0, 0 },
			rShoulder = { 60, 0, -20 },
			rElbow = { 90 },
			lShoulder = { 60, 0, 20 },
			lElbow = { 90 },
		}),
		-- hand over hand up a rope
		climb = P({
			neck = { 25, 0, 0 },
			rShoulder = { 165, 0, -14 },
			rElbow = { 40 },
			lShoulder = { 140, 0, 14 },
			lElbow = { 70 },
		}),
		climb_other = P({
			neck = { 25, 0, 0 },
			rShoulder = { 140, 0, -14 },
			rElbow = { 70 },
			lShoulder = { 165, 0, 14 },
			lElbow = { 40 },
		}),
		block = P({
			waist = { 0, 20, 0 },
			neck = { -5, -15, 0 },
			rShoulder = { 65, 0, -15 },
			rElbow = { 50 },
			lShoulder = { 65, 0, 20 },
			lElbow = { 75 },
		}),
		-- "left" swings wind up on the right and sweep leftwards
		windup_left = P({
			waist = { 5, -45, 0 },
			neck = { 0, 35, 0 },
			rShoulder = { 100, 0, 30 },
			rElbow = { 65 },
			lShoulder = { 35, 0, -15 },
			lElbow = { 30 },
		}),
		through_left = P({
			waist = { -5, 0, 0 },
			neck = { 0, 0, 0 },
			rShoulder = { 72, 0, -5 },
			rElbow = { 18 },
			lShoulder = { 20, 0, -5 },
			lElbow = { 20 },
		}),
		active_left = P({
			waist = { -5, 40, 0 },
			neck = { 0, -30, 0 },
			rShoulder = { 65, 0, -45 },
			rElbow = { 8 },
			lShoulder = { 10, 0, -10 },
			lElbow = { 25 },
		}),
		windup_right = P({
			waist = { 5, 40, 0 },
			neck = { 0, -30, 0 },
			rShoulder = { 80, 0, -45 },
			rElbow = { 70 },
			lShoulder = { 20, 0, -10 },
			lElbow = { 40 },
		}),
		through_right = P({
			waist = { -5, 0, 0 },
			rShoulder = { 72, 0, 10 },
			rElbow = { 18 },
			lShoulder = { 25, 0, 0 },
			lElbow = { 25 },
		}),
		active_right = P({
			waist = { -5, -40, 0 },
			neck = { 0, 30, 0 },
			rShoulder = { 65, 0, 45 },
			rElbow = { 8 },
			lShoulder = { 30, 0, -20 },
			lElbow = { 30 },
		}),
		windup_overhead = P({
			waist = { 12, 0, 0 },
			neck = { -10, 0, 0 },
			rShoulder = { 170, 0, 0 },
			rElbow = { 75 },
			lShoulder = { 120, 0, 20 },
			lElbow = { 60 },
		}),
		through_overhead = P({
			waist = { -5, 0, 0 },
			rShoulder = { 125, 0, 0 },
			rElbow = { 30 },
			lShoulder = { 90, 0, 15 },
			lElbow = { 35 },
		}),
		active_overhead = P({
			waist = { -22, 0, 0 },
			neck = { 12, 0, 0 },
			rShoulder = { 60, 0, 0 },
			rElbow = { 10 },
			lShoulder = { 45, 0, 10 },
			lElbow = { 25 },
		}),
		-- Cleave: wound right round to one side, and swung through to the other
		windup_cleave = P({
			waist = { 8, -72, 0 },
			neck = { 0, 58, 0 },
			rShoulder = { 105, 0, 48 },
			rElbow = { 55 },
			lShoulder = { 80, 0, -40 },
			lElbow = { 55 },
			root = { 0, -14, 0 },
		}),
		through_cleave = P({
			waist = { -14, 0, 0 },
			rShoulder = { 82, 0, 0 },
			rElbow = { 6 },
			lShoulder = { 55, 0, -10 },
			lElbow = { 40 },
		}),
		active_cleave = P({
			waist = { -18, 68, 0 },
			neck = { 8, -48, 0 },
			rShoulder = { 62, 0, -62 },
			rElbow = { 5 },
			lShoulder = { -25, 0, -30 },
			lElbow = { 30 },
			root = { 0, 16, 0 },
		}),
		-- Skull Crusher and Groundbreaker: both hands far back over the head, then down with the whole body
		windup_crush = P({
			waist = { 28, 0, 0 },
			neck = { -20, 0, 0 },
			rShoulder = { 168, 0, 6 },
			rElbow = { 70 },
			lShoulder = { 160, 0, -14 },
			lElbow = { 75 },
			root = { 6, 0, 0 },
		}),
		through_crush = P({
			waist = { -15, 0, 0 },
			rShoulder = { 115, 0, 0 },
			rElbow = { 15 },
			lShoulder = { 105, 0, -12 },
			lElbow = { 20 },
		}),
		active_crush = P({
			waist = { -52, 0, 0 },
			neck = { 34, 0, 0 },
			rShoulder = { 58, 0, 0 },
			rElbow = { 5 },
			lShoulder = { 52, 0, -8 },
			lElbow = { 12 },
			root = { -10, 0, 0 },
		}),
		-- Ambush: drawn back at the hip, then straight in
		windup_stab = P({
			waist = { -6, -48, 0 },
			neck = { 4, 42, 0 },
			rShoulder = { -28, 0, 18 },
			rElbow = { 105 },
			lShoulder = { 62, 0, -8 },
			lElbow = { 45 },
		}),
		through_stab = P({
			waist = { -12, -6, 0 },
			rShoulder = { 52, 0, 4 },
			rElbow = { 50 },
			lShoulder = { 30, 0, -14 },
			lElbow = { 50 },
		}),
		active_stab = P({
			waist = { -20, 34, 0 },
			neck = { 12, -28, 0 },
			rShoulder = { 86, 0, -12 },
			rElbow = { 4 },
			lShoulder = { -22, 0, -22 },
			lElbow = { 55 },
		}),
		-- a spell or a throw: gathered at the shoulder, then sent off with the whole arm
		windup_cast = P({
			waist = { 10, -28, 0 },
			neck = { -4, 24, 0 },
			rShoulder = { 118, 0, 24 },
			rElbow = { 88 },
			lShoulder = { 78, 0, 6 },
			lElbow = { 28 },
		}),
		through_cast = P({
			waist = { -4, 0, 0 },
			rShoulder = { 104, 0, 6 },
			rElbow = { 34 },
			lShoulder = { 46, 0, -8 },
			lElbow = { 45 },
		}),
		active_cast = P({
			waist = { -14, 20, 0 },
			neck = { 8, -16, 0 },
			rShoulder = { 90, 0, -6 },
			rElbow = { 4 },
			lShoulder = { -12, 0, -20 },
			lElbow = { 40 },
		}),
		-- calling something down: both arms up and open
		windup_raise = P({
			waist = { -8, 0, 0 },
			neck = { 10, 0, 0 },
			rShoulder = { 40, 0, -16 },
			rElbow = { 80 },
			lShoulder = { 40, 0, 16 },
			lElbow = { 80 },
		}),
		through_raise = P({
			waist = { 4, 0, 0 },
			rShoulder = { 105, 0, 6 },
			rElbow = { 40 },
			lShoulder = { 105, 0, -6 },
			lElbow = { 40 },
		}),
		active_raise = P({
			waist = { 14, 0, 0 },
			neck = { 12, 0, 0 },
			rShoulder = { 160, 0, 26 },
			rElbow = { 10 },
			lShoulder = { 160, 0, -26 },
			lElbow = { 10 },
		}),
		-- Rebuke and Break Away: both hands back to the chest, then out
		windup_shove = P({
			waist = { 12, 0, 0 },
			neck = { -8, 0, 0 },
			rShoulder = { 20, 0, 10 },
			rElbow = { 120 },
			lShoulder = { 20, 0, -10 },
			lElbow = { 120 },
		}),
		through_shove = P({
			waist = { -8, 0, 0 },
			rShoulder = { 60, 0, 2 },
			rElbow = { 60 },
			lShoulder = { 60, 0, -2 },
			lElbow = { 60 },
		}),
		active_shove = P({
			waist = { -24, 0, 0 },
			neck = { 16, 0, 0 },
			rShoulder = { 98, 0, 6 },
			rElbow = { 4 },
			lShoulder = { 98, 0, -6 },
			lElbow = { 4 },
		}),
		-- Hold the Line: low and leaning into it, guard arm across the front
		brace = P({
			waist = { -20, 24, 0 },
			neck = { 14, -20, 0 },
			rShoulder = { 72, 0, -22 },
			rElbow = { 62 },
			lShoulder = { 88, 0, 28 },
			lElbow = { 68 },
		}),
		-- Shield Charge: shoulder first
		charge = P({
			waist = { -34, 34, 0 },
			neck = { 26, -28, 0 },
			rShoulder = { 25, 0, 12 },
			rElbow = { 60 },
			lShoulder = { 90, 0, 26 },
			lElbow = { 85 },
		}),
		-- the floor bosses (D-070). A dive: flat out, arms swept back
		boss_dive = P({
			waist = { -30, 0, 0 },
			neck = { 45, 0, 0 },
			rShoulder = { -55, 0, 35 },
			rElbow = { 10 },
			lShoulder = { -55, 0, -35 },
			lElbow = { 10 },
			root = { -28, 0, 0 },
		}),
		-- crouched and drawn back, about to go
		boss_ready = P({
			waist = { -26, -14, 0 },
			neck = { 28, 12, 0 },
			rShoulder = { -35, 0, 30 },
			rElbow = { 70 },
			lShoulder = { 55, 0, -24 },
			lElbow = { 80 },
			root = { -8, 0, 0 },
		}),
		-- chest out, arms thrown back, everything open: a breath or a roar
		boss_roar = P({
			waist = { 22, 0, 0 },
			neck = { 20, 0, 0 },
			rShoulder = { -20, 0, 62 },
			rElbow = { 55 },
			lShoulder = { -20, 0, -62 },
			lElbow = { 55 },
		}),
		-- dazed: folded over, arms hanging
		boss_slump = P({
			waist = { -42, 10, 6 },
			neck = { -28, 0, 14 },
			rShoulder = { 38, 0, 8 },
			rElbow = { 14 },
			lShoulder = { 34, 0, -10 },
			lElbow = { 20 },
			root = { -8, 0, 0 },
		}),
		-- a bow to the guests: perfectly still, like every other Velmora in the hall
		boss_bow = P({
			waist = { -16, 0, 0 },
			neck = { -8, 0, 0 },
			rShoulder = { 48, 0, -30 },
			rElbow = { 85 },
			lShoulder = { -14, 0, -48 },
			lElbow = { 18 },
		}),
		-- flat on the back; WeaponVisuals lowers the body to the floor
		downed = P({
			neck = { 12, 0, 0 },
			rShoulder = { 25, 0, 62 },
			rElbow = { 25 },
			lShoulder = { 35, 0, -58 },
			lElbow = { 35 },
			root = { 88, 0, 0 },
		}),
		recovery = P({
			waist = { -5, 0, 0 },
			rShoulder = { 30, 0, 0 },
			rElbow = { 30 },
			lShoulder = { 10 },
			lElbow = { 20 },
		}),
		stagger = P({
			waist = { 16, 12, 0 },
			neck = { -20, 10, 0 },
			rShoulder = { -20, 0, 15 },
			rElbow = { 25 },
			lShoulder = { -10, 0, -35 },
			lElbow = { 45 },
		}),
		-- side-on, bow arm at the target, string hand at the cheek
		draw = P({
			waist = { 0, -50, 0 },
			neck = { 0, 45, 0 },
			lShoulder = { 90, 0, -45 },
			lElbow = { 5 },
			rShoulder = { 0, -26, 95 },
			rElbow = { 145 },
		}),
		-- overlay added on top of the current pose when hit, fading over a quarter second
		flinch = P({
			waist = { 18, 8, 0 },
			neck = { -15, 0, 10 },
			lShoulder = { 15, 0, -20 },
		}),
	}) :: any
) :: { [string]: Pose }

local function blend(a: Pose, b: Pose, t: number): Pose
	local out: Pose = {}
	for _, j in Poses.JOINTS do
		local ca, cb = a[j.key] or CFrame.identity, b[j.key] or CFrame.identity
		out[j.key] = ca:Lerp(cb, t)
	end
	return out
end
Poses.blend = blend

-- The strike track for an active pose key ("active_left" ...): wind-up -> through -> follow-through.
function Poses.strike(key: string, t: number): Pose?
	local dir = string.match(key, "^active_(.+)$")
	if not dir then
		return nil
	end
	local w, m, e = Poses.POSE["windup_" .. dir], Poses.POSE["through_" .. dir], Poses.POSE[key]
	if not (w and m and e) then
		return nil
	end
	if t < 0.45 then
		return blend(w, m, t / 0.45)
	end
	return blend(m, e, (t - 0.45) / 0.55)
end

-- Add `overlay` scaled by `amount` (0..1) on top of `pose`.
function Poses.add(pose: Pose, overlay: Pose, amount: number): Pose
	local out: Pose = table.clone(pose)
	for k, cf in overlay do
		out[k] = (out[k] or CFrame.identity) * CFrame.new():Lerp(cf, amount)
	end
	return out
end

return table.freeze(Poses)
