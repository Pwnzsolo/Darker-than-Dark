--!strict
-- How a monster's body moves (D-110): steps that match the ground it covers, a run, a body that leans, sways and
-- breathes, turns led by the head, and blows with a wind-up, a strike and a settle. The poses are worked out from the
-- monster's own joints, so they fit any size. MonsterMotion feeds it and writes the result to the joints. Cosmetic:
-- where a monster is, which way it really faces and when a blow lands are the server's.
--
-- Angles as in Poses: X raises a limb forward or tips the torso back (+), Y turns to the monster's left (+), Z rolls.
-- Front is -Z. Lengths in a style are shares of the leg's length, so they grow with the monster.
local Styles = require(script.Parent:WaitForChild("GaitStyles"))
local P = Styles.P

local Gait = {}

local A = CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local clamp, max, min = math.clamp, math.max, math.min

export type Pose = Styles.Pose

type Leg = {
	knee: CFrame, -- from the hip, and the ankle from the knee, with the leg as it rests
	ankle: Vector3,
	hip: Vector3, -- from the middle of the hips
	rest: Vector3, -- the ankle at rest, from the root
	thigh: number, -- lengths, and the angles they have at rest
	shin: number,
	thighAt: number,
	shinAt: number,
	side: number, -- the angle the whole leg stands outwards at rest
	toe: number, -- from the ankle to the tip of the foot
}
-- `length`: of a leg, or how high the hips are if it has none.
export type Body = { left: Leg?, right: Leg?, pivot: Vector3, length: number, scale: number }

type Manner = Styles.Manner
type Blow = Styles.Blow
export type Style = Styles.Style
Gait.STYLES = Styles.STYLES
function Gait.styleOf(id: string): Style
	return Styles.STYLES[id] or Styles.PLAIN
end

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
-- The joints a body must have before it can be moved.
Gait.NEEDS = table.freeze({
	legs = {
		"root",
		"waist",
		"neck",
		"rShoulder",
		"rElbow",
		"lShoulder",
		"lElbow",
		"rHip",
		"rKnee",
		"rAnkle",
		"lHip",
		"lKnee",
		"lAnkle",
	},
	glide = { "root", "waist", "neck", "rShoulder", "rElbow", "lShoulder", "lElbow" },
	hop = { "root" },
}) :: { [string]: { string } }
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

-- Reads the lengths of a body from its joints (by Gait.KEYS key). `toe`: from a foot's middle to its tip. `height`: of
-- the root above the floor.
function Gait.body(j: { [string]: Ends }, toe: number, scale: number, height: number): Body
	local pivot = j.root.C1.Position
	if not j.lAnkle then
		return { left = nil, right = nil, pivot = pivot, length = height, scale = scale }
	end
	local function leg(side: string): Leg
		local hip, knee, ankle = j[side .. "Hip"], j[side .. "Knee"], j[side .. "Ankle"]
		local thigh = knee.C0.Position - hip.C1.Position
		local shin = ankle.C0.Position - knee.C1.Position
		local whole = thigh + shin
		return {
			hip = hip.C0.Position,
			rest = hip.C0.Position - pivot + whole, -- seen from the hip joint, as everything in a pose is
			knee = CFrame.new(thigh),
			ankle = shin,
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
	blow: Pose?, -- the blow, fall or special move that shows now, and how much of it
	blowWeight: number,
	shown: Pose, -- hips, chest, head and arms as they were last drawn
	from: Pose?, -- the same when it last began something else, while one becomes the other
	fade: number, -- seconds since the change
	doing: string,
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
		shown = {},
		from = nil,
		fade = 0,
		doing = "",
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
	attack: string?, -- the blow's row in attacks.csv
	act: string?, -- a boss's special move, and its pose
	actPose: Pose?,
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
	s.landed = ground + shuffle > 0
		and (s.phase < old or (style.kind ~= "hop" and old < 0.5 and s.phase >= 0.5))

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
	-- a foot pulled up as high as the hip is as good as beside it: the leg must not swing out sideways for that
	local out = math.atan2(v.X, max(-v.Y, (leg.thigh + leg.shin) * 0.5))
	-- and never much higher than the knee: short legs would fold up past the belly
	local down = min(v.Y * math.cos(out) - v.X * sin(out), -(leg.thigh + leg.shin) * 0.42)
	local side = out - leg.side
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
		local go = if b.aims then 0.96 else 1 - min(0.32, 0.13 / max(i.seconds, 0.1))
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

local function blend(a: Pose, b: Pose, t: number): Pose
	local out: Pose = table.clone(b)
	for k, cf in a do
		out[k] = if b[k] then cf:Lerp(b[k], t) else cf
	end
	return out
end

local FADE = { act = 0.24, stagger = 0.1, downed = 0.14, blow = 0.1, none = 0.3 } :: { [string]: number }

-- What it does besides walking and standing (a blow, a fall, a boss's special move), each turning into the next.
function Gait.over(s: State, style: Style, i: Input)
	local fall = FALLS[i.phase]
	local striking = i.phase == "windup" or i.phase == "active" or i.phase == "recovery"
	local blow = style.others[i.attack or ""] or style.blow
	local fresh = i.phase == "windup" and s.lastPhase ~= "windup"
	if fresh then
		s.left = blow.swap and not s.left
	end
	s.lastPhase = i.phase

	local doing, pose, weight = "none", nil :: Pose?, 0
	if fall then
		doing, pose, weight = i.phase, fall, 1
	elseif i.actPose then
		doing, pose, weight = "act " .. (i.act or ""), i.actPose, 1
		local nod = i.actPose.neck
		if style.neck and nod then
			pose = table.clone(i.actPose)
			pose.neck = CFrame.new():Lerp(nod, style.neck)
		end
	elseif striking then
		local from, to, t, w = strike(blow, i)
		local now = if t > 0 then blend(from, to, t) else from
		doing, pose, weight = "blow", if s.left then mirrored(now) else now, w
	end
	if fresh or doing ~= s.doing then
		s.from, s.fade, s.doing = s.shown, 0, doing
	end
	s.shown = {}
	s.fade += i.dt
	if s.fade >= (FADE[doing] or FADE.act) then
		s.from = nil
	end
	s.blow, s.blowWeight = pose, weight
end

-- A joint with the blow, fall or move laid over the walk, `cf` being the pose's part in it.
local function layer(s: State, key: string, walk: CFrame, cf: CFrame?): CFrame
	local now = if cf and s.blowWeight > 0 then walk:Lerp(cf, s.blowWeight) else walk
	local from = s.from and s.from[key]
	if from then
		now = from:Lerp(now, smooth(s.fade / (FADE[s.doing] or FADE.act)))
	end
	s.shown[key] = now
	return now
end

-- A lump that heaves itself along: gathers, leaps, lands. What floats inside it comes after.
local function heave(
	s: State,
	body: Body,
	style: Style,
	i: Input,
	run: number,
	go: number,
	duty: number
): Pose
	local L, w, r = body.length, style.walk, style.run
	local function high(p: number): number -- above or below where it rests
		p %= 1
		if p < duty then
			return -mix(w.crouch, r.crouch, run) * sin(pi * p / duty)
		end
		return mix(w.lift, r.lift, run) * sin(pi * (p - duty) / (1 - duty))
	end
	local a = s.phase * 2 * pi
	local breath = sin(s.clock * style.breath[1] * 2 * pi)
	local up = high(s.phase) * go + breath * 0.02 - 0.02
	local tip = mix(w.lean, r.lean, run) * cos(a - duty * 2 * pi) * go -- nose up as it leaves, down as it lands
	local bank = clamp(s.spin * s.way.Magnitude / body.scale * 0.35, -10, 10)
	local out: Pose = {}
	local hips = CFrame.new(0, up * L, 0)
		* A(
			rad(tip - s.lean * 0.6 + breath * style.breath[2]),
			rad(sin(a) * mix(w.twist, r.twist, run) * go),
			rad(sin(a) * mix(w.roll, r.roll, run) * go + bank)
		)
	local late = (high(s.phase - 0.12) - high(s.phase)) * go * L
	local slosh = clamp(s.lean, -16, 16)
	out.waist = CFrame.new(0, clamp(late * 0.2, -0.03 * L, 0.03 * L), slosh * 0.0015 * L)
		* A(rad(slosh * 0.12 + breath * 0.5), rad(sin(s.clock * 0.7) * 1.5), rad(sin(s.clock * 0.9)))
	out.neck = CFrame.new(0, clamp(late * 0.1, -0.02 * L, 0.02 * L), 0) * A(0, rad(s.glance * 0.12), 0)
	local over: Pose = s.blow or {}
	local function placed(k: string): CFrame?
		local cf = over[k]
		if k == "root" and s.doing == "downed" then -- stays the right way up
			return A(0, 0, rad(24)) + Vector3.new(0, -0.1 * L, 0)
		end
		return if cf then cf.Rotation + cf.Position * L else nil
	end
	hips = layer(s, "root", hips, placed("root"))
	out.waist = layer(s, "waist", out.waist, placed("waist"))
	out.neck = layer(s, "neck", out.neck, placed("neck"))
	if i.hurt > 0 then
		hips *= A(rad(12 * i.hurt * i.hurt), 0, rad(8 * i.hurt * i.hurt))
	end
	out.root = A(0, turnOf(i.yaw, s.yaw), 0) * hips
	return out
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
	if style.kind == "hop" then
		Gait.over(s, style, i)
		return heave(s, body, style, i, run, go, duty)
	end
	local turning = clamp(math.abs(s.spin) / 5, 0, 1) * (1 - go)

	Gait.over(s, style, i)
	local downed = i.phase == "downed"
	s.loose += ((if downed then 1 else 0) - s.loose) * (1 - math.exp(-i.dt * (if downed then 16 else 7)))

	-- the hips
	local a = s.phase * 2 * pi
	local mid = duty * pi -- the left foot carries it here
	local breath = sin(s.clock * style.breath[1] * 2 * pi)
	-- highest over the standing foot when it walks, in the air when it runs
	local bob = cos(2 * (a - mid)) * mix(1, -1, run) * m("bob") * go
	local left, right = body.left, body.right
	local crouch = 0
	if left and right then
		local half = stride / 2 * go
		local stands = -(left.rest.Y + right.rest.Y) / 2 + (left.hip.Y - body.pivot.Y)
		local low = stands - math.sqrt(max(0.01, (L * 0.985) ^ 2 - half * half)) -- so far down that the feet still reach
		crouch = max(mix(0.03, m("crouch"), go) * L + (0.012 * breath) * L, low + m("bob") * go * L)
		crouch += m("limp") * L * go * max(0, -cos(a - mid)) -- drops onto the bad leg
	else
		crouch = -sin(s.clock * 1.9) * style.hover * L
	end
	local shift = sin(s.clock * style.breath[1] * 1.7) * (if left then 0.05 else 0.012) * (1 - go) -- its weight, from foot to foot
	local x = (cos(a - mid) * -m("sway") * go + shift) * L
	local bank = clamp(s.spin * speed / body.scale * 0.35, -12, 12)
	local lean = m("lean") * go + s.lean
	local inHips = if left then 1 / 3 else 0.55 -- a gown leans as a whole, and its hem hangs back
	local roll = cos(a - mid) * m("roll") * go
	local twist = cos(a) * -m("twist") * go
	local hips = CFrame.new(x, bob * L - crouch, 0)
		* A(0, rad(twist), 0)
		* A(rad(-lean * inHips), 0, rad(roll + bank))
	local over: Pose = s.blow or {}
	local cf: CFrame? = over.root
	if cf then
		-- a blow adds to the way it stands; lying down replaces it
		local at = cf.Position * L
		cf = if downed
			then cf.Rotation + (at - Vector3.new(0, i.fall, 0))
			else (hips.Rotation * cf.Rotation) + (hips.Position + at)
	end
	hips = layer(s, "root", hips, cf)

	-- the feet
	local out: Pose = {}
	local tip, _, _ = hips:ToEulerAnglesXYZ()
	for n, leg in if left and right then { left, right } else {} do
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

	-- while it falls and gets up its legs stick out: the hips stay so high that no foot goes through the floor
	if s.loose > 0.001 then
		local sunk = 0
		for n, leg in if left and right then { left, right } else {} do
			local k = if n == 1 then "l" else "r"
			local thigh, shin = CFrame.new(leg.hip - body.pivot) * out[k .. "Hip"], out[k .. "Knee"]
			local at = hips * (thigh * leg.knee * shin * leg.ankle)
			sunk = max(sunk, leg.rest.Y - 0.06 * L - at.Y)
		end
		hips += Vector3.new(0, sunk, 0)
	end

	-- the chest, the head and the arms follow a little late
	local late = a - 0.5
	local behind = clamp(math.deg(turnOf(s.yaw, i.yaw)), -70, 70) -- the head is there first, then the chest
	local glance = s.glance * (1 - go * 0.75)
	local hunch = style.hunch * (1 - go * 0.5)
	out.waist = A(rad(-lean * (1 - inHips) - hunch + breath * style.breath[2] * (1 - go * 0.6)), 0, 0)
		* A(0, rad(-1.7 * cos(late) * -m("twist") * go + behind * 0.4), rad(-roll * 0.4))
	out.neck = A(rad(lean * 0.85 + hunch * 0.8 + sin(2 * late) * 3 * go), 0, 0)
		* A(
			0,
			rad(0.7 * cos(late) * -m("twist") * go + behind * 0.5 + glance),
			rad(-roll * 0.3 - bank * 0.6 + style.cock * (1 - 0.4 * go))
		)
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

	for _, k in ARMS_AND_CHEST do
		out[k] = layer(s, k, out[k], over[k])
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
