-- What the monsters cost the server. Run in a play test, on the server; takes 5 seconds and returns one line.
local Stats = game:GetService("Stats")
local RunService = game:GetService("RunService")

local all, asleep = 0, 0
for _, m in workspace:GetChildren() do
	local root = m:GetAttribute("Monster") and m:FindFirstChild("HumanoidRootPart")
	if root then
		all += 1
		asleep += if root.Anchored then 1 else 0
	end
end
local n, time, physics = 0, 0, 0
while time < 5 do
	time += RunService.Heartbeat:Wait()
	n += 1
	physics += (Stats :: any).PhysicsStepTime
end
return string.format(
	"monsters %d, asleep %d, physics %.2f ms, %.1f steps a second",
	all,
	asleep,
	physics / n * 1000,
	n / time
)
