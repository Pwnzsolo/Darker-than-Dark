-- Plays a monster's motion (client/Gait) without Roblox and writes where every body part is, for draw.py.
--   lune run tools/motion/play <enemy id> <run|walk|start|turn|attack|idle> <out.json> [frames a second]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local id, what, out, rate =
	process.args[1], process.args[2], process.args[3], tonumber(process.args[4] or "30") or 30
local Gait = luau.load(fs.readFile("src/client/Gait.luau"), {
	debugName = "Gait",
	environment = { CFrame = CFrame, Vector3 = Vector3, Vector2 = roblox.Vector2 },
})()
local model = roblox.deserializeModel(fs.readFile(`assets/models/monsters/{id}.rbxm`))[1]
local joints, order = {}, {}
for _, d in model:GetDescendants() do
	if d:IsA("Motor6D") then
		joints[d.Part1.Name] = {
			C0 = d.C0 or CFrame.new(),
			C1 = d.C1 or CFrame.new(),
			from = d.Part0.Name,
			size = d.Part1.Size,
		}
	end
end
local byKey = {}
for key, part in Gait.KEYS do
	byKey[key] = joints[part]
end
local function visit(from: string)
	for part, j in joints do
		if j.from == from then
			table.insert(order, part)
			visit(part)
		end
	end
end
visit("HumanoidRootPart")
local style = Gait.STYLES[id]
local body = Gait.body(byKey, joints.LeftFoot.size.Z / 2, 1)
local state = Gait.new(0, 0.1)
local hip = -body.left.rest.Y
local BLOWS = { -- windup, active, recovery in seconds, from attacks.csv with floor 1's longer wind-up
	en_goblin = { 0.475, 0.14, 0.42 },
	en_werewolf = { 0.5, 0.18, 0.45 },
	en_troll = { 1.1875, 0.22, 1 },
}
local SPEED = { en_goblin = 12.95, en_werewolf = 13.65, en_troll = 9.1 }
local top = SPEED[id]
local at, yaw = Vector3.new(0, 0, 0), 0
local frames = {}
local parts = { root = {} }
local function step(t: number, dt: number)
	local speed, phase, through, seconds = 0, "idle", 0, 1
	if what == "run" then
		speed = top
	elseif what == "walk" then
		speed = top / 2
	elseif what == "start" then
		speed = if t > 0.4 and t < 1.7 then top else 0
	elseif what == "turn" then
		speed = top
		yaw = if t < 0.7 then 0 elseif t < 1.5 then math.rad(100) else math.rad(-60) -- the server turns it at once
	elseif what == "attack" then
		local b = BLOWS[id]
		local u = t - 0.3
		if u < 0 then
			phase = "idle"
		elseif u < b[1] then
			phase, through, seconds = "windup", u / b[1], b[1]
		elseif u < b[1] + b[2] then
			phase, through, seconds = "active", (u - b[1]) / b[2], b[2]
		elseif u < b[1] + b[2] + b[3] then
			phase, through, seconds = "recovery", (u - b[1] - b[2]) / b[3], b[3]
		end
	end
	at += CFrame.Angles(0, yaw, 0):VectorToWorldSpace(Vector3.new(0, 0, -speed * dt))
	local input = {
		dt = dt,
		at = at,
		yaw = yaw,
		phase = phase,
		through = through,
		seconds = seconds,
		hurt = 0,
		fall = 0,
	}
	Gait.advance(state, body, style, input)
	return Gait.pose(state, body, style, input), input
end
local warm = if what == "run" or what == "walk" then 2 else 0
local length = if what == "attack" then 0.6 + BLOWS[id][1] + BLOWS[id][2] + BLOWS[id][3] else 2.2
local t = -warm
local slip, low = 0, math.huge
local last = {}
while t < length do
	local dt = 1 / rate
	local pose = step(t, dt)
	t += dt
	if t < 0 then
		continue
	end
	local of = {}
	for k, v in Gait.KEYS do
		of[v] = pose[k]
	end
	local world = { HumanoidRootPart = CFrame.new(at + Vector3.new(0, 0, 0)) * CFrame.Angles(0, yaw, 0) }
	local frame = {}
	for _, part in order do
		local j = joints[part]
		world[part] = world[j.from] * j.C0 * (of[part] or CFrame.new()) * j.C1:Inverse()
		frame[part] = { world[part]:GetComponents() }
	end
	-- how far a standing foot slides, and how deep a foot goes into the floor
	for n, side in { "Left", "Right" } do
		local ankle = (world[side .. "Foot"] * joints[side .. "Foot"].C1).Position
		local _, duty =
			Gait.stride(style, body, state.way.Magnitude, Gait.running(style, body, state.way.Magnitude))
		local p = (state.phase + (n - 1) * 0.5) % 1
		if last[side] and p < duty * 0.62 and p > 0.1 then
			slip = math.max(slip, ((ankle - last[side]) * Vector3.new(1, 0, 1)).Magnitude)
		end
		last[side] = if p < duty * 0.62 and p > 0.02 then ankle else nil
		low = math.min(low, ankle.Y - body.left.rest.Y)
	end
	table.insert(frames, { parts = frame, x = at.X, z = at.Z })
end
print(id, what, "standing foot moves at most", slip, "studs a frame; ankle at lowest", low)
fs.writeFile(out, serde.encode("json", { id = id, what = what, floor = -hip, frames = frames, rate = rate }))
