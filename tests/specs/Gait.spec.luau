-- How monsters' bodies move (D-110): feet that stand don't slide, turns are never at once, blows land on time.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local Gait = luau.load(fs.readFile("src/client/Gait.luau"), {
	debugName = "Gait",
	environment = { CFrame = CFrame, Vector3 = Vector3, Vector2 = roblox.Vector2 },
})()

local function rig(id: string): any
	local model = roblox.deserializeModel(fs.readFile(`assets/models/monsters/{id}.rbxm`))[1]
	local joints, foot = {}, 0
	for key, part in Gait.KEYS do
		local p = model:FindFirstChild(part)
		local j = p:FindFirstChildOfClass("Motor6D")
		joints[key] = { C0 = j.C0 or CFrame.new(), C1 = j.C1 or CFrame.new() }
		if key == "lAnkle" then
			foot = p.Size.Z / 2
		end
	end
	return joints, Gait.body(joints, foot, 1)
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
	for id, speeds in { en_goblin = { 6.5, 13 }, en_werewolf = { 6.8, 13.7 }, en_troll = { 4.5, 9.1 } } do
		local joints, body = rig(id)
		local style = Gait.STYLES[id]

		T.test(`gait: {id} doesn't slide on the foot it stands on, at 22 and 60 frames a second`, function()
			for _, speed in speeds do
				for _, rate in { 22, 60 } do
					local s = Gait.new(0, 0.1)
					local at, was, worst, stood = Vector3.new(), {}, 0, 0
					for n = 1, rate * 4 do
						at += Vector3.new(0, 0, -speed / rate)
						local i = input(at, 0, nil, nil, 1 / rate)
						Gait.advance(s, body, style, i)
						local pose = Gait.pose(s, body, style, i)
						local _, duty = Gait.stride(style, body, speed, Gait.running(style, body, speed))
						for k, side in { "l", "r" } do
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
		end)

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
			T.ok(math.abs(Gait.turnOf(quick.yaw, want)) < math.rad(25), "faces whom it strikes")
		end)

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
