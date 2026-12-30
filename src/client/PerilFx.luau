--!strict
-- What traps, blessings and mimics look like. Cosmetic: ChestService and ShrineService have already decided everything.
--   * A sprung chest shakes and shows where its harm will reach, then darts, fire or a ringing bell.
--   * A blessed player wears it: wind at their heels, a shell of light, or embers. Your own shows its time by the bars.
--   * A mimic's jaw opens before it bites, snaps shut, and chatters as it walks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))

local PerilFx = {}
local player = Players.LocalPlayer
local FAR = 160 -- studs; nobody sees a trap from further away
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local WARN = Color3.fromRGB(255, 84, 84)

local function bare(size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, at, color, material
	p.Parent = workspace
	return p
end

local function fade(p: BasePart, seconds: number, goal: { [string]: any })
	local t =
		TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t.Completed:Connect(function()
		p:Destroy()
	end)
	t:Play()
end

local function burst(at: Vector3, texture: string, color: Color3, count: number, speed: number, size: number)
	local p = bare(Vector3.one * 0.2, CFrame.new(at), color, Enum.Material.Neon)
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new(size, size * 0.3)
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = if texture == SMOKE then 0 else 0.8
	e.Rate = 0
	e.Parent = p
	e:Emit(count)
	task.delay(1.2, function()
		p:Destroy()
	end)
end

-- A ring that opens on the floor or in the air.
local function ring(at: CFrame, from: number, to: number, seconds: number, color: Color3)
	local p =
		bare(Vector3.new(0.1, from, from), at * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.Neon)
	p.Shape = Enum.PartType.Cylinder
	p.Transparency = 0.55
	fade(p, seconds, { Size = Vector3.new(0.1, to, to), Transparency = 1 })
end

local PLAY: { [string]: (at: CFrame, reach: number) -> () } = {
	click = function(at)
		-- a flash at the lock: get away
		burst((at * CFrame.new(0, 0, -1.6)).Position, SPARK, WARN, 14, 9, 0.5)
		local p = bare(Vector3.one, at, WARN, Enum.Material.Neon)
		p.Shape, p.Transparency = Enum.PartType.Ball, 0.4
		fade(p, 0.35, { Size = Vector3.one * 5, Transparency = 1 })
	end,
	darts = function(at, reach)
		for i = -3, 3 do
			local way = at * CFrame.new(i * 0.4, 0.2, -1.5) * CFrame.Angles(0, math.rad(-i * 5), 0)
			local dart =
				bare(Vector3.new(0.12, 0.12, 1.4), way, Color3.fromRGB(140, 230, 110), Enum.Material.Neon)
			fade(dart, 0.22, { CFrame = way * CFrame.new(0, 0, -reach) })
		end
		burst((at * CFrame.new(0, 0, -1.8)).Position, SMOKE, Color3.fromRGB(130, 210, 100), 12, 8, 1.4)
	end,
	fire = function(at, reach)
		burst(at.Position + Vector3.new(0, 1, 0), FIRE, Color3.fromRGB(255, 150, 60), 60, reach * 2, 3)
		burst(at.Position + Vector3.new(0, 1, 0), SMOKE, Color3.fromRGB(70, 60, 60), 16, reach, 3)
		ring(
			CFrame.new(at.Position - Vector3.new(0, 0.9, 0)),
			2,
			reach * 2,
			0.45,
			Color3.fromRGB(255, 120, 40)
		)
	end,
	alarm = function(at)
		for i = 0, 3 do
			task.delay(i * 1.1, function()
				ring(CFrame.new(at.Position + Vector3.new(0, 1.6, 0)), 2, 34, 0.9, Style.GOLD)
			end)
		end
	end,
	disarmed = function(at)
		burst((at * CFrame.new(0, 0, -1.6)).Position, SPARK, Style.STAMINA, 16, 6, 0.45)
	end,
}

-- Blessings -----------------------------------------------------------------------------------------

local COLORS: { [string]: Color3 } = {}
local NAMES: { [string]: string } = {}
for _, s in Db.shrines do
	COLORS[s.kind] = Color3.fromHex(s.color_hex)
	NAMES[s.kind] = s.name:gsub("^Shrine of the ", ""):gsub("^Shrine of ", "")
end

local function emitter(
	parent: Instance,
	texture: string,
	color: Color3,
	rate: number,
	size: number
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new(size, 0)
	e.Transparency = NumberSequence.new(0.25, 1)
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Speed = NumberRange.new(1, 3)
	e.Rate = rate
	e.LightEmission = 0.8
	e.Parent = parent
	return e
end

-- What a blessed character wears; destroyed together when the blessing ends.
local function dress(character: Model, kind: string): { Instance }
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local color = COLORS[kind]
	if not (root and color) then
		return {}
	end
	local feet = Instance.new("Attachment")
	feet.Position = Vector3.new(0, -2.6, 0)
	feet.Parent = root
	local worn: { Instance } = { feet }
	if kind == "swift" then
		emitter(feet, SMOKE, color, 14, 1)
		for _, x in { -0.7, 0.7 } do
			local low, high = Instance.new("Attachment"), Instance.new("Attachment")
			low.Position, high.Position = Vector3.new(x, -2.5, 0.3), Vector3.new(x, -1.7, 0.3)
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = low, high
			t.Color = ColorSequence.new(color)
			t.Transparency = NumberSequence.new(0.35, 1)
			t.Lifetime, t.LightEmission = 0.4, 0.8
			low.Parent, high.Parent, t.Parent = root, root, root
			table.insert(worn, low)
			table.insert(worn, high)
			table.insert(worn, t)
		end
	elseif kind == "ward" then
		local shell = bare(Vector3.one * 7.4, root.CFrame, color, Enum.Material.ForceField)
		shell.Shape, shell.Transparency = Enum.PartType.Ball, 0.35
		shell.Anchored, shell.Massless = false, true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = root, shell
		w.Parent = shell
		table.insert(worn, shell)
	elseif kind == "embers" then
		local hand = character:FindFirstChild("RightHand")
		local at = Instance.new("Attachment")
		at.Parent = if hand then hand else root
		emitter(at, FIRE, color, 22, 0.8)
		emitter(feet, SPARK, color, 8, 0.4)
		table.insert(worn, at)
	end
	return worn
end

local function watchBlessings()
	local function watch(character: Model)
		local worn: { Instance } = {}
		local function change()
			for _, inst in worn do
				inst:Destroy()
			end
			local kind = character:GetAttribute("Blessing") :: string?
			worn = if kind then dress(character, kind) else {}
			if character:GetAttribute("Blessing") ~= kind then
				change() -- it changed while the character was still loading
			end
		end
		character:GetAttributeChangedSignal("Blessing"):Connect(change)
		character.Destroying:Connect(function()
			for _, inst in worn do
				inst:Destroy()
			end
		end)
		change()
	end
	local function of(p: Player)
		p.CharacterAdded:Connect(watch)
		if p.Character then
			task.spawn(watch, p.Character)
		end
	end
	Players.PlayerAdded:Connect(of)
	for _, p in Players:GetPlayers() do
		of(p)
	end
end

-- The blessing you carry and how long it lasts, beside your health.
local function chip()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterBlessing"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromOffset(128, 24)
	l.BackgroundColor3 = Style.PANEL
	l.BackgroundTransparency = 0.1
	l.Font = Style.FONT
	l.TextSize = 15
	l.Visible = false
	l.Parent = gui
	Style.round(l)
	local line = Style.outline(l)
	Screen.watch(function()
		local phone = Screen.phone()
		l.Size = if phone then UDim2.fromOffset(112, 18) else UDim2.fromOffset(128, 24)
		l.TextSize = if phone then 13 else 15
		l.Position = if phone
			then UDim2.new(0.5, 106, 0, 55)
			elseif Screen.touch() then UDim2.new(0.5, 138, 0, 7)
			else UDim2.new(0, 294, 1, -83)
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local c = player.Character
			local kind = c and c:GetAttribute("Blessing") :: string?
			local ends = c and c:GetAttribute("BlessingUntil") :: number?
			l.Visible = kind ~= nil and ends ~= nil
			if kind and ends then
				local left = math.max(0, math.ceil(ends - workspace:GetServerTimeNow()))
				l.Text = string.format("%s  %d:%02d", NAMES[kind] or kind, left // 60, left % 60)
				l.TextColor3, line.Color = COLORS[kind] or Style.INK, COLORS[kind] or Style.LINE
			end
		end
	end)
end

-- Mimics --------------------------------------------------------------------------------------------

local jaws: { [Model]: { hinge: Motor6D?, angle: number } } = {}
local OPEN = { windup = 62, active = 0, recovery = 22, stagger = 40 } :: { [string]: number } -- degrees

local function moveJaws(dt: number)
	for model, jaw in jaws do
		local hinge = jaw.hinge
		if not hinge then
			hinge = model:FindFirstChild("LidHinge", true) :: Motor6D? -- its parts may stream in late
			jaw.hinge = hinge
		end
		if hinge then
			local phase = (model:GetAttribute("CombatPhase") :: string?) or "idle"
			local root = model.PrimaryPart
			local speed = if root then (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude else 0
			local goal = OPEN[phase]
				or (if speed > 1 then 14 + 10 * math.sin(time() * 14) else 7 + 4 * math.sin(time() * 2))
			jaw.angle += (goal - jaw.angle) * math.min(1, dt * (if phase == "active" then 40 else 12))
			hinge.Transform = CFrame.Angles(math.rad(jaw.angle), 0, 0)
		end
	end
end

local function watchMimics()
	local function add(inst: Instance)
		if inst:IsA("Model") and inst:GetAttribute("Monster") == "en_mimic" then
			jaws[inst] = { hinge = nil, angle = 0 }
			inst.Destroying:Connect(function()
				jaws[inst] = nil
			end)
		end
	end
	workspace.ChildAdded:Connect(add)
	for _, inst in workspace:GetChildren() do
		add(inst)
	end
	-- joints are written inside the simulation step, as in WeaponVisuals
	local ok = pcall(function()
		(RunService :: any):BindToSimulation(function()
			moveJaws(1 / 60)
		end)
	end)
	if not ok then
		RunService.PreSimulation:Connect(moveJaws)
	end
end

function PerilFx.start()
	Net.get("Peril").OnClientEvent:Connect(function(kind: string, at: CFrame, reach: number)
		local camera = workspace.CurrentCamera
		local play = PLAY[kind]
		if play and camera and (camera.CFrame.Position - at.Position).Magnitude < FAR then
			play(at, reach)
		end
	end)
	watchBlessings()
	chip()
	watchMimics()
end

return PerilFx
