--!strict
-- How a monster's body moves (D-110): steps that match the ground it covers, a run, a body that leans, sways and
-- breathes, turns led by the head, and blows with a wind-up, a strike and a settle. The poses are worked out from the
-- monster's own joints, so they fit any size. MonsterMotion feeds it and writes the result to the joints. Cosmetic:
-- where a monster is, which way it really faces and when a blow lands are the server's.
--
-- Angles as in Poses: X raises a limb forward or tips the torso back (+), Y turns to the monster's left (+), Z rolls.
-- Front is -Z. Lengths in a style are shares of the leg's length, so they grow with the monster.
local Gait = {}

local A = CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local clamp, max, min = math.clamp, math.max, math.min

export type Pose = { [string]: CFrame }

type Leg = {
	hip: Vector3, -- from the middle of the hips
	rest: Vector3, -- the ankle at rest, from the root
	thigh: number, -- lengths, and the angles they have at rest
	shin: number,
	thighAt: number,
	shinAt: number,
	side: number, -- the angle the whole leg stands outwards at rest
	toe: number, -- from the ankle to the tip of the foot
}
export type Body = { left: Leg, right: Leg, pivot: Vector3, length: number, scale: number }

-- What the walk and the run look like.
type Manner = {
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
}
-- Poses of a blow by the right hand. `root` may also move the hips: { x, y, z angles, then right, up, back }.
type Blow = { ready: Pose, hit: Pose, follow: Pose, swap: boolean }
export type Style = {
	attack: string, -- its row in attacks.csv, for how long the blow and the recovery last
	walk: Manner,
	run: Manner,
	paces: { number }, -- studs a second: still walking, fully running
	turn: number, -- how quickly it turns (higher = quicker)
	breath: { number }, -- breaths a second, degrees
	look: { number }, -- seconds between glances, degrees
	hunch: number, -- degrees its chest hangs forward when it stands
	blow: Blow,
}

local function P(t: { [string]: { number } }): Pose
	local out: Pose = {}
	for k, v in t do
		out[k] = CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0)
			* A(rad(v[1] or 0), rad(v[2] or 0), rad(v[3] or 0))
	end
	return out
end

local STYLES: { [string]: Style } = {
	-- small, quick and nervous: short steps, a bouncing run, a head that never keeps still
	en_goblin = {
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
		},
		paces = { 6.8, 11.5 },
		turn = 13,
		breath = { 0.75, 3 },
		look = { 1.1, 38 },
		hunch = 8,
		blow = {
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
		},
	},
	-- low and long: a stalking walk, then a lope with the chest down and the arms reaching almost together
	en_werewolf = {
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
		},
		paces = { 7.2, 12 },
		turn = 10,
		breath = { 0.55, 5 },
		look = { 2.6, 26 },
		hunch = 12,
		blow = {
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
		},
	},
	-- tons of it: wide slow steps, the whole body rolls from foot to foot, arms swing late and heavy
	en_troll = {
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
		},
		paces = { 4.8, 8.4 },
		turn = 5.5,
		breath = { 0.3, 4 },
		look = { 4, 20 },
		hunch = 6,
		blow = {
			swap = false,
			ready = P({
				root = { 8, -16, 0, 0, -0.06, 0.2 },
				waist = { 16, -26, 0 },
				neck = { -14, 34, 0 },
				rShoulder = { 168, 0, 14 },
				rElbow = { 28 }, -- more would open a gap in its elbow: the body is made of stiff pieces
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
		},
	},
}
Gait.STYLES = STYLES

-- Reeling from a hard hit, and flat on the back.
local FALLS: { [string]: Pose } = {
	stagger = P({
		root = { 10, 0, 0, 0, 0, 0.12 },
		waist = { 20, 14, 0 },
		neck = { -24, 10, 0 },
		rShoulder = { -22, 0, 24 },
		rElbow = { 34 },
		lShoulder = { 26, 0, -44 },
		lElbow = { 52 },
	}),
	downed = P({
		root = { 88 },
		neck = { 12 },
		rShoulder = { 25, 0, 62 },
		rElbow = { 25 },
		lShoulder = { 35, 0, -58 },
		lElbow = { 35 },
	}),
}

Gait.KEYS = table.freeze({
	root = "LowerTorso",
	waist = "UpperTorso",
	neck = "Head",
	rShoulder = "RightUpperArm",
	rElbow = "RightLowerArm",
	lShoulder = "LeftUpperArm",
	lElbow = "LeftLowerArm",
	rHip = "RightUpperLeg",
	rKnee = "RightLowerLeg",
	rAnkle = "RightFoot",
	lHip = "LeftUpperLeg",
	lKnee = "LeftLowerLeg",
	lAnkle = "LeftFoot",
}) :: { [string]: string }
local ARMS_AND_CHEST = { "waist", "neck", "rShoulder", "rElbow", "lShoulder", "lElbow" }
local OTHER = {
	rShoulder = "lShoulder",
	rElbow = "lElbow",
	lShoulder = "rShoulder",
	lElbow = "rElbow",
} :: { [string]: string }

-- The other hand's version of a pose.
local function mirrored(p: Pose): Pose
	local out: Pose = {}
	for k, cf in p do
		local x, y, z = cf:ToEulerAnglesXYZ()
		out[OTHER[k] or k] = CFrame.new(-cf.X, cf.Y, cf.Z) * A(x, -y, -z)
	end
	return out
end

type Ends = { C0: CFrame, C1: CFrame }

-- Reads the lengths of a body from its joints (by Gait.KEYS key). `toe`: from a foot's middle to its tip.
function Gait.body(j: { [string]: Ends }, toe: number, scale: number): Body
	local pivot = j.root.C1.Position
	local function leg(side: string): Leg
		local hip, knee, ankle = j[side .. "Hip"], j[side .. "Knee"], j[side .. "Ankle"]
		local thigh = knee.C0.Position - hip.C1.Position
		local shin = ankle.C0.Position - knee.C1.Position
		local whole = thigh + shin
		return {
			hip = hip.C0.Position,
			rest = j.root.C0.Position - pivot + hip.C0.Position + whole,
			thigh = Vector2.new(thigh.Y, thigh.Z).Magnitude,
			shin = Vector2.new(shin.Y, shin.Z).Magnitude,
			thighAt = math.atan2(-thigh.Z, -thigh.Y),
			shinAt = math.atan2(-shin.Z, -shin.Y),
			side = math.atan2(whole.X, -whole.Y),
			toe = toe + ankle.C1.Position.Z,
		}
	end
	local left, right = leg("l"), leg("r")
	return { left = left, right = right, pivot = pivot, length = left.thigh + left.shin, scale = scale }
end

export type State = {
	at: Vector3?,
	yaw: number, -- the way it seems to face
	spin: number, -- how fast that turns
	way: Vector3, -- its smoothed speed, in studs a second
	phase: number, -- how far through a stride: the left foot lands at 0, the right one at 0.5
	clock: number,
	lean: number, -- degrees, and how fast it changes: overshoots a little
	leanSpeed: number,
	glance: number,
	glanceTo: number,
	nextGlance: number,
	blow: Pose?, -- the last pose of a blow or a fall, and how much of it is left
	blowWeight: number,
	loose: number, -- how far its legs have given up standing
	lastPhase: string,
	left: boolean, -- this blow is the left hand's
	landed: boolean, -- a foot came down
}

function Gait.new(yaw: number, seed: number): State
	return {
		at = nil,
		yaw = yaw,
		spin = 0,
		way = Vector3.zero,
		phase = seed % 1,
		clock = (seed * 7.3) % 60,
		lean = 0,
		leanSpeed = 0,
		glance = 0,
		glanceTo = 0,
		nextGlance = 0,
		blow = nil,
		blowWeight = 0,
		loose = 0,
		lastPhase = "idle",
		left = false,
		landed = false,
	}
end

export type Input = {
	dt: number,
	at: Vector3,
	yaw: number, -- the way the server has it facing
	phase: string, -- CombatPhase, or "downed"
	through: number, -- 0 to 1 through that phase
	seconds: number, -- how long that phase lasts
	hurt: number, -- 1 just after a hit, fading to 0
	fall: number, -- studs the hips drop when it lies down
}

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function turnOf(from: number, to: number): number
	return (to - from + pi) % (2 * pi) - pi
end
Gait.turnOf = turnOf

-- Moves time on: where it goes, which way it seems to face. Cheap, so it runs for monsters nobody looks at too.
function Gait.advance(s: State, body: Body, style: Style, i: Input)
	local dt = max(i.dt, 1e-4)
	s.clock += dt
	local moved = if s.at then (i.at - s.at) * Vector3.new(1, 0, 1) else Vector3.zero
	s.at = i.at
	if moved.Magnitude > 60 * dt + 2 then -- put somewhere else: no steps for that
		moved = Vector3.zero
	end
	local before = s.way
	s.way = before:Lerp(moved / dt, 1 - math.exp(-dt * 12))

	-- it faces a new way as a spring does: never at once, and quicker when it is about to strike
	local striking = i.phase == "windup" or i.phase == "active"
	local quick = style.turn * (if striking then 1.8 else 1)
	local left = dt
	while left > 0 do -- small steps: a spring blows up over a long frame
		local h = min(left, 1 / 90)
		left -= h
		s.spin += (turnOf(s.yaw, i.yaw) * quick * quick - 2 * quick * s.spin) * h
		s.yaw += s.spin * h
	end

	-- speeding up tips it forward, stopping tips it back
	local ahead = Vector3.new(-sin(s.yaw), 0, -cos(s.yaw))
	local push = clamp((s.way - before):Dot(ahead) / dt / body.scale * 0.35, -16, 16)
	left = dt
	while left > 0 do
		local h = min(left, 1 / 90)
		left -= h
		s.leanSpeed += ((push - s.lean) * 70 - 9 * s.leanSpeed) * h
		s.lean += s.leanSpeed * h
	end

	-- steps: as many as the ground it covered asks for
	local speed = s.way.Magnitude
	local run = Gait.running(style, body, speed)
	local stride, duty = Gait.stride(style, body, speed, run)
	local ground = moved.Magnitude
	-- turning on the spot shuffles the feet
	local shuffle = if speed < 1 then math.abs(s.spin) * dt * body.length * 0.35 else 0
	local old = s.phase
	s.phase = (old + (ground + shuffle) / (stride / duty)) % 1
	s.landed = ground + shuffle > 0 and (s.phase < old or (old < 0.5 and s.phase >= 0.5))

	if s.clock >= s.nextGlance then
		local r = sin(s.clock * 91.7) * 43758.5
		r -= math.floor(r)
		s.glanceTo = (r * 2 - 1) * style.look[2]
		s.nextGlance = s.clock + style.look[1] * (0.6 + r)
	end
	s.glance += (s.glanceTo - s.glance) * (1 - math.exp(-dt * 9))
end

-- 0: walks, 1: runs.
function Gait.running(style: Style, body: Body, speed: number): number
	local k = body.scale
	return smooth((speed / k - style.paces[1]) / (style.paces[2] - style.paces[1]))
end

-- How far a foot travels on the ground (studs), and the share of a stride it stands there.
function Gait.stride(style: Style, body: Body, speed: number, run: number): (number, number)
	local w, r = style.walk, style.run
	local pace = clamp(speed / body.scale / style.paces[1], 0.45, 1) -- shorter steps when it creeps
	local stride = mix(w.stride * pace, r.stride, run) * body.length
	local duty = clamp(stride * mix(w.beat, r.beat, run) / max(speed, 0.1), 0.24, 0.66)
	return stride, duty
end

-- Where a foot is at `p` of its stride: along the way it goes (-0.5 to 0.5 of the stride), its height (0 to 1) and
-- how far the toes point down (degrees).
function Gait.foot(p: number, duty: number): (number, number, number)
	if p < duty then
		local t = p / duty
		-- lands on the heel, stands flat, leaves from the toes
		return 0.5 - t, 0, if t < 0.2 then -14 * (1 - t / 0.2) else 34 * smooth((t - 0.62) / 0.38)
	end
	local q = (p - duty) / (1 - duty)
	return -0.5 + (1 - cos(pi * q)) / 2, sin(pi * q ^ 0.85), mix(34, -14, smooth(q))
end

-- Bends a leg so that its ankle is at `to` (from the root). `hips` is where the hips are.
local function reach(leg: Leg, pivot: Vector3, hips: CFrame, to: Vector3): (number, number, number)
	local v = hips:PointToObjectSpace(to) - (leg.hip - pivot)
	local down = -math.sqrt(v.X * v.X + v.Y * v.Y)
	local side = math.atan2(v.X, -v.Y) - leg.side
	local far = math.sqrt(down * down + v.Z * v.Z)
	local a, b = leg.thigh, leg.shin
	far = clamp(far, math.abs(a - b) + 0.02 * a, (a + b) * 0.995)
	local at = math.atan2(-v.Z, -down)
	local up = math.acos(clamp((a * a + far * far - b * b) / (2 * a * far), -1, 1))
	local back = math.acos(clamp((b * b + far * far - a * a) / (2 * b * far), -1, 1))
	local hip = at + up - leg.thighAt -- the knee points forward
	local knee = at - back - leg.shinAt - hip
	return hip, knee, side
end

-- The blow at this moment: a pose and how much of it shows.
local function strike(b: Blow, i: Input): (Pose, Pose, number, number)
	local t = i.through
	if i.phase == "windup" then
		-- drawn back early and held, then let go just before the end, so that it lands when the hit does
		local go = 1 - min(0.32, 0.13 / max(i.seconds, 0.1))
		if t < go then
			return b.ready, b.ready, 0, smooth(t / (go * 0.62))
		end
		local q = (t - go) / (1 - go)
		return b.ready, b.hit, q * q, 1
	elseif i.phase == "active" then
		return b.hit, b.follow, 1 - (1 - t) ^ 2, 1
	end
	-- stays down a moment, then straightens up
	return b.follow, b.follow, 0, 1 - smooth((t - 0.12) / 0.8)
end

-- The whole body now: a Transform for each of Gait.KEYS.
function Gait.pose(s: State, body: Body, style: Style, i: Input): Pose
	local L = body.length
	local speed = s.way.Magnitude
	local run = Gait.running(style, body, speed)
	local w, r = style.walk, style.run
	local function m(k: string): number
		return mix((w :: any)[k], (r :: any)[k], run)
	end
	local go = smooth(speed / body.scale / 2.2)
	local stride, duty = Gait.stride(style, body, speed, run)
	local facing = A(0, s.yaw, 0)
	local way = if speed > 0.05 then facing:VectorToObjectSpace(s.way / speed) else Vector3.new(0, 0, -1)
	local turning = clamp(math.abs(s.spin) / 5, 0, 1) * (1 - go)

	-- blows and falls: eased in and out over the walk
	local fall = FALLS[i.phase]
	local striking = i.phase == "windup" or i.phase == "active" or i.phase == "recovery"
	if i.phase == "windup" and s.lastPhase ~= "windup" then
		s.left = style.blow.swap and not s.left
	end
	s.lastPhase = i.phase
	if striking then
		local from, to, t, weight = strike(style.blow, i)
		local now: Pose = {}
		for k, cf in from do
			now[k] = if t > 0 then cf:Lerp(to[k], t) else cf
		end
		s.blow, s.blowWeight = if s.left then mirrored(now) else now, weight
	elseif fall then
		local k = 1 - math.exp(-i.dt * 16)
		s.blow = fall
		s.blowWeight += (1 - s.blowWeight) * k
	else
		s.blowWeight *= math.exp(-i.dt * 9)
		if s.blowWeight < 0.01 then
			s.blow, s.blowWeight = nil, 0
		end
	end
	local downed = i.phase == "downed"
	s.loose += ((if downed then 1 else 0) - s.loose) * (1 - math.exp(-i.dt * (if downed then 16 else 7)))

	-- the hips
	local a = s.phase * 2 * pi
	local mid = duty * pi -- the left foot carries it here
	local breath = sin(s.clock * style.breath[1] * 2 * pi)
	-- highest over the standing foot when it walks, in the air when it runs
	local bob = cos(2 * (a - mid)) * mix(1, -1, run) * m("bob") * go
	local half = stride / 2 * go
	local stands = -(body.left.rest.Y + body.right.rest.Y) / 2 + (body.left.hip.Y - body.pivot.Y)
	local low = stands - math.sqrt(max(0.01, (L * 0.985) ^ 2 - half * half)) -- so far down that the feet still reach
	local crouch = max(mix(0.03, m("crouch"), go) * L + (0.012 * breath) * L, low + m("bob") * go * L)
	local shift = sin(s.clock * style.breath[1] * 1.7) * 0.05 * (1 - go) -- its weight, from foot to foot
	local x = (cos(a - mid) * -m("sway") * go + shift) * L
	local bank = clamp(s.spin * speed / body.scale * 0.35, -12, 12)
	local lean = m("lean") * go + s.lean
	local roll = cos(a - mid) * m("roll") * go
	local twist = cos(a) * -m("twist") * go
	local hips = CFrame.new(x, bob * L - crouch, 0)
		* A(0, rad(twist), 0)
		* A(rad(-lean / 3), 0, rad(roll + bank))
	local over, weight = s.blow, s.blowWeight
	local cf: CFrame? = if over then over.root else nil
	if cf then
		local lying = downed or s.loose > 0.5
		local drop = Vector3.new(cf.X, cf.Y, cf.Z) * L - Vector3.new(0, if lying then i.fall else 0, 0)
		-- a blow adds to the way it stands; a fall replaces it
		hips = hips:Lerp(
			if lying then cf.Rotation + drop else (hips.Rotation * cf.Rotation) + hips.Position + drop,
			weight
		)
	end

	-- the feet
	local out: Pose = {}
	local tip, _, _ = hips:ToEulerAnglesXYZ()
	for n, leg in { body.left, body.right } do
		local along, up, toes = Gait.foot((s.phase + (n - 1) * 0.5) % 1, duty)
		toes *= go
		local lift = up * m("lift") * L * max(go, turning * 0.5) + max(0, sin(rad(toes))) * leg.toe
		local to = leg.rest + way * (along * stride * go) + Vector3.new(0, lift, 0)
		local hip, knee, side = reach(leg, body.pivot, hips, to)
		local k = if n == 1 then "l" else "r"
		local keep = 1 - s.loose
		out[k .. "Hip"] = A(0, 0, side * keep) * A(hip * keep, 0, 0)
		out[k .. "Knee"] = A(knee * keep, 0, 0)
		out[k .. "Ankle"] = A((-rad(toes) - tip - hip - knee) * keep, 0, 0)
	end

	-- the chest, the head and the arms follow a little late
	local late = a - 0.5
	local behind = clamp(math.deg(turnOf(s.yaw, i.yaw)), -70, 70) -- the head is there first, then the chest
	local glance = s.glance * (1 - go * 0.75)
	local hunch = style.hunch * (1 - go * 0.5)
	out.waist = A(rad(-lean * 2 / 3 - hunch + breath * style.breath[2] * (1 - go * 0.6)), 0, 0)
		* A(0, rad(-1.7 * cos(late) * -m("twist") * go + behind * 0.4), rad(-roll * 0.4))
	out.neck = A(rad(lean * 0.85 + hunch * 0.8 + sin(2 * late) * 3 * go), 0, 0)
		* A(0, rad(0.7 * cos(late) * -m("twist") * go + behind * 0.5 + glance), rad(-roll * 0.3 - bank * 0.6))
	local arms, runs = w.arms, r.arms
	local up = mix(arms[1] * go, runs[1], run)
	local wide = mix(arms[2], runs[2], run) + breath * style.breath[2] * 0.4
	local bend = mix(mix(arms[3] * 0.7, arms[3], go), runs[3], run)
	local swing = m("swing") * go
	for n, k in { "r", "l" } do
		local at = late + (if n == 1 then 0 else -m("apart") * 2 * pi)
		local sign = if n == 1 then 1 else -1
		out[k .. "Shoulder"] = A(rad(up + cos(at) * swing + hunch * 0.8), 0, rad(sign * wide))
		out[k .. "Elbow"] = A(rad(max(4, bend + cos(at - 0.7) * swing * 0.45)), 0, 0)
	end

	if over and weight > 0 then
		for _, k in ARMS_AND_CHEST do
			if over[k] then
				out[k] = out[k]:Lerp(over[k], weight)
			end
		end
	end
	if i.hurt > 0 then -- the hit goes through it
		local h = i.hurt * i.hurt
		out.waist *= A(rad(18 * h), rad(8 * h), 0)
		out.neck *= A(rad(-15 * h), 0, rad(10 * h))
	end
	out.root = A(0, turnOf(i.yaw, s.yaw), 0) * hips
	return out
end

return Gait
