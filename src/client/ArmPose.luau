--!strict
-- Where the first-person hands and forearms go (client/ViewModel): numbers only, so tests and tools/models/arms_view can
-- use them. A hand takes hold of a grip and its forearm comes from the elbow, just out of view.
--
-- Hands and sleeves are modelled as in tools/models/arms.py. A hand: thumb along +Y, wrist towards +Z, what it holds
-- through the origin. A sleeve: the wrist at the origin, the elbow towards +Z.
local ArmPose = {}

export type Hand = { hand: CFrame, sleeve: CFrame, stretch: number }

local A = CFrame.Angles
local rad = math.rad

ArmPose.SCALE = 0.42 -- of the models: a fist is this many studs high
local WRIST = Vector3.new(0.06, 0, 1.12) -- in the models, for a right hand
local LONG = 2.9 -- of a sleeve in the models
local SLANT = rad(38) -- a handle can lie this far across the palm before the wrist has to bend
ArmPose.ELBOW = Vector3.new(1.9, -2.5, -1.1) -- the right one in camera space, below and beside the screen

-- `grip`: +Y runs along what is held, towards its blade; `elbow` in the same space. `side` is 1 for right, -1 for left.
function ArmPose.solve(grip: CFrame, elbow: Vector3, side: number): Hand
	local axis = grip.UpVector
	local way = elbow - grip.Position
	way = if way.Magnitude > 1e-3 then way.Unit else Vector3.new(0, -1, 0)
	-- turn the hand on the handle, as far as it goes, until the forearm comes in square to it
	local square = axis - way * axis:Dot(way)
	if square.Magnitude < 0.05 then -- the handle points along the forearm: thumb up
		square = Vector3.yAxis - way * way.Y
	end
	if square.Magnitude < 0.05 then
		square = Vector3.zAxis
	end
	square = square.Unit
	local apart = math.acos(math.clamp(axis:Dot(square), -1, 1))
	local up = if apart < 1e-3 then square else axis:Lerp(square, math.min(1, SLANT / apart)).Unit
	local back = way - up * way:Dot(up)
	if back.Magnitude < 0.05 then
		back = square:Cross(axis)
	end
	back = back.Unit
	local hand = CFrame.fromMatrix(grip.Position, up:Cross(back), up, back)
	local wrist = hand * (WRIST * Vector3.new(side, 1, 1) * ArmPose.SCALE)
	local down = elbow - wrist
	-- the outside of a left sleeve is the other side: it is the same model, turned round
	local sleeve = CFrame.lookAt(wrist, wrist - down, up) * A(0, 0, if side < 0 then math.pi else 0)
	return { hand = hand, sleeve = sleeve, stretch = math.max(1, down.Magnitude / (LONG * ArmPose.SCALE)) }
end

function ArmPose.elbow(side: number): Vector3
	return ArmPose.ELBOW * Vector3.new(side, 1, 1)
end

-- What the other hand does while the right one has the weapon: the grip pose, and whether it is a fist.
local function at(x: number, y: number, z: number, pitch: number, roll: number): CFrame
	return CFrame.new(x, y, z) * A(rad(pitch), 0, rad(roll))
end
local FREE: { [string]: CFrame } = {
	idle = at(-1.2, -1.3, -2.15, -20, -25),
	windup = at(-1.05, -1.05, -2.0, -10, -30),
	active = at(-1.45, -1.3, -1.8, -20, -40),
	recovery = at(-1.25, -1.35, -2.0, -20, -30),
	block = at(-0.75, -0.95, -2.05, -10, 20),
	brace = at(-0.7, -0.85, -1.9, -5, 25),
	charge = at(-0.9, -1.0, -1.8, -10, 10),
	stagger = at(-1.55, -0.8, -2.1, 10, -50),
	windup_cast = at(-0.85, -0.95, -1.8, 0, -15),
	active_cast = at(-0.5, -0.5, -2.75, -5, -30),
	windup_shove = at(-0.85, -1.1, -1.5, 0, -10),
	active_shove = at(-0.45, -0.6, -2.8, 0, -20),
	windup_raise = at(-0.95, -1.35, -1.9, -10, -20),
	active_raise = at(-0.85, -0.1, -2.3, 5, -30),
	roll = at(-0.55, -1.25, -1.5, 0, 35),
	downed = at(-1.3, -1.45, -1.9, -10, -70),
}

-- The other hand's place for a pose key of the view model ("windup_left", "active_cast", "idle"...).
function ArmPose.free(key: string): CFrame
	return FREE[key] or FREE[string.match(key, "^(%a+)_") or ""] or FREE.idle
end

-- Where on a weapon the second hand holds, in studs of the drawn weapon along its handle. nil: one hand is enough.
local SECOND: { [string]: number } = { sword_2h = -0.47, mace_2h = 0.72, staff = 0.72 }
function ArmPose.second(family: string?): number?
	return if family then SECOND[family] else nil
end

-- A shield on the left arm, in camera space: its middle, facing away from the eyes. Raised, its rim stays under the
-- crosshair, so the attacker can still be seen.
local function facing(x: number, y: number, z: number, pitch: number, yaw: number): CFrame
	return CFrame.new(x, y, z) * A(rad(pitch), rad(yaw), 0)
end
local SHIELD: { [string]: CFrame } = {
	idle = facing(-1.25, -1.3, -1.95, -8, 32),
	windup = facing(-1.2, -1.15, -1.85, -8, 28),
	active = facing(-1.5, -1.35, -1.75, -10, 45),
	block = facing(-0.3, -0.85, -1.9, 6, 6),
	brace = facing(-0.15, -0.8, -1.9, 8, 0),
	charge = facing(-0.15, -0.8, -2.0, 12, 0),
	windup_shove = facing(-0.6, -0.95, -1.5, 5, 15),
	active_shove = facing(-0.2, -0.85, -2.6, 0, 4),
	stagger = facing(-1.5, -1.0, -1.9, 15, 55),
	roll = facing(-0.7, -1.2, -1.6, 20, 20),
}
function ArmPose.shield(key: string): CFrame
	return SHIELD[key] or SHIELD[string.match(key, "^(%a+)_") or ""] or SHIELD.idle
end
-- The fist on the bar behind a shield, and a book in the hand.
ArmPose.BAR = CFrame.new(0, 0, 0.17) * A(0, 0, rad(-90))
ArmPose.BOOK = A(rad(-18), rad(12), rad(18))

-- A torch leans outwards at the edge of the view, so its flame stays out of the middle; a lantern hangs from the fist.
-- Both stay clear of a weapon held across to block.
local CLEAR = { block = "idle", brace = "idle", charge = "idle" }
function ArmPose.torch(key: string): CFrame
	local free = ArmPose.free(CLEAR[key] or key).Position
	return CFrame.new(free + Vector3.new(-0.15, 0.05, 0)) * A(rad(-12), 0, rad(16))
end
function ArmPose.lantern(key: string): CFrame
	local free = ArmPose.free(CLEAR[key] or key).Position
	return CFrame.new(free.X - 0.15, math.max(free.Y + 0.7, -0.6), free.Z - 0.4) * A(0, 0, rad(-90))
end

-- Close to a wall or door, what the hands hold would go into it. So they first draw back and tip it upright, then sink
-- out of sight. `off`: studs from the eyes to the wall ahead. How far along that is, 0 to 1, and where it puts them.
ArmPose.CROWD = 4.6 -- where it starts: just past the tip of the longest blade
function ArmPose.crowd(off: number): number
	return math.clamp((ArmPose.CROWD - off) / 2.4, 0, 1)
end
local WRISTS = CFrame.new(0, -1, -2.1)
function ArmPose.lower(by: number): CFrame
	local tip, sink = math.min(1, by / 0.4), math.max(0, (by - 0.4) / 0.6)
	return CFrame.new(0, -4.5 * sink, 0.9 * by) * WRISTS * A(rad(45) * tip, 0, 0) * WRISTS:Inverse()
end

-- Beside a wall they move over instead. `hand`: the outside of a hand, seen from the eyes; `at` and `normal`: the wall
-- there, seen the same way. Studs to the side, away from the wall.
function ArmPose.aside(hand: Vector3, at: Vector3, normal: Vector3): number
	local deep = (at - hand):Dot(normal)
	if deep <= 0 or math.abs(normal.X) < 0.5 then
		return 0 -- clear of it, or it is ahead rather than beside
	end
	return deep / normal.X
end

-- As far over as they go; what is still missing then makes them sink, on the same scale as `crowd`.
ArmPose.OVER = 1.4
function ArmPose.share(aside: number): (number, number)
	local over = math.clamp(aside, -ArmPose.OVER, ArmPose.OVER)
	return over, math.clamp(math.abs(aside - over) * 2, 0, 1)
end

-- Eases towards a goal, never faster than `most` a second, so a slow frame doesn't make the hands jump.
function ArmPose.ease(from: number, goal: number, dt: number, most: number): number
	local step = (goal - from) * (1 - math.exp(-12 * dt))
	return from + math.clamp(step, -most * dt, most * dt)
end

-- Hand over hand up a rope: the right and the left hand after `t` seconds, from the eyes, for someone facing the rope.
-- The rope is half a stud thick with its middle 1.2 studs away (ExtractionService): the hands close on its near side.
local ROPE = 0.93
function ArmPose.climb(t: number): (CFrame, CFrame)
	local swing, rising = math.sin(t * 4) * 0.27, math.cos(t * 4)
	-- the hand on its way up goes round the outside of the other
	return CFrame.new(0.05 + 0.42 * math.max(0, rising), swing, -ROPE),
		CFrame.new(-0.05 - 0.42 * math.max(0, -rising), -swing, -ROPE)
end

-- The hand with a potion or a bandage: up from below, to the mouth, and back. `t`: seconds since it began.
function ArmPose.item(t: number): CFrame
	local up = math.clamp(t / 0.35, 0, 1)
	up = up * up * (3 - 2 * up)
	return at(-0.95, -1.7, -1.8, -10, -15):Lerp(at(-0.35, -0.62 + 0.03 * math.sin(t * 7), -1.65, 25, -20), up)
end

-- A bow's string is drawn by the other hand, back towards the cheek.
ArmPose.STRING_REST = at(0.95, -1.35, -1.9, -20, 25)
local DRAWN, NOCK = Vector3.new(0.1, -0.42, -2.3), Vector3.new(0.3, -0.52, -1.45)
local ahead = (DRAWN - NOCK).Unit
local upright = Vector3.new(0.28, 0.96, 0)
upright = (upright - ahead * upright:Dot(ahead)).Unit
ArmPose.BOW_DRAWN = CFrame.fromMatrix(DRAWN, ahead, upright) -- the arrow, +X, points away from the string hand
ArmPose.STRING_DRAWN = ArmPose.BOW_DRAWN.Rotation * A(0, rad(-90), 0) + NOCK

-- One half of a bow's string, from its tip to where it is held: the middle of the part and its length.
function ArmPose.string(bow: CFrame, tip: Vector3, nock: Vector3): (CFrame, number)
	local from = bow * tip
	local way = nock - from
	return CFrame.lookAt(from + way / 2, nock) * A(rad(90), 0, 0), way.Magnitude
end

return ArmPose
