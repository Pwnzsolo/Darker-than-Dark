-- Where does the frame time go? Run in a play test, on the client (Studio's execute_luau, or the command bar switched to
-- the client), standing still somewhere worth measuring. It switches one thing off at a time, measures, and puts it back.
-- A plain measurement comes before each one, because a warm PC drifts. It runs on its own for about a minute;
-- raise MEASURE for differences under 2 ms. The results are printed and kept in ReplicatedStorage.PerfReport.Value. Set WHERE to say where you stand.
local WHERE = "here"
local SETTLE, MEASURE = 0.4, 1.2

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local camera = workspace.CurrentCamera
local map = workspace:FindFirstChild("Map")
local undo = {}

local function set(inst, key, value)
	local old = inst[key]
	if old ~= value then
		inst[key] = value
		table.insert(undo, function()
			pcall(function()
				inst[key] = old
			end)
		end)
	end
end
local function each(root, class, fn)
	for _, d in root:GetDescendants() do
		if d:IsA(class) then
			fn(d)
		end
	end
end
local function far(p, studs)
	return (p.Position - camera.CFrame.Position).Magnitude > studs
end
local function hide(p)
	set(p, "Transparency", 1)
	each(p, "SurfaceAppearance", function(s)
		set(s, "Parent", nil)
	end)
	each(p, "Texture", function(t)
		set(t, "Transparency", 1)
	end)
end
-- client/Flicker owns the shadows of lights with this attribute; without it a light stays as we leave it
local function own(l)
	if l:GetAttribute("CastsShadow") then
		l:SetAttribute("CastsShadow", nil)
		table.insert(undo, function()
			l:SetAttribute("CastsShadow", true)
		end)
	end
end
local function lights(fn)
	each(workspace, "Light", function(l)
		if l.Parent and l.Parent:IsA("BasePart") then
			fn(l, l.Parent)
		end
	end)
end
local function monsters(fn)
	for _, m in workspace:GetChildren() do
		if m:GetAttribute("Monster") then
			fn(m)
		end
	end
end

local tests = {
	{
		"no light shadows",
		function()
			lights(function(l)
				own(l)
				set(l, "Shadows", false)
			end)
		end,
	},
	{
		"two nearest big lights cast shadows",
		function()
			local list = {}
			lights(function(l, p)
				if l:GetAttribute("CastsShadow") then
					table.insert(list, { l = l, d = (p.Position - camera.CFrame.Position).Magnitude })
				end
				own(l)
			end)
			table.sort(list, function(a, b)
				return a.d < b.d
			end)
			for i, e in list do
				set(e.l, "Shadows", i <= 2)
			end
		end,
	},
	{
		"no lights at all",
		function()
			lights(function(l)
				set(l, "Enabled", false)
			end)
		end,
	},
	{
		"no lights past 60 studs",
		function()
			lights(function(l, p)
				if far(p, 60) then
					set(l, "Enabled", false)
				end
			end)
		end,
	},
	{
		"no lights past 90 studs",
		function()
			lights(function(l, p)
				if far(p, 90) then
					set(l, "Enabled", false)
				end
			end)
		end,
	},
	{
		"no flicker",
		function()
			for _, l in CollectionService:GetTagged("Flicker") do
				CollectionService:RemoveTag(l, "Flicker")
				table.insert(undo, function()
					CollectionService:AddTag(l, "Flicker")
				end)
			end
		end,
	},
	{
		"no particles",
		function()
			each(workspace, "ParticleEmitter", function(e)
				set(e, "Enabled", false)
				e:Clear()
			end)
		end,
	},
	{
		"no particles past 60 studs",
		function()
			each(workspace, "ParticleEmitter", function(e)
				if e.Parent and e.Parent:IsA("BasePart") and far(e.Parent, 60) then
					set(e, "Enabled", false)
					e:Clear()
				end
			end)
		end,
	},
	{
		"no world past 90 studs",
		function()
			each(map or workspace, "BasePart", function(p)
				if far(p, 90 + p.Size.Magnitude / 2) then
					hide(p)
				end
			end)
		end,
	},
	{
		"no furniture and mouldings (every mesh of the map)",
		function()
			each(map or workspace, "MeshPart", hide)
		end,
	},
	{
		"meshes without their detailed surfaces",
		function()
			each(workspace, "SurfaceAppearance", function(s)
				set(s, "Parent", nil)
			end)
		end,
	},
	{
		"no monsters",
		function()
			monsters(function(m)
				each(m, "BasePart", hide)
			end)
		end,
	},
	{
		"no arms and nothing else on the camera",
		function()
			for _, c in camera:GetChildren() do
				set(c, "Parent", nil)
			end
		end,
	},
	{
		"no bloom, colour grade and haze",
		function()
			for _, e in Lighting:GetChildren() do
				if e:IsA("PostEffect") then
					set(e, "Enabled", false)
				elseif e:IsA("Atmosphere") then
					set(e, "Parent", nil)
				end
			end
		end,
	},
	{
		"no sun shadows",
		function()
			set(Lighting, "GlobalShadows", false)
		end,
	},
	{
		"no windows and bars",
		function()
			for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
				if g:IsA("ScreenGui") then
					set(g, "Enabled", false)
				end
			end
		end,
	},
	{
		"no labels in the world and no highlights",
		function()
			each(workspace, "BillboardGui", function(g)
				set(g, "Enabled", false)
			end)
			each(game:GetService("Workspace"), "Highlight", function(h)
				set(h, "Enabled", false)
			end)
		end,
	},
	{
		"camera in empty sky (scripts, physics and windows only)",
		function()
			local kind, at = camera.CameraType, camera.CFrame
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.new(0, 5000, 0) * CFrame.Angles(math.rad(80), 0, 0)
			table.insert(undo, function()
				camera.CFrame, camera.CameraType = at, kind
			end)
		end,
	},
}

local FIELDS = {
	{ "RenderCPUFrameTime", "cpu" },
	{ "RenderGPUFrameTime", "gpu" },
	{ "HeartbeatTime", "beat" },
	{ "PhysicsStepTime", "phys" },
	{ "SceneDrawcallCount", "draws" },
	{ "SceneTriangleCount", "tris" },
	{ "ShadowsDrawcallCount", "shDraws" },
	{ "ShadowsTriangleCount", "shTris" },
	{ "UI2DDrawcallCount", "uiDraws" },
}

-- Raw values as Roblox gives them (times may be seconds or milliseconds; the frame time tells which).
local function measure()
	local frames, time, worst = 0, 0, 0
	local sums = {}
	while time < MEASURE do
		local dt = RunService.RenderStepped:Wait()
		frames += 1
		time += dt
		worst = math.max(worst, dt)
		for _, f in FIELDS do
			local ok, v = pcall(function()
				return (Stats :: any)[f[1]]
			end)
			if ok and type(v) == "number" then
				sums[f[2]] = (sums[f[2]] or 0) + v
			end
		end
	end
	local out =
		{ string.format("%5.1f fps %5.1f ms worst %5.1f", frames / time, time / frames * 1000, worst * 1000) }
	for _, f in FIELDS do
		table.insert(
			out,
			if sums[f[2]] then string.format("%s=%.4g", f[2], sums[f[2]] / frames) else f[2] .. "=?"
		)
	end
	return table.concat(out, " ")
end

local value = ReplicatedStorage:FindFirstChild("PerfReport") or Instance.new("StringValue")
value.Name = "PerfReport"
value.Parent = ReplicatedStorage
local lines = {}
local function say(line)
	table.insert(lines, line)
	value.Value = table.concat(lines, "\n")
	print("[perf] " .. line)
end

task.spawn(function()
	local on, casting, emitters, parts, meshes = 0, 0, 0, 0, 0
	lights(function(l)
		on += if l.Enabled then 1 else 0
		casting += if l.Enabled and l.Shadows then 1 else 0
	end)
	each(workspace, "ParticleEmitter", function(e)
		emitters += if e.Enabled then 1 else 0
	end)
	each(workspace, "BasePart", function(p)
		parts += 1
		meshes += if p:IsA("MeshPart") then 1 else 0
	end)
	local v = camera.ViewportSize
	say(
		`{WHERE}: view {v.X}x{v.Y}, lights on {on}, casting {casting}, emitters {emitters}, parts {parts}, meshes {meshes}`
	)
	pcall(function()
		say(`quality {tostring(UserSettings():GetService("UserGameSettings").SavedQualityLevel)}`)
	end)
	for _, t in tests do
		task.wait(SETTLE)
		say("  plain" .. string.rep(" ", 47) .. measure())
		local ok, why = pcall(t[2])
		task.wait(SETTLE)
		say(string.format("%-54s", t[1]) .. measure() .. (if ok then "" else " ERROR " .. tostring(why)))
		for i = #undo, 1, -1 do
			pcall(undo[i])
		end
		table.clear(undo)
	end
	say("done")
end)
