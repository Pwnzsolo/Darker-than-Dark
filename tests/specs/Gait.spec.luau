-- How monsters' bodies move (D-110): feet that stand don't slide, turns are never at once, blows land on time.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local world: any = { CFrame = CFrame, Vector3 = Vector3, Vector2 = roblox.Vector2 }
world.script = {
	Parent = {
		WaitForChild = function(_, name: string)
			return name
		end,
	},
}
function world.require(name: string): any
	return luau.load(fs.readFile(`src/client/{name}.luau`), { debugName = name, environment = world })()
end
local Gait, Poses = world.require("Gait"), world.require("Poses")
local attacks: { [string]: any } = {}
for _, row in require("../../src/shared/Data/Generated/Combat/Attacks") do
	attacks[row.id] = row
end

local function rig(id: string): any
	local model = roblox.deserializeModel(fs.readFile(`assets/models/monsters/{id}.rbxm`))[1]
	local joints, foot = {}, 0
	for key, part in Gait.KEYS do
		local p = model:FindFirstChild(part)
		local j = p and p:FindFirstChildOfClass("Motor6D")
		if j then
			joints[key] = { C0 = j.C0 or CFrame.new(), C1 = j.C1 or CFrame.new() }
			if key == "lAnkle" then
				foot = p.Size.Z / 2
			end
		end
	end
	return joints, Gait.body(joints, foot, 1, model:FindFirstChildOfClass("Humanoid").HipHeight + 1)
end

local SCALE = { en_countess = 1.45, en_troll_king = 1.5, en_archfiend = 1.35 } :: { [string]: number }
local MONSTERS: { any } = {}
for _, row in require("../../src/shared/Data/Generated/Enemies/Enemies") do
	if fs.isFile(`assets/models/monsters/{row.id}.rbxm`) then
		local top = row.move_speed / 100 * 3.5 / (SCALE[row.id] or 1)
		table.insert(MONSTERS, { id = row.id, speeds = { top / 2, top } })
	end
end

-- Where an ankle is, from the pose.
local function ankle(joints: any, pose: any, root: any, side: string): any
	local at = root
	for _, key in { "root", side .. "Hip", side .. "Knee", side .. "Ankle" } do
		at = at * joints[key].C0 * pose[key] * joints[key].C1:Inverse()
	end
	return (at * joints[side .. "Ankle"].C1).Position
end

local function input(at: any, yaw: number, phase: string?, through: number?, dt: number?): any
	return {
		dt = dt or 1 / 30,
		at = at,
		yaw = yaw,
		phase = phase or "idle",
		through = through or 0,
		seconds = 0.5,
		hurt = 0,
		fall = 0,
	}
end

return function(T: any)
	T.test("gait: every enemy has a style, a body it fits and blows with a row", function()
		T.ok(#MONSTERS >= 17)
		for id, style in Gait.STYLES do
			T.ok(attacks[style.attack], `{id}: {style.attack}`)
			for name in style.others do
				T.ok(attacks[name], `{id}: {name}`)
			end
		end
		for _, m in MONSTERS do
			T.ok(Gait.STYLES[m.id], m.id)
			local joints = rig(m.id)
			for _, key in Gait.NEEDS[Gait.STYLES[m.id].kind] do
				T.ok(joints[key], `{m.id} has no {key}`)
			end
		end
	end)

	T.test("gait: a body whose hips hang from a lower joint (Roblox's own) stands just as high", function()
		local joints, body = rig("en_hollowed")
		local style = Gait.STYLES.en_hollowed
		local function feet(js: any, b: any): number
			local s = Gait.new(0, 0.1)
			local i = input(Vector3.new(), 0)
			for _ = 1, 30 do
				Gait.advance(s, b, style, i)
				Gait.pose(s, b, style, i)
			end
			return ankle(js, Gait.pose(s, b, style, i), CFrame.new(), "l").Y
		end
		local low = table.clone(joints)
		low.root = { C0 = joints.root.C0 * CFrame.new(0, -1, 0), C1 = joints.root.C1 }
		local other = Gait.body(low, body.left.toe - joints.lAnkle.C1.Position.Z, 1, 3)
		T.ok(math.abs(feet(low, other) - feet(joints, body) + 1) < 0.001)
	end)

	for _, m in MONSTERS do
		local id, speeds = m.id, m.speeds
		local joints, body = rig(id)
		local style = Gait.STYLES[id]

		if body.left then
			T.test(
				`gait: {id} doesn't slide on the foot it stands on, at 22 and 60 frames a second`,
				function()
					for _, speed in speeds do
						for _, rate in { 22, 60 } do
							local s = Gait.new(0, 0.1)
							local at, was, worst, stood = Vector3.new(), {}, 0, 0
							for n = 1, rate * 4 do
								at += Vector3.new(0, 0, -speed / rate)
								local i = input(at, 0, nil, nil, 1 / rate)
								Gait.advance(s, body, style, i)
								local pose = Gait.pose(s, body, style, i)
								local _, duty =
									Gait.stride(style, body, speed, Gait.running(style, body, speed))
								for k, side in { "l", "r" } do
									local across = pose[side .. "Hip"].RightVector
									local swung = math.abs(math.deg(math.atan2(across.Y, across.X)))
									T.ok(swung < 50, `the {side} leg swings out sideways: {swung}`)
									local thigh = pose[side .. "Hip"].LookVector
									T.ok(
										math.deg(math.atan2(thigh.Y, -thigh.Z)) < 95 and thigh.Z < 0.1,
										`the {side} thigh folds up past the belly`
									)
									local p = (s.phase + (k - 1) * 0.5) % 1
									local flat = n > rate * 2 and p > 0.02 and p < duty * 0.6
									local now = ankle(joints, pose, CFrame.new(at), side)
									if flat and was[side] then
										worst = math.max(worst, math.abs(now.Z - was[side].Z) * rate)
										stood += 1
									end
									was[side] = if flat then now else nil
								end
							end
							T.ok(stood > 0 or rate == 22, "it stands on its feet")
							T.ok(worst < speed * 0.06, `slides {worst} studs a second at {speed}`)
						end
					end
				end
			)
		end

		T.test(`gait: {id} turns smoothly, and is round before it strikes`, function()
			local s = Gait.new(0, 0.1)
			local at, most = Vector3.new(), 0
			local want = math.rad(150)
			for _ = 1, 30 do
				local before = s.yaw
				Gait.advance(s, body, style, input(at, want, "windup"))
				most = math.max(most, math.abs(s.yaw - before))
				T.ok(s.yaw < want + 0.05, "no swinging past")
			end
			T.ok(most < want * 0.6, "not at once")
			local quick = Gait.new(0, 0.1)
			for _ = 1, 14 do -- under half a second: the shortest wind-up
				Gait.advance(quick, body, style, input(at, want, "windup"))
			end
			T.ok(
				math.abs(Gait.turnOf(quick.yaw, want)) < math.rad(if style.turn < 6 then 40 else 25),
				"faces whom it strikes"
			)
		end)

		if style.kind ~= "hop" then
			T.test(`gait: {id}'s arm is out when the blow lands, whichever hand it is`, function()
				local s = Gait.new(0, 0.1)
				for _ = 1, 2 do
					local pose
					for n = 0, 15 do
						local i = input(Vector3.new(), 0, "windup", n / 15)
						Gait.advance(s, body, style, i)
						pose = Gait.pose(s, body, style, i)
					end
					local hand = if s.left then "lShoulder" else "rShoulder"
					local want = style.blow.hit.rShoulder.LookVector.Y
					T.ok(math.abs(pose[hand].LookVector.Y - want) < 0.02, "at the pose of the hit")
					Gait.pose(s, body, style, input(Vector3.new(), 0))
				end
			end)
		end

		T.test(`gait: {id} goes from one thing to the next without a jerk`, function()
			local s = Gait.new(0, 0.1)
			local at = Vector3.new()
			local was: any = nil
			local function go(phase: string, act: string?, n: number)
				for k = 1, n do
					local i = input(at, 0, phase, k / n, 1 / 60)
					i.act, i.actPose = act, if act then Poses.POSE[act] else nil
					Gait.advance(s, body, style, i)
					local pose = Gait.pose(s, body, style, i)
					if was and phase ~= "windup" and phase ~= "active" then
						for key, cf in pose do
							local _, angle = (was[key]:Inverse() * cf):ToAxisAngle()
							T.ok(math.abs(angle) < 0.6, `{key} jerks into {phase} {act}: {angle}`)
						end
					end
					was = pose
				end
			end
			for _ = 1, 2 do
				go("idle", nil, 30)
				go("windup", nil, 20)
				go("stagger", nil, 20)
				go("idle", "boss_roar", 10)
				go("idle", "boss_slump", 20)
				go("downed", nil, 40)
			end
		end)

		if body.left then
			T.test(`gait: {id}'s feet stay above the floor when it falls and gets up`, function()
				local s = Gait.new(0, 0.1)
				for n = 1, 150 do
					local i =
						input(Vector3.new(), 0, if n > 30 and n < 90 then "downed" else "idle", 0, 1 / 60)
					i.fall = -body.left.rest.Y * 0.95
					Gait.advance(s, body, style, i)
					local pose = Gait.pose(s, body, style, i)
					for _, side in { "l", "r" } do
						local leg = if side == "l" then body.left else body.right
						local floor = joints.root.C0.Position.Y + leg.rest.Y
						local deep = floor - ankle(joints, pose, CFrame.new(), side).Y
						T.ok(deep < 0.15 * body.length, `{side} foot {deep} under the floor at {n}`)
					end
				end
			end)
		end

		T.test(`gait: {id} survives a long frame, a jump to another place and a fall`, function()
			local s = Gait.new(0, 0.1)
			local at = Vector3.new()
			for n, phase in { "idle", "idle", "windup", "stagger", "downed", "downed", "idle", "idle" } do
				at += Vector3.new(if n == 2 then 500 else 3, 0, 0)
				local i = input(at, n, phase, 0.5, if n % 2 == 0 then 0.8 else 0.001)
				Gait.advance(s, body, style, i)
				for key, cf in Gait.pose(s, body, style, i) do
					for _, x in { cf:GetComponents() } do
						T.ok(x == x and math.abs(x) < 50, `{key} at step {n}`)
					end
				end
			end
		end)
	end
end
