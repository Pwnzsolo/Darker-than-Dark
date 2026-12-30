--!strict
-- How each kind of monster carries itself (D-110): its walk, run, rest and blows. Gait turns these into motion.
--
-- Angles as in Poses: X raises a limb forward or tips the torso back (+), Y turns to the monster's left (+), Z rolls.
-- Front is -Z. Lengths are shares of the leg's length (without legs: of how high the hips are), so they grow with it.
-- The bodies are made of stiff pieces: an elbow bent much past 60 degrees shows its gap from outside.
local Styles = {}

local rad = math.rad

export type Pose = { [string]: CFrame }

-- What the walk and the run look like.
export type Manner = {
	stride: number, -- how far a foot travels on the ground
	beat: number, -- strides a second it would like; faster than that it leaves the ground between steps
	lift: number, -- how high a foot is raised
	crouch: number,
	bob: number,
	sway: number, -- hips from side to side
	roll: number, -- degrees the body tips over the foot it stands on
	twist: number, -- degrees the hips turn with the step; the chest turns against them
	lean: number, -- degrees forward: a third in the hips, the rest in the chest
	swing: number, -- degrees the arms swing
	arms: { number }, -- shoulder forward, shoulder out, elbow
	apart: number, -- how far one arm is behind the other, in strides (0.5: in turn; less: a lope)
	limp: number, -- how far it sinks on its right foot
}
-- Poses of a blow by the right hand. `root` may also move the hips: { x, y, z angles, then right, up, back }.
export type Blow = {
	ready: Pose,
	hit: Pose,
	follow: Pose,
	swap: boolean, -- the hands take turns
	aims: boolean?, -- the pose is reached early and held to the very end: a bow
}
export type Style = {
	-- "legs": steps. "glide": no legs under the gown. "hop": one lump that heaves itself along.
	kind: string,
	attack: string, -- its everyday row in attacks.csv, for how long the blow and the recovery last
	walk: Manner,
	run: Manner,
	paces: { number }, -- studs a second: still walking, fully running
	turn: number, -- how quickly it turns (higher = quicker)
	breath: { number }, -- breaths a second, degrees
	look: { number }, -- seconds between glances, degrees
	hunch: number, -- degrees its chest hangs forward when it stands
	cock: number, -- degrees its head hangs to one side
	hover: number, -- glide: how far it floats up and down
	blow: Blow,
	others: { [string]: Blow }, -- by row in attacks.csv
	neck: number?, -- how much of a boss move's nod it takes, 1 if left out
}

local function P(t: { [string]: { number } }): Pose
	local out: Pose = {}
	for k, v in t do
		out[k] = CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0)
			* CFrame.Angles(rad(v[1] or 0), rad(v[2] or 0), rad(v[3] or 0))
	end
	return out
end
Styles.P = P

local function with(base: any, over: { [string]: any }): any
	local out = table.clone(base)
	for k, v in over do
		out[k] = v
	end
	return out
end

-- Blows -----------------------------------------------------------------------------------------------

local STAB: Blow = {
	swap = false,
	ready = P({
		root = { -6, -26, 0, 0, -0.16, 0.22 },
		waist = { -8, -38, 0 },
		neck = { 10, 56, 0 },
		rShoulder = { -48, 0, 22 },
		rElbow = { 100 },
		lShoulder = { 62, 0, -14 },
		lElbow = { 42 },
	}),
	hit = P({
		root = { -10, 14, 0, 0, -0.12, -0.42 },
		waist = { -16, 26, 0 },
		neck = { 20, -34, 0 },
		rShoulder = { 88, 0, -6 },
		rElbow = { 8 },
		lShoulder = { -34, 0, -24 },
		lElbow = { 58 },
	}),
	follow = P({
		root = { -12, 20, 0, 0, -0.2, -0.46 },
		waist = { -24, 34, 0 },
		neck = { 28, -44, 0 },
		rShoulder = { 70, 0, -22 },
		rElbow = { 18 },
		lShoulder = { -42, 0, -30 },
		lElbow = { 48 },
	}),
}

-- raked across from high outside, one paw after the other
local CLAW: Blow = {
	swap = true,
	ready = P({
		root = { 4, -22, 0, 0, -0.14, 0.2 },
		waist = { 6, -40, 0 },
		neck = { -4, 50, 0 },
		rShoulder = { 128, 0, 46 },
		rElbow = { 58 },
		lShoulder = { 34, 0, -20 },
		lElbow = { 64 },
	}),
	hit = P({
		root = { -10, 14, 0, 0, -0.12, -0.3 },
		waist = { -20, 26, 0 },
		neck = { 22, -30, 0 },
		rShoulder = { 82, 0, -8 },
		rElbow = { 14 },
		lShoulder = { -18, 0, -30 },
		lElbow = { 40 },
	}),
	follow = P({
		root = { -14, 26, 0, 0, -0.18, -0.34 },
		waist = { -30, 46, 0 },
		neck = { 30, -56, 0 },
		rShoulder = { 46, 0, -48 },
		rElbow = { 26 },
		lShoulder = { -34, 0, -34 },
		lElbow = { 34 },
	}),
}

-- one arm from over the head to the floor
local SLAM: Blow = {
	swap = false,
	ready = P({
		root = { 8, -16, 0, 0, -0.06, 0.2 },
		waist = { 16, -26, 0 },
		neck = { -14, 34, 0 },
		rShoulder = { 168, 0, 14 },
		rElbow = { 28 },
		lShoulder = { 58, 0, -26 },
		lElbow = { 40 },
	}),
	hit = P({
		root = { -12, 10, 0, 0, -0.26, -0.28 },
		waist = { -34, 16, 0 },
		neck = { 26, -18, 0 },
		rShoulder = { 66, 0, -4 },
		rElbow = { 10 },
		lShoulder = { -16, 0, -34 },
		lElbow = { 34 },
	}),
	follow = P({
		root = { -14, 14, 0, 0, -0.34, -0.28 },
		waist = { -42, 22, 0 },
		neck = { 32, -24, 0 },
		rShoulder = { 48, 0, -10 },
		rElbow = { 6 },
		lShoulder = { -26, 0, -38 },
		lElbow = { 26 },
	}),
}

-- both fists, the whole weight behind them
local POUND: Blow = {
	swap = false,
	ready = P({
		root = { 10, 0, 0, 0, 0.02, 0.18 },
		waist = { 20, 0, 0 },
		neck = { -20, 0, 0 },
		rShoulder = { 162, 0, 6 },
		rElbow = { 30 },
		lShoulder = { 162, 0, -6 },
		lElbow = { 30 },
	}),
	hit = P({
		root = { -14, 0, 0, 0, -0.26, -0.26 },
		waist = { -34, 0, 0 },
		neck = { 30, 0, 0 },
		rShoulder = { 72, 0, 0 },
		rElbow = { 8 },
		lShoulder = { 72, 0, 0 },
		lElbow = { 8 },
	}),
	follow = P({
		root = { -16, 0, 0, 0, -0.36, -0.26 },
		waist = { -42, 0, 0 },
		neck = { 36, 0, 0 },
		rShoulder = { 52, 0, 4 },
		rElbow = { 4 },
		lShoulder = { 52, 0, -4 },
		lElbow = { 4 },
	}),
}

-- a wide round punch from the hip, left and right in turn
local HOOK: Blow = {
	swap = true,
	ready = P({
		root = { 0, -30, 0, 0, -0.14, 0.16 },
		waist = { -4, -46, 0 },
		neck = { 4, 62, 0 },
		rShoulder = { 30, 0, 66 },
		rElbow = { 56 },
		lShoulder = { 56, 0, -10 },
		lElbow = { 56 },
	}),
	hit = P({
		root = { -10, 20, 0, 0, -0.14, -0.32 },
		waist = { -16, 32, 0 },
		neck = { 18, -40, 0 },
		rShoulder = { 88, 0, 4 },
		rElbow = { 20 },
		lShoulder = { -20, 0, -40 },
		lElbow = { 50 },
	}),
	follow = P({
		root = { -12, 34, 0, 0, -0.2, -0.32 },
		waist = { -20, 50, 0 },
		neck = { 22, -64, 0 },
		rShoulder = { 78, 0, -44 },
		rElbow = { 34 },
		lShoulder = { -30, 0, -44 },
		lElbow = { 40 },
	}),
}

-- the dead fall into their blow: the arm is swung like something that isn't theirs
local FLAIL: Blow = {
	swap = true,
	ready = P({
		root = { 8, -20, 4, 0, -0.04, 0.16 },
		waist = { 14, -34, 6 },
		neck = { -6, 40, -16 },
		rShoulder = { 150, 0, 34 },
		rElbow = { 48 },
		lShoulder = { 12, 0, -14 },
		lElbow = { 22 },
	}),
	hit = P({
		root = { -12, 12, -3, 0, -0.14, -0.28 },
		waist = { -26, 22, -6 },
		neck = { 16, -20, 12 },
		rShoulder = { 80, 0, 0 },
		rElbow = { 6 },
		lShoulder = { -30, 0, -26 },
		lElbow = { 12 },
	}),
	follow = P({
		root = { -18, 22, -5, 0, -0.22, -0.32 },
		waist = { -42, 38, -8 },
		neck = { 26, -30, 16 },
		rShoulder = { 34, 0, -34 },
		rElbow = { 14 },
		lShoulder = { -46, 0, -30 },
		lElbow = { 8 },
	}),
}

-- drawn up tall, then a hand straight for the throat
local GRASP: Blow = {
	swap = true,
	ready = P({
		root = { 8, -16, 0, 0, 0.08, 0.12 },
		waist = { 10, -30, 0 },
		neck = { -14, 40, 0 },
		rShoulder = { 96, 0, 58 },
		rElbow = { 60 },
		lShoulder = { 20, 0, -40 },
		lElbow = { 46 },
	}),
	hit = P({
		root = { -14, 12, 0, 0, -0.06, -0.34 },
		waist = { -14, 24, 0 },
		neck = { 16, -30, 0 },
		rShoulder = { 94, 0, -6 },
		rElbow = { 6 },
		lShoulder = { -30, 0, -46 },
		lElbow = { 30 },
	}),
	follow = P({
		root = { -16, 20, 0, 0, -0.08, -0.36 },
		waist = { -18, 40, 0 },
		neck = { 20, -48, 0 },
		rShoulder = { 74, 0, -46 },
		rElbow = { 28 },
		lShoulder = { -40, 0, -50 },
		lElbow = { 24 },
	}),
}

-- thrown overarm
local THROW: Blow = {
	swap = false,
	ready = P({
		root = { 6, -30, 0, 0, -0.1, 0.18 },
		waist = { 14, -40, 0 },
		neck = { -10, 62, 0 },
		rShoulder = { 140, 0, 40 },
		rElbow = { 72 },
		lShoulder = { 78, 0, -10 },
		lElbow = { 16 },
	}),
	hit = P({
		root = { -8, 12, 0, 0, -0.04, -0.26 },
		waist = { -14, 24, 0 },
		neck = { 14, -30, 0 },
		rShoulder = { 104, 0, -4 },
		rElbow = { 8 },
		lShoulder = { -20, 0, -26 },
		lElbow = { 40 },
	}),
	follow = P({
		root = { -14, 24, 0, 0, -0.14, -0.28 },
		waist = { -30, 40, 0 },
		neck = { 28, -50, 0 },
		rShoulder = { 40, 0, -40 },
		rElbow = { 16 },
		lShoulder = { -32, 0, -30 },
		lElbow = { 30 },
	}),
}

-- side-on, the bow arm at the target and the string hand at the cheek; let go, the string hand flies back
local DRAW: Blow = {
	swap = false,
	aims = true,
	ready = P({
		root = { 0, -12, 0, 0, -0.05, 0.06 },
		waist = { 2, -44, 0 },
		neck = { 0, 52, 0 },
		lShoulder = { 90, 0, -45 },
		lElbow = { 5 },
		rShoulder = { 0, -26, 95 },
		rElbow = { 145 },
	}),
	hit = P({
		root = { 0, -14, 0, 0, -0.05, 0.1 },
		waist = { 6, -54, 0 },
		neck = { -2, 64, 0 },
		lShoulder = { 94, 0, -50 },
		lElbow = { 2 },
		rShoulder = { -14, -26, 98 },
		rElbow = { 84 },
	}),
	follow = P({
		root = { 0, -12, 0, 0, -0.04, 0.06 },
		waist = { 2, -46, 0 },
		neck = { 0, 54, 0 },
		lShoulder = { 78, 0, -44 },
		lElbow = { 10 },
		rShoulder = { -20, -10, 70 },
		rElbow = { 60 },
	}),
}

-- all mouth
local BITE: Blow = {
	swap = false,
	ready = P({
		root = { 12, 0, 0, 0, -0.18, 0.4 },
		waist = { 12, 0, 0 },
		neck = { 22, 0, 0 },
		rShoulder = { -20, 0, 40 },
		rElbow = { 40 },
		lShoulder = { -20, 0, -40 },
		lElbow = { 40 },
	}),
	hit = P({
		root = { -16, 0, 0, 0, 0.02, -0.7 },
		waist = { -10, 0, 0 },
		neck = { -16, 0, 0 },
		rShoulder = { -40, 0, 30 },
		rElbow = { 20 },
		lShoulder = { -40, 0, -30 },
		lElbow = { 20 },
	}),
	follow = P({
		root = { -20, 0, 6, 0, -0.14, -0.66 },
		waist = { -12, 8, 4 },
		neck = { -22, 10, 0 },
		rShoulder = { -30, 0, 34 },
		rElbow = { 26 },
		lShoulder = { -30, 0, -34 },
		lElbow = { 26 },
	}),
}

-- curls up tight, then throws everything open
local BURST: Blow = {
	swap = false,
	ready = P({
		root = { -14, 0, 0, 0, -0.42, 0 },
		waist = { -16, 0, 0 },
		neck = { -18, 0, 0 },
		rShoulder = { 70, 0, -20 },
		rElbow = { 60 },
		lShoulder = { 70, 0, 20 },
		lElbow = { 60 },
	}),
	hit = P({
		root = { 8, 0, 0, 0, 0, 0 },
		waist = { 12, 0, 0 },
		neck = { 26, 0, 0 },
		rShoulder = { 20, 0, 84 },
		rElbow = { 6 },
		lShoulder = { 20, 0, -84 },
		lElbow = { 6 },
	}),
	follow = P({
		root = { 4, 0, 0, 0, -0.1, 0 },
		waist = { 4, 0, 0 },
		neck = { 12, 0, 0 },
		rShoulder = { 10, 0, 58 },
		rElbow = { 14 },
		lShoulder = { 10, 0, -58 },
		lElbow = { 14 },
	}),
}

-- scrapes the floor, then runs with its head down (the legs run by themselves)
local RUSH = P({
	root = { -16, 0, 0, 0, -0.1, -0.1 },
	waist = { -30, 0, 0 },
	neck = { 14, 0, 0 },
	rShoulder = { -36, 0, 34 },
	rElbow = { 34 },
	lShoulder = { -36, 0, -34 },
	lElbow = { 34 },
})
local CHARGE: Blow = {
	swap = false,
	ready = P({
		root = { -8, -8, 0, 0, -0.26, 0.24 },
		waist = { -22, -16, 0 },
		neck = { 26, 22, 0 },
		rShoulder = { -30, 0, 36 },
		rElbow = { 50 },
		lShoulder = { 50, 0, -18 },
		lElbow = { 44 },
	}),
	hit = RUSH,
	follow = RUSH,
}

-- a heavy thing without arms throws itself forward
local HEAVE: Blow = {
	swap = false,
	ready = P({
		root = { 16, 0, 0, 0, -0.18, 0.34 },
		waist = { 2, 0, 0, 0, -0.01, 0.03 },
		neck = { 1, 0, 0, 0, 0.01, 0.01 },
	}),
	hit = P({
		root = { -18, 0, 0, 0, 0.18, -0.62 },
		waist = { -2, 0, 0, 0, 0.01, -0.03 },
		neck = { -1, 0, 0, 0, -0.01, -0.02 },
	}),
	follow = P({
		root = { -8, 0, 0, 0, -0.26, -0.56 },
		waist = { -3, 0, 0, 0, -0.02, -0.03 },
		neck = { -1, 0, 0, 0, -0.02, 0 },
	}),
}

-- the club, right round with both feet planted
local CLUB: Blow = with(SLAM, {
	ready = P({
		root = { 12, -22, 0, 0, -0.04, 0.26 },
		waist = { 18, -34, 0 },
		neck = { -16, 46, 0 },
		rShoulder = { 160, 0, 20 },
		rElbow = { 26 },
		lShoulder = { 70, 0, -20 },
		lElbow = { 36 },
	}),
})

-- both sets of claws drawn wide, and across
local SWEEP: Blow = {
	swap = true,
	ready = P({
		root = { 8, -26, 0, 0, 0.06, 0.14 },
		waist = { 8, -46, 0 },
		neck = { -10, 60, 0 },
		rShoulder = { 104, 0, 70 },
		rElbow = { 40 },
		lShoulder = { 40, 0, -52 },
		lElbow = { 40 },
	}),
	hit = P({
		root = { -12, 14, 0, 0, -0.06, -0.3 },
		waist = { -14, 26, 0 },
		neck = { 16, -32, 0 },
		rShoulder = { 88, 0, -4 },
		rElbow = { 6 },
		lShoulder = { -10, 0, -56 },
		lElbow = { 20 },
	}),
	follow = P({
		root = { -14, 32, 0, 0, -0.1, -0.32 },
		waist = { -18, 54, 0 },
		neck = { 18, -66, 0 },
		rShoulder = { 72, 0, -60 },
		rElbow = { 20 },
		lShoulder = { -30, 0, -60 },
		lElbow = { 14 },
	}),
}

-- Gaits -----------------------------------------------------------------------------------------------

local GOBLIN: Style = {
	-- small, quick and nervous: short steps, a bouncing run, a head that never keeps still
	kind = "legs",
	attack = "goblin_stab",
	walk = {
		stride = 0.85,
		beat = 2.6,
		lift = 0.3,
		crouch = 0.08,
		bob = 0.06,
		sway = 0.06,
		roll = 4,
		twist = 9,
		lean = 10,
		swing = 26,
		arms = { 12, 8, 42 },
		apart = 0.5,
		limp = 0,
	},
	run = {
		stride = 1.15,
		beat = 2.9,
		lift = 0.55,
		crouch = 0.14,
		bob = 0.16,
		sway = 0.05,
		roll = 6,
		twist = 15,
		lean = 26,
		swing = 48,
		arms = { 18, 16, 70 },
		apart = 0.5,
		limp = 0,
	},
	paces = { 6.8, 11.5 },
	turn = 13,
	breath = { 0.75, 3 },
	look = { 1.1, 38 },
	hunch = 8,
	cock = 0,
	hover = 0,
	blow = STAB,
	others = {},
}

local WEREWOLF: Style = {
	-- low and long: a stalking walk, then a lope with the chest down and the arms reaching almost together
	kind = "legs",
	attack = "werewolf_claws",
	walk = {
		stride = 1.0,
		beat = 1.25,
		lift = 0.2,
		crouch = 0.12,
		bob = 0.03,
		sway = 0.05,
		roll = 3,
		twist = 9,
		lean = 14,
		swing = 22,
		arms = { 14, 6, 26 },
		apart = 0.5,
		limp = 0,
	},
	run = {
		stride = 1.3,
		beat = 1.75,
		lift = 0.36,
		crouch = 0.2,
		bob = 0.13,
		sway = 0.03,
		roll = 3,
		twist = 12,
		lean = 40,
		swing = 50,
		arms = { 46, 8, 34 },
		apart = 0.22,
		limp = 0,
	},
	paces = { 7.2, 12 },
	turn = 10,
	breath = { 0.55, 5 },
	look = { 2.6, 26 },
	hunch = 12,
	cock = 0,
	hover = 0,
	blow = CLAW,
	others = {},
}

local TROLL: Style = {
	-- tons of it: wide slow steps, the whole body rolls from foot to foot, arms swing late and heavy
	kind = "legs",
	attack = "troll_club",
	walk = {
		stride = 0.75,
		beat = 0.85,
		lift = 0.17,
		crouch = 0.08,
		bob = 0.05,
		sway = 0.14,
		roll = 6,
		twist = 9,
		lean = 6,
		swing = 18,
		arms = { 6, 8, 18 },
		apart = 0.5,
		limp = 0,
	},
	run = {
		stride = 1.05,
		beat = 1.35,
		lift = 0.27,
		crouch = 0.12,
		bob = 0.09,
		sway = 0.12,
		roll = 8,
		twist = 14,
		lean = 17,
		swing = 34,
		arms = { 10, 12, 30 },
		apart = 0.5,
		limp = 0,
	},
	paces = { 4.8, 8.4 },
	turn = 5.5,
	breath = { 0.3, 4 },
	look = { 4, 20 },
	hunch = 6,
	cock = 0,
	hover = 0,
	blow = SLAM,
	others = {},
}

local SKELETON: Style = {
	-- loose bones: it totters, drops onto one foot, its head hangs and its arms dangle behind the rest
	kind = "legs",
	attack = "hollowed_swipe",
	walk = {
		stride = 0.72,
		beat = 1.1,
		lift = 0.16,
		crouch = 0.05,
		bob = 0.03,
		sway = 0.07,
		roll = 5,
		twist = 12,
		lean = 8,
		swing = 16,
		arms = { 10, 6, 14 },
		apart = 0.42,
		limp = 0.06,
	},
	run = {
		stride = 1.0,
		beat = 1.7,
		lift = 0.3,
		crouch = 0.08,
		bob = 0.07,
		sway = 0.08,
		roll = 7,
		twist = 18,
		lean = 24,
		swing = 26,
		arms = { 52, 10, 26 }, -- reaching for whoever it is after
		apart = 0.4,
		limp = 0.05,
	},
	paces = { 5.2, 9 },
	turn = 7.5,
	breath = { 0.22, 3 },
	look = { 3.2, 34 },
	hunch = 10,
	cock = 9,
	hover = 0,
	blow = FLAIL,
	others = {},
}

local VAMPIRE: Style = {
	-- glides: the gown hangs back, the head stays perfectly level, hands held low and open
	kind = "glide",
	attack = "vampire_claws",
	walk = {
		stride = 0.9,
		beat = 0.8,
		lift = 0,
		crouch = 0,
		bob = 0.006,
		sway = 0.015,
		roll = 1.5,
		twist = 4,
		lean = 6,
		swing = 5,
		arms = { 6, 14, 22 },
		apart = 0.5,
		limp = 0,
	},
	run = {
		stride = 1.6,
		beat = 1,
		lift = 0,
		crouch = 0,
		bob = 0.01,
		sway = 0.02,
		roll = 2,
		twist = 5,
		lean = 22,
		swing = 7,
		arms = { -26, 24, 24 }, -- trailing behind
		apart = 0.5,
		limp = 0,
	},
	paces = { 6, 10.4 },
	turn = 9,
	breath = { 0.24, 3 },
	look = { 3.4, 24 },
	hunch = 0,
	cock = 0,
	hover = 0,
	blow = GRASP,
	others = {},
}

local OOZE: Style = {
	-- one lump: gathers itself, heaves forward, lands and wobbles. What floats inside comes after, but only just:
	-- the eyes have to stay in their holes
	kind = "hop",
	attack = "ooze_bump",
	walk = {
		stride = 0.9,
		beat = 1.1,
		lift = 0.1,
		crouch = 0.1,
		bob = 0.1,
		sway = 0,
		roll = 3,
		twist = 3,
		lean = 8,
		swing = 0,
		arms = { 0, 0, 0 },
		apart = 0.5,
		limp = 0,
	},
	run = {
		stride = 1.5,
		beat = 1.5,
		lift = 0.24,
		crouch = 0.14,
		bob = 0.14,
		sway = 0,
		roll = 4,
		twist = 4,
		lean = 13,
		swing = 0,
		arms = { 0, 0, 0 },
		apart = 0.5,
		limp = 0,
	},
	paces = { 3.6, 6 },
	turn = 6,
	breath = { 0.45, 3 },
	look = { 3, 14 },
	hunch = 0,
	cock = 0,
	hover = 0,
	blow = HEAVE,
	others = {},
}

local THRALL: Style = with(SKELETON, {
	-- half asleep: drags one leg, hands held out in front
	attack = "hollowed_swipe",
	walk = with(SKELETON.walk, { stride = 0.66, lift = 0.1, limp = 0.11, roll = 6, arms = { 16, 4, 20 } }),
	run = with(SKELETON.run, { stride = 0.92, lift = 0.22, limp = 0.09, arms = { 66, 4, 22 }, swing = 16 }),
	paces = { 4.5, 7.8 },
	turn = 6,
	breath = { 0.3, 4 },
	hunch = 14,
	cock = -14,
})

local COUNTESS: Style = with(VAMPIRE, {
	attack = "countess_claws",
	paces = { 4.2, 7.4 },
	hover = 0.035,
	breath = { 0.2, 3 },
	run = with(VAMPIRE.run, { lean = 18 }),
	blow = SWEEP,
})

local DEMON: Style = with(TROLL, {
	-- all shoulders: stamps, and runs like a bull
	attack = "demon_fists",
	walk = with(
		TROLL.walk,
		{ stride = 0.85, beat = 1, lean = 12, sway = 0.09, twist = 12, arms = { 10, 18, 34 } }
	),
	run = with(
		TROLL.run,
		{ stride = 1.2, beat = 1.6, lean = 28, sway = 0.07, swing = 42, arms = { 16, 20, 48 } }
	),
	paces = { 5.3, 9.3 },
	turn = 7,
	breath = { 0.5, 6 },
	look = { 2.8, 24 },
	hunch = 12,
	blow = HOOK,
	others = { demon_charge = CHARGE },
})

local STYLES: { [string]: Style } = {
	en_goblin = GOBLIN,
	en_werewolf = WEREWOLF,
	en_troll = TROLL,
	en_hollowed = SKELETON,
	-- quicker than the Hollowed: somebody wants something of it
	en_servant = with(SKELETON, {
		attack = "servant_claw",
		run = with(SKELETON.run, { stride = 1.1, beat = 2, limp = 0.02 }),
		paces = { 6, 11 },
		turn = 11,
		look = { 1.8, 30 },
		blow = CLAW,
	}),
	en_colossus = with(TROLL, { attack = "colossus_fists", paces = { 5, 9 }, turn = 7, blow = POUND }),
	en_thrall = THRALL,
	en_bonewright = with(SKELETON, {
		attack = "bonewright_shot",
		walk = with(SKELETON.walk, { limp = 0.02, roll = 4 }),
		run = with(SKELETON.run, { limp = 0.01, lean = 14, arms = { 14, 12, 36 }, swing = 24 }),
		paces = { 5.6, 9.6 },
		turn = 9,
		cock = 4,
		blow = DRAW,
	}),
	en_goblin_archer = with(GOBLIN, { attack = "goblin_shot", paces = { 6.4, 10.8 }, blow = DRAW }),
	en_vampire = VAMPIRE,
	-- floats, drifts and leans into it; its arms hang in the air behind
	en_lampwraith = with(VAMPIRE, {
		attack = "lampwraith_touch",
		walk = with(VAMPIRE.walk, { lean = 12, sway = 0.05, roll = 5, arms = { 26, 18, 24 }, swing = 8 }),
		run = with(VAMPIRE.run, { lean = 34, sway = 0.06, roll = 6, arms = { 40, 20, 20 }, swing = 10 }),
		paces = { 7.6, 13 },
		turn = 6.5,
		breath = { 0.32, 6 },
		look = { 2.2, 30 },
		hover = 0.09,
	}),
	-- a hyena on its hind legs: bouncy, shoulders up, head low, looks about
	en_gnoll = with(WEREWOLF, {
		attack = "gnoll_slash",
		walk = with(WEREWOLF.walk, { bob = 0.06, beat = 1.5, roll = 5, lift = 0.24 }),
		run = with(WEREWOLF.run, {
			stride = 1.2,
			beat = 2.1,
			bob = 0.17,
			lean = 30,
			apart = 0.5,
			arms = { 24, 14, 46 },
		}),
		paces = { 6.3, 10.8 },
		turn = 11,
		look = { 1.6, 36 },
		hunch = 16,
		cock = -6,
	}),
	-- skips more than it walks, always half in the air
	en_imp = with(GOBLIN, {
		attack = "imp_throw",
		walk = with(GOBLIN.walk, { bob = 0.08, lift = 0.4, arms = { 6, 34, 50 } }),
		run = with(GOBLIN.run, {
			stride = 0.98,
			beat = 3,
			bob = 0.14,
			crouch = 0.07,
			lift = 0.55,
			arms = { -20, 48, 40 },
			swing = 24,
		}),
		paces = { 6.6, 11.3 },
		look = { 0.9, 34 },
		breath = { 1.1, 4 },
		blow = THROW,
	}),
	-- a shell on short legs: waddles
	en_geode = with(TROLL, {
		attack = "geode_bite",
		walk = with(
			TROLL.walk,
			{ stride = 0.8, beat = 1.3, roll = 9, sway = 0.12, lean = 2, twist = 12, lift = 0.26 }
		),
		run = with(TROLL.run, { stride = 1.05, beat = 2.1, roll = 10, lean = 8, twist = 16, lift = 0.36 }),
		paces = { 4.2, 7.3 },
		turn = 8,
		look = { 2.6, 16 },
		hunch = 0,
		blow = BITE,
		others = { geode_burst = BURST },
	}),
	-- stone: every step is set down, nothing sways that doesn't have to
	en_stone_golem = with(TROLL, {
		attack = "golem_pound",
		walk = with(
			TROLL.walk,
			{ beat = 0.75, sway = 0.08, roll = 4, twist = 13, swing = 14, arms = { 4, 10, 12 } }
		),
		run = with(
			TROLL.run,
			{ beat = 1.15, sway = 0.08, roll = 5, twist = 18, swing = 26, arms = { 6, 12, 18 }, lean = 12 }
		),
		paces = { 4, 7 },
		turn = 4.5,
		breath = { 0.16, 2 },
		look = { 5, 16 },
		blow = POUND,
	}),
	en_demon_brute = DEMON,
	en_ooze_cube = OOZE,
	en_ooze_small = with(OOZE, {
		walk = with(OOZE.walk, { beat = 1.8, lift = 0.2 }),
		run = with(OOZE.run, { beat = 2.2, lift = 0.4 }),
		paces = { 4.8, 8.2 },
		turn = 9,
	}),
	-- gallops on its little feet
	en_mimic = with(OOZE, {
		attack = "mimic_bite",
		walk = with(OOZE.walk, { stride = 0.8, beat = 1.8, lift = 0.16, crouch = 0.02, roll = 7, lean = 5 }),
		run = with(OOZE.run, { stride = 1.5, beat = 2, lift = 0.5, crouch = 0.03, roll = 5, lean = 14 }),
		paces = { 5.5, 9.4 },
		turn = 10,
		breath = { 0.3, 1.5 },
	}),
	en_countess = COUNTESS,
	en_mirror = COUNTESS, -- nothing may give her away
	-- the hill on his back sways after him; he carries the club low
	en_troll_king = with(TROLL, {
		attack = "troll_king_club",
		paces = { 3.4, 6 },
		turn = 5,
		breath = { 0.24, 4 },
		walk = with(TROLL.walk, { swing = 13, roll = 5 }),
		run = with(TROLL.run, { swing = 22, roll = 6 }),
		blow = CLUB,
		neck = 0.3, -- his chin is on his chest already
	}),
	en_archfiend = with(DEMON, {
		attack = "archfiend_fists",
		walk = with(DEMON.walk, { beat = 0.85, lean = 8 }),
		run = with(DEMON.run, { beat = 1.3, lean = 20 }),
		paces = { 4.2, 7.6 },
		turn = 6,
		breath = { 0.35, 5 },
		blow = POUND,
		others = {},
	}),
}
Styles.STYLES = STYLES
Styles.PLAIN = SKELETON -- whoever has no style of its own

return Styles
