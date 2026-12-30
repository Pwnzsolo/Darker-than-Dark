--!strict
-- What the floor bosses look like in a fight (D-049): a health bar with their name while someone stands near an awake
-- one, circles on the floor that fill up before they strike, and the moment they do. Cosmetic: BossService decides.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossHazard = require(Shared.Core.BossHazard)
local Config = require(Shared.Config)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Audio = require(Shared.Audio)
local HitMarker = require(script.Parent.HitMarker)
local Impact = require(script.Parent.Impact)
local Screen = require(script.Parent.Screen)
local Style = require(script.Parent.Style)

local BossUi = {}
local player = Players.LocalPlayer
local NEAR = 85 -- studs at which the bar shows

local COLORS: { [string]: Color3 } = {
	en_countess = Color3.fromRGB(255, 40, 72),
	en_troll_king = Color3.fromRGB(255, 170, 60),
	en_archfiend = Color3.fromRGB(255, 96, 40),
}
local SMOKE = Color3.fromRGB(120, 80, 170)
local CRYSTAL = Color3.fromRGB(96, 214, 255)
local OPEN = Color3.fromRGB(255, 214, 110)
local S = Config.StudsPerMetre
local RING_PARTS = 36
-- Seconds before an Earthbreaker ring arrives to say "jump". Feet are high enough from 0.05 to 0.45 s after take-off,
-- so this leaves time to react and none to land too early.
local SOON = 0.6

-- What to do about it, under the name of the move.
local ADVICE: { [string]: string } = {
	rush = "Step out of the lane",
	wave = "Jump over the ring, or roll through it",
	rain = "Leave the circles",
	blink = "It strikes whoever is furthest away",
	toss = "Leave the circles",
	mirror = "Only the real one's jewels glow",
	ring = "Stand between the shards",
	beam = "Run ahead of it, or get behind a pillar or crystal",
	shell = "Break the crystals",
	slam = "Run",
}
-- the ones too long for a phone
local SHORT: { [string]: string } = {
	wave = "Jump or roll over the ring",
	blink = "Strikes whoever is furthest",
	beam = "Outrun it, or hide",
	mirror = "The real one's jewels glow",
}

local function tip(kind: string): string
	return (if Screen.phone() then SHORT[kind] else nil) or ADVICE[kind] or ""
end

local folder: Folder

local function flat(at: Vector3, radius: number, tall: number, color: Color3, clear: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, color, clear
	p.Size = Vector3.new(tall, radius * 2, radius * 2)
	p.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = folder
	return p
end

local function tween(p: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(p, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

local function block(size: Vector3, at: CFrame, color: Color3, clear: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, color, clear
	p.Size, p.CFrame = size, at
	p.Parent = folder
	return p
end

-- In first person a warning on the floor under your own feet is out of sight (D-100). So it has a low wall of light round
-- it, and while you stand in it the edges of the screen glow and an arrow shows the shortest way out.
local WALL = 1.5 -- studs high
-- `inside` also gives the way out over the floor, or JUMP for what has to be jumped over
local JUMP = Vector3.yAxis
type Inside = (Vector3) -> (boolean, Vector3?)
type Zone = { inside: Inside, till: number }
local zones: { Zone } = {}

local function zone(seconds: number, inside: Inside)
	table.insert(zones, { inside = inside, till = os.clock() + seconds })
end

-- The nearest spot outside all of them, for where several overlap: the way there, or nil if it is far.
local lastWay = Vector3.zero -- keep to it while it is about as short, or the arrow would flick to and fro
local function around(at: Vector3): Vector3?
	local function clear(way: Vector3): boolean
		for _, z in zones do
			local inside, out = z.inside(at + way)
			if inside and out ~= JUMP then
				return false
			end
		end
		return true
	end
	for far = 2, 40, 2 do
		for i = 0, 15 do
			local way = CFrame.Angles(0, i / 16 * 2 * math.pi, 0).LookVector * far
			if clear(way) then
				local same = lastWay * (far + 2)
				lastWay = if lastWay ~= Vector3.zero and clear(same) then lastWay else way.Unit
				return lastWay * far
			end
		end
	end
	return nil
end

-- Does somebody at `at` stand in a place that is about to be struck? And the shortest way out.
function BossUi.inDanger(at: Vector3): (boolean, Vector3?)
	local now = os.clock()
	local count, first = 0, nil :: Vector3?
	for i = #zones, 1, -1 do
		if zones[i].till <= now then
			table.remove(zones, i)
		else
			local inside, way = zones[i].inside(at)
			if inside and way == JUMP then
				return true, JUMP
			elseif inside then
				count += 1
				first = way
			end
		end
	end
	if #zones > 1 and count > 0 then
		return true, around(at) or first
	end
	return count > 0, first
end

local STOREY = 9 -- studs up or down that still count as the same floor
local function circleZone(at: Vector3, radius: number, seconds: number)
	zone(seconds, function(p)
		local d = p - at
		return math.abs(d.Y) < STOREY and d.X * d.X + d.Z * d.Z <= radius * radius, Vector3.new(d.X, 0, d.Z)
	end)
end

-- The whole circle at once, and a brighter one that fills it: when they meet, it strikes.
local function mark(at: Vector3, radius: number, seconds: number, boss: string)
	local color = COLORS[boss] or COLORS.en_countess
	local whole = flat(at + Vector3.new(0, 0.12, 0), radius, 0.1, color, 0.72)
	local fill = flat(at + Vector3.new(0, 0.18, 0), 0.3, 0.1, color, 0.35)
	tween(fill, seconds, { Size = Vector3.new(0.1, radius * 2, radius * 2) }, Enum.EasingStyle.Linear)
	circleZone(at, radius, seconds)
	local parts = { whole, fill }
	local n = math.clamp(math.ceil(radius * 1.5), 8, 24)
	for i = 1, n do
		local long = 2 * radius * math.tan(math.pi / n)
		local turn = CFrame.Angles(0, i / n * 2 * math.pi, 0) * CFrame.new(0, WALL / 2, -radius)
		table.insert(parts, block(Vector3.new(long, WALL, 0.12), CFrame.new(at) * turn, color, 0.55))
	end
	task.delay(seconds + 0.05, function()
		for _, p in parts do
			tween(p, 0.2, { Transparency = 1 })
		end
		task.wait(0.25)
		for _, p in parts do
			p:Destroy()
		end
	end)
end

local function blast(at: Vector3, radius: number, boss: string)
	local color = COLORS[boss] or COLORS.en_countess
	local column = flat(at + Vector3.new(0, 3, 0), radius * 0.92, 6, color, 0.35)
	tween(column, 0.35, { Transparency = 1, Size = Vector3.new(9, radius * 1.5, radius * 1.5) })
	Audio.play("boss_blast", column)
	Impact.dust(at + Vector3.new(0, 0.2, 0), color, 14, 14)
	Impact.quake(at, math.clamp(radius / 14, 0.5, 1.6), 60)
	task.delay(4, function()
		column:Destroy()
	end)
end

local function puff(at: Vector3, speed: number)
	local p = flat(at + Vector3.new(0, 0.2, 0), 1, 0.2, SMOKE, 1)
	Impact.dust(at + Vector3.new(0, 0.3, 0), SMOKE, 24, 12)
	Audio.play("boss_puff", p, 1, speed)
	task.delay(4, function()
		p:Destroy()
	end)
end

-- Runs `draw` with 0 to 1 every frame for so long, then `done`.
local function during(seconds: number, draw: (number) -> (), done: () -> ())
	local start = os.clock()
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - start) / seconds
		if t >= 1 then
			link:Disconnect()
			done()
		else
			draw(t)
		end
	end)
end

-- The lane it is about to come down, filling from its end to the wall.
local function lane(from: Vector3, to: Vector3, half: number, seconds: number, boss: string)
	local long = (to - from).Magnitude
	if long < 0.1 then
		return
	end
	local color = COLORS[boss] or COLORS.en_countess
	local lie = CFrame.lookAt(from, to)
	local whole = block(Vector3.new(half * 2, 0.1, long), lie * CFrame.new(0, 0.12, -long / 2), color, 0.72)
	local fill = block(Vector3.new(half * 2, 0.1, 0.1), lie * CFrame.new(0, 0.18, 0), color, 0.35)
	zone(seconds, function(p)
		local o = lie:PointToObjectSpace(p)
		return math.abs(o.X) <= half and o.Z <= 0 and o.Z >= -long and math.abs(o.Y) < STOREY,
			lie.RightVector * (if o.X < 0 then -1 else 1)
	end)
	local sides = {}
	for i, x in { -half, half } do
		sides[i] = block(Vector3.new(0.12, WALL, long), lie * CFrame.new(x, WALL / 2, -long / 2), color, 0.55)
	end
	during(seconds, function(t)
		fill.Size = Vector3.new(half * 2, 0.1, long * t)
		fill.CFrame = lie * CFrame.new(0, 0.18, -long * t / 2)
	end, function()
		tween(whole, 0.4, { Transparency = 1 })
		tween(fill, 0.4, { Transparency = 1 })
		for _, p in sides do
			tween(p, 0.4, { Transparency = 1 })
		end
		task.wait(0.45)
		for _, p in sides do
			p:Destroy()
		end
		whole:Destroy()
		fill:Destroy()
	end)
end

local function rush(root: BasePart, seconds: number, color: Color3)
	Audio.play("boss_puff", root, 1, 1.5)
	local last = root.Position
	during(seconds, function()
		if (root.Position - last).Magnitude > 5 then
			last = root.Position
			Impact.dust(last - Vector3.new(0, 3, 0), color, 6, 10)
		end
	end, function()
		Impact.quake(root.Position, 0.9, 60)
	end)
end

-- A low wall of light runs out over the floor, as high as you have to jump.
local function wave(at: Vector3, reach: number, seconds: number, delay: number, boss: string)
	local color = COLORS[boss] or COLORS.en_countess
	local edge = flat(at + Vector3.new(0, 0.1, 0), reach, 0.08, color, 0.86)
	local high, wide = Db.ai.boss_wave_jump_m * S, Db.ai.boss_wave_width_m * S
	local starts = os.clock() + delay
	zone(delay + seconds, function(p) -- it is almost here
		local d = p - at
		local far = math.sqrt(d.X * d.X + d.Z * d.Z)
		local t = os.clock() - starts
		local near, soon = reach * t / seconds, reach * (t + SOON) / seconds
		return t > -SOON and math.abs(d.Y) < STOREY and far <= reach and far >= near and far <= soon, JUMP
	end)
	task.delay(delay, function()
		local spot = flat(at, 1, 0.1, color, 1)
		Audio.play("boss_blast", spot, 1, 0.8)
		Impact.quake(at, 1.5, 80)
		Impact.dust(at + Vector3.new(0, 0.3, 0), color, 24, 20)
		local parts: { Part } = {}
		for i = 1, RING_PARTS do
			parts[i] = block(Vector3.one, CFrame.new(at), color, 0.25)
		end
		during(seconds, function(t)
			local r = math.max(reach * t, 0.5)
			local long = 2 * r * math.tan(math.pi / RING_PARTS) * 1.05
			for i, p in parts do
				p.Size = Vector3.new(long, high * (0.75 + 0.25 * (i % 2)), wide)
				p.CFrame = CFrame.new(at)
					* CFrame.Angles(0, i / RING_PARTS * 2 * math.pi, 0)
					* CFrame.new(0, high / 2, -r)
				p.Transparency = 0.25 + 0.35 * t
			end
		end, function()
			for _, p in parts do
				p:Destroy()
			end
			edge:Destroy()
			task.wait(3)
			spot:Destroy()
		end)
	end)
end

-- Before an Earthbreaker: how far it will run, and the ground breaking up under his feet.
local function stomp(model: Model, root: BasePart, reach: number, seconds: number)
	local color = COLORS[(model:GetAttribute("Monster") :: string?) or ""] or COLORS.en_troll_king
	local hum = model:FindFirstChildOfClass("Humanoid")
	local floor = root.Position - Vector3.new(0, root.Size.Y / 2 + (if hum then hum.HipHeight else 2), 0)
	local parts = { flat(floor + Vector3.new(0, 0.1, 0), reach, 0.08, color, 0.86) }
	local middle = flat(floor + Vector3.new(0, 0.16, 0), reach, 0.1, color, 0.7)
	table.insert(parts, middle)
	-- it closes in on him; when it is gone, the ring runs out
	tween(middle, seconds, { Size = Vector3.new(0.1, 2, 2) }, Enum.EasingStyle.Linear)
	for i = 1, RING_PARTS do
		local long = 2 * reach * math.tan(math.pi / RING_PARTS)
		local turn = CFrame.Angles(0, i / RING_PARTS * 2 * math.pi, 0) * CFrame.new(0, 0.4, -reach)
		table.insert(parts, block(Vector3.new(long, 0.8, 0.12), CFrame.new(floor) * turn, color, 0.6))
	end
	task.delay(seconds, function()
		for _, p in parts do
			p:Destroy()
		end
	end)
end

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
sight.RespectCanCollide = true

-- Where the beam points at `angle`, as a line from the boss to whatever stops it.
local function beamLine(model: Model, root: BasePart, angle: number): (Vector3, Vector3)
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local from = root.Position + dir * 2
	local skip: { Instance } = { model, folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	sight.FilterDescendantsInstances = skip
	local long = Db.ai.boss_beam_m * S
	local hit = workspace:Raycast(from, dir * long, sight)
	return from, if hit then hit.Position else from + dir * long
end

-- The warning: a thin line where the beam will start, and a ghost that shows which way it will turn.
local function aim(model: Model, root: BasePart, a0: number, a1: number, seconds: number)
	local color = COLORS.en_archfiend
	local line, ghost =
		block(Vector3.one, root.CFrame, color, 0.3), block(Vector3.one, root.CFrame, color, 0.75)
	local function place(p: Part, angle: number, thick: number)
		local from, to = beamLine(model, root, angle)
		p.Size = Vector3.new(thick, thick, math.max((to - from).Magnitude, 0.1))
		p.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to + (to - from))
	end
	during(seconds, function(t)
		place(line, a0, 0.2 + 0.5 * t)
		place(ghost, a0 + (a1 - a0) * 0.3 * ((t * 2) % 1), 0.25)
	end, function()
		line:Destroy()
		ghost:Destroy()
	end)
end

local function beam(model: Model, root: BasePart, a0: number, a1: number, seconds: number, half: number)
	local outer = block(Vector3.one, root.CFrame, COLORS.en_archfiend, 0.45)
	local core = block(Vector3.one, root.CFrame, Color3.fromRGB(255, 236, 170), 0.05)
	local floor = block(Vector3.one, root.CFrame, COLORS.en_archfiend, 0.6)
	local feet = root.Position.Y
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		feet -= hum.HipHeight + root.Size.Y / 2
	end
	Audio.play("boss_blast", root, 1, 0.6)
	local from0, to0 = beamLine(model, root, a0)
	local over = false
	zone(seconds, function(p)
		local line = Vector3.new(to0.X - from0.X, 0, to0.Z - from0.Z)
		local d = Vector3.new(p.X - from0.X, 0, p.Z - from0.Z)
		if over or line.Magnitude < 0.1 then
			return false, nil
		end
		local along = line.Unit
		local off = d - along * d:Dot(along)
		local on = d:Dot(along) > 0 and d:Dot(along) < line.Magnitude + half
		return on and off.Magnitude < half + 4 and math.abs(p.Y - from0.Y) < STOREY, off
	end)
	during(seconds, function(t)
		if not root:IsDescendantOf(workspace) or (model:GetAttribute("Act") == "exposed") then
			outer.Transparency, core.Transparency, floor.Transparency = 1, 1, 1
			over = true
			return
		end
		local from, to = beamLine(model, root, BossHazard.beamAngle(a0, a1, t))
		from0, to0 = from, to
		local long = math.max((to - from).Magnitude, 0.1)
		local lie = CFrame.lookAt(from:Lerp(to, 0.5), to + (to - from))
		local flicker = 1 + 0.12 * math.sin(t * 160)
		outer.Size, outer.CFrame = Vector3.new(half * 1.5 * flicker, half * 1.5 * flicker, long), lie
		core.Size, core.CFrame = Vector3.new(half * 0.7, half * 0.7, long), lie
		-- close to the eyes it would be a white screen
		local eyes = (workspace.CurrentCamera :: Camera).CFrame.Position
		local o = lie:PointToObjectSpace(eyes)
		local away = Vector3.new(o.X, o.Y, math.max(0, math.abs(o.Z) - long / 2)).Magnitude
		local clear = 1 - math.clamp((away - half) / 10, 0, 1)
		outer.Transparency, core.Transparency = 0.45 + 0.4 * clear, 0.05 + 0.65 * clear
		-- what counts is how near you stand to it on the floor
		floor.Size = Vector3.new(half * 2, 0.1, long)
		floor.CFrame = lie - Vector3.new(0, lie.Position.Y - feet - 0.15, 0)
		if math.random() < 0.3 then
			Impact.dust(to, COLORS.en_archfiend, 2, 10)
		end
	end, function()
		outer:Destroy()
		core:Destroy()
		floor:Destroy()
	end)
end

local function pool(at: Vector3, radius: number, seconds: number)
	circleZone(at, radius, seconds)
	local p = flat(at + Vector3.new(0, 0.14, 0), radius, 0.12, COLORS.en_archfiend, 0.25)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = COLORS.en_archfiend, radius * 1.8, 1, false
	glow.Parent = p
	during(seconds, function(t)
		p.Transparency = 0.3 + 0.12 * math.sin(t * seconds * 7) + 0.4 * math.max(0, t - 0.8) / 0.2
	end, function()
		p:Destroy()
	end)
end

-- A stream of light from a crystal to the boss it shields: follow it to find the crystals.
local function feed(root: BasePart, heart: Model)
	local from = heart:WaitForChild("HumanoidRootPart", 5)
	if not (from and from:IsA("BasePart")) then
		return
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = from, root
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Color = ColorSequence.new(CRYSTAL)
	b.Width0, b.Width1 = 0.9, 0.35
	b.LightEmission, b.FaceCamera = 1, true
	b.Transparency = NumberSequence.new(0.35)
	b.Parent = from
	heart.Destroying:Connect(function()
		a1:Destroy()
	end)
end

-- The shield itself, and the glow of a boss that is helpless; both follow its attributes.
type Look = { shell: Part?, open: Highlight? }
local shown: { [Model]: Look } = {}
local function dress(m: Model)
	local root = m:FindFirstChild("HumanoidRootPart")
	local on = shown[m]
	if not (root and root:IsA("BasePart")) then
		return
	elseif not on then
		on = { shell = nil, open = nil } :: Look
		shown[m] = on :: Look
		m.Destroying:Connect(function()
			local last = shown[m]
			shown[m] = nil
			if last and last.shell then
				last.shell:Destroy()
			end
		end)
	end
	local now = on :: Look
	if m:GetAttribute("Shell") then
		local ball = now.shell
		if not ball then
			ball = block(Vector3.one * 15, root.CFrame, CRYSTAL, 0.2)
			ball.Shape, ball.Material = Enum.PartType.Ball, Enum.Material.ForceField
			now.shell = ball
		end
		(ball :: Part).CFrame = CFrame.new(root.Position + Vector3.new(0, 1, 0))
	elseif now.shell then
		now.shell:Destroy()
		now.shell = nil
	end
	local left = ((m:GetAttribute("ExposedUntil") :: number?) or 0) - workspace:GetServerTimeNow()
	if left > 0 then
		local h = now.open
		if not h then
			h = Instance.new("Highlight")
			h.FillColor, h.OutlineColor = OPEN, OPEN
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Parent = m
			now.open = h
		end
		(h :: Highlight).FillTransparency = 0.7 + 0.15 * math.sin(os.clock() * 9)
	elseif now.open then
		now.open:Destroy()
		now.open = nil
	end
end

function BossUi.start()
	folder = Instance.new("Folder")
	folder.Name = "BossFx"
	folder.Parent = workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "Boss"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- under the HUD, whose bag and chest windows it would cover
	gui.Parent = player:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	local function label(size: number, y: number, tall: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font = Style.TITLE_FONT
		l.TextSize = size
		l.TextColor3 = Style.INK
		l.TextStrokeTransparency = 0.4
		l.Position = UDim2.fromOffset(0, y)
		l.Size = UDim2.new(1, 0, 0, tall)
		l.Text = ""
		l.Parent = frame
		return l
	end
	local name = label(20, 0, 22)
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(0, 25)
	back.Size = UDim2.new(1, 0, 0, 16)
	back.BackgroundColor3 = Style.WELL
	back.BorderSizePixel = 0
	back.Parent = frame
	Style.round(back, 8)
	local rim = Style.outline(back, Style.GOLD, 2)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Style.HEALTH
	fill.BorderSizePixel = 0
	fill.Parent = back
	Style.round(fill, 8)
	local move = label(17, 44, 20)
	move.TextColor3 = Style.GOLD
	local advice = label(14, 64, 18)
	Screen.watch(function()
		-- under the darkness clock
		local touch, phone = Screen.touch(), Screen.phone()
		frame.Position = UDim2.new(0.5, 0, 0, if phone then 77 elseif touch then 144 else 46)
		frame.Size = if phone
			then UDim2.fromOffset(200, 44)
			else UDim2.new(if touch then 0.4 else 0.34, 0, 0, 84)
		-- on a phone all of it has to end above the crosshair
		name.TextSize, move.TextSize = if phone then 14 else 20, if phone then 13 else 17
		name.Size = UDim2.new(1, 0, 0, if phone then 15 else 22)
		back.Position = UDim2.fromOffset(0, if phone then 17 else 25)
		back.Size = UDim2.new(1, 0, 0, if phone then 9 else 16)
		move.Position = UDim2.fromOffset(0, if phone then 28 else 44)
		move.Size = UDim2.new(1, 0, 0, if phone then 14 else 20)
		-- there is room for one line, so the advice takes the place of the move's name
		advice.TextSize = if phone then 13 else 14
		advice.TextStrokeTransparency = if phone then 0 else 0.4
		advice.Position = UDim2.fromOffset(0, if phone then 27 else 64)
		advice.Size = UDim2.new(1, 0, 0, if phone then 12 else 18)
		advice.TextColor3 = if phone then Style.GOLD else Style.INK
	end)

	-- the edges of the screen while the player stands where a blow is about to land
	local edges: { Frame } = {}
	for i, e in
		{
			{ UDim2.fromScale(0, 0), UDim2.fromScale(0.09, 1), 0 },
			{ UDim2.fromScale(0.91, 0), UDim2.fromScale(0.09, 1), 180 },
			{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.12), 90 },
			{ UDim2.fromScale(0, 0.88), UDim2.fromScale(1, 0.12), 270 },
		} :: { any }
	do
		local f = Instance.new("Frame")
		f.Name = "Danger"
		f.Position, f.Size = e[1], e[2]
		f.BorderSizePixel, f.ZIndex, f.Visible = 0, 0, false
		local g = Instance.new("UIGradient")
		g.Rotation = e[3]
		g.Transparency = NumberSequence.new(0.35, 1)
		g.Parent = f
		f.Parent = gui
		edges[i] = f
	end

	-- the way out of it, round the crosshair
	local out = Instance.new("Frame")
	out.Name = "Way"
	out.AnchorPoint = Vector2.new(0.5, 0.5)
	out.Position, out.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(200, 200)
	out.BackgroundTransparency, out.Visible = 1, false
	out.Parent = gui
	local arrow = Instance.new("TextLabel")
	arrow.Name = "Arrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0)
	arrow.Position, arrow.Size = UDim2.fromScale(0.5, 0), UDim2.fromOffset(120, 56)
	arrow.BackgroundTransparency = 1
	arrow.Font, arrow.TextSize = Style.TITLE_FONT, 54
	arrow.TextColor3, arrow.TextStrokeTransparency = OPEN, 0
	arrow.Parent = out
	local shownWay = Vector3.zero
	local function showWay(danger: boolean, way: Vector3?, dt: number)
		local camera = workspace.CurrentCamera
		out.Visible = danger and way ~= nil and camera ~= nil
		if not out.Visible then
			shownWay, lastWay = Vector3.zero, Vector3.zero
			return
		end
		local jump = way == JUMP
		arrow.Text = if jump then "JUMP" else "▲"
		arrow.TextSize = if jump then 36 else 54
		local look, to = (camera :: Camera).CFrame, way :: Vector3
		if not jump then -- turn to it, don't jump
			if shownWay == Vector3.zero then
				local flat = look.LookVector * Vector3.new(1, 0, 1)
				shownWay = if to.Magnitude >= 0.5 or flat.Magnitude < 0.01 then to.Unit else flat.Unit
			end
			-- right in the middle every way is as short: keep to the last one, or straight on
			to = if to.Magnitude >= 0.5 then HitMarker.turn(shownWay, to, dt) else shownWay
			shownWay = to
		end
		out.Rotation = if jump then 0 else HitMarker.angle(look.LookVector, to)
	end

	local moveUntil = 0
	local lastPhase: any = nil -- of the boss whose bar shows
	Net.get("BossFx").OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any, e: any)
		if kind == "mark" then
			mark(a, b, c, d)
		elseif kind == "blast" then
			blast(a, b, c)
		elseif kind == "lane" then
			lane(a, b, c, d, e)
		elseif kind == "wave" then
			wave(a, b, c, d, e)
		elseif kind == "pool" then
			pool(a, b, c)
		elseif kind == "rise" then
			puff(a, 0.7)
		elseif kind == "blink" then
			puff(a - Vector3.new(0, 3, 0), 1.2)
			puff(b - Vector3.new(0, 3, 0), 0.9)
			HitMarker.warn(folder, b, 1.2) -- she may be behind you now
		elseif typeof(a) == "Instance" then
			local root = (a :: Instance):FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				return -- too far away to be streamed in
			elseif kind == "cast" then
				HitMarker.warn(a, root.Position, c, true)
				if frame.Visible then
					move.Text = b
					advice.Text = ""
					for _, row in Db.bossMoves do
						if row.boss == (a :: Instance):GetAttribute("Monster") and row.move == d then
							advice.Text = tip(row.kind)
						end
					end
					moveUntil = os.clock() + c + 1.5
				end
				for _, row in Db.bossMoves do
					if
						row.kind == "wave"
						and row.move == d
						and row.boss == (a :: Instance):GetAttribute("Monster")
					then
						stomp(a, root, row.radius_m * S, c)
					end
				end
				Audio.play("boss_cast", root)
			elseif kind == "rush" then
				rush(root, c, COLORS[((a :: Instance):GetAttribute("Monster") :: string?) or ""] or SMOKE)
			elseif kind == "aim" then
				aim(a, root, b, c, d)
			elseif kind == "beam" then
				beam(a, root, b, c, d, e)
			elseif kind == "heart" then
				if typeof(b) == "Instance" then -- it may not have streamed in here yet
					feed(root, b :: any)
				end
			elseif kind == "shatter" then
				Impact.dust(root.Position, CRYSTAL, if b then 50 else 15, 24)
				if b then
					Audio.play("boss_blast", root, 1, 1.5)
					Impact.quake(root.Position, 1.4, 80)
				end
			elseif kind == "exposed" then
				Audio.play("boss_cast", root, 1, 0.6)
			elseif kind == "wake" or kind == "rage" then
				Impact.quake(root.Position, 1.2, 80)
			end
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local best: Model?, bestD = nil, NEAR
		local danger, way = false, nil :: Vector3?
		if root and root:IsA("BasePart") and player:GetAttribute("Place") == "raid" then
			danger, way = BossUi.inDanger(root.Position)
			for _, m in CollectionService:GetTagged("Boss") do
				if
					m:IsA("Model")
					and m:GetAttribute("Awake")
					and ((m:GetAttribute("Health") :: number?) or 1) > 0
					and m:IsDescendantOf(workspace)
				then
					local dist = (m:GetPivot().Position - root.Position).Magnitude
					if dist < bestD then
						best, bestD = m, dist
					end
				end
			end
		end
		for _, m in CollectionService:GetTagged("Boss") do
			if m:IsA("Model") and m:IsDescendantOf(workspace) then
				dress(m)
			end
		end
		showWay(danger, way, dt)
		for _, f in edges do
			f.Visible = danger
			f.BackgroundColor3 = OPEN:Lerp(COLORS.en_archfiend, 0.5 + 0.5 * math.sin(os.clock() * 14))
		end
		frame.Visible = best ~= nil
		move.Visible = advice.Text == "" or not Screen.phone()
		if best then
			local most = (best:GetAttribute("MaxHealth") :: number?) or 1
			local share = math.clamp(((best:GetAttribute("Health") :: number?) or most) / most, 0, 1)
			name.Text = (best:GetAttribute("Boss") :: string?) or ""
			fill.Size = UDim2.fromScale(share, 1)
			rim.Color = COLORS[(best:GetAttribute("Monster") :: string?) or ""] or Style.GOLD
			local open = ((best:GetAttribute("ExposedUntil") :: number?) or 0) > workspace:GetServerTimeNow()
			local shell = best:GetAttribute("Shell") == true
			local phase = best:GetAttribute("CombatPhase")
			if phase == "windup" and lastPhase ~= phase then -- an ordinary blow
				HitMarker.warn(best, best:GetPivot().Position, 1, true) -- until it lands
			end
			lastPhase = phase
			fill.BackgroundColor3 = if shell then CRYSTAL elseif open then OPEN else Style.HEALTH
			if open then
				move.Text, advice.Text = "Exposed", "Strike now"
				moveUntil = os.clock() + 0.2
			elseif os.clock() > moveUntil then
				if shell then
					move.Text, advice.Text = "", tip("shell")
				elseif best:GetAttribute("Hiding") then
					move.Text, advice.Text = "", tip("mirror")
				else
					move.Text, advice.Text = "", ""
				end
			end
		end
	end)
end

return BossUi
