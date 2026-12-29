--!strict
-- What the Mage, Rogue, Ranger and Cleric's abilities look like (T-056): fire, ice, smoke, holy light, traps and
-- tracks. Cosmetic: AbilityService decides where they are and for how long, and says so through AbilityFx
-- (Shared/Net lists the events). Blows with a weapon are in client/Impact, whose dust and shaking this borrows.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Audio = require(Shared.Audio)
local Cues = require(Shared.Cues)
local Impact = require(script.Parent:WaitForChild("Impact"))
local SpellsMore = require(script.Parent:WaitForChild("SpellsMore"))
local SpellsOaths = require(script.Parent:WaitForChild("SpellsOaths"))
local Style = require(script.Parent:WaitForChild("Style"))

local Spells = {}
local S = Config.StudsPerMetre
local player = Players.LocalPlayer
local folder: Folder

local FIRE = Color3.fromRGB(255, 128, 40)
local ICE = Color3.fromRGB(120, 205, 255)
local SHARD = Color3.fromRGB(60, 140, 235)
local HOLY = Color3.fromRGB(255, 222, 130)
-- the heart of the wall, its middle and its hot faces
local TONGUES = { Color3.fromRGB(214, 74, 16), Color3.fromRGB(240, 122, 24), Color3.fromRGB(255, 190, 70) }
local SHADOW = Color3.fromRGB(120, 90, 180)
local STEEL = Color3.fromRGB(70, 70, 78)
local WHITE = Color3.new(1, 1, 1)

-- Building blocks ----------------------------------------------------------------------------------

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, clear: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	p.Size, p.CFrame, p.Color, p.Transparency = size, cf, color, clear
	p.Parent = parent
	return p
end

local function fade(p: BasePart, seconds: number, to: { [string]: any })
	to.Transparency = to.Transparency or 1
	local t =
		TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), to)
	t:Play()
	t.Completed:Once(function()
		p:Destroy()
	end)
end

local function light(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, math.min(range, 60), brightness, false
	l.Parent = parent
	return l
end

-- A ball of light that swells and is gone.
local function shell(at: Vector3, color: Color3, studs: number, seconds: number)
	local p = part(folder, Vector3.one, CFrame.new(at), color, 0.35)
	p.Shape = Enum.PartType.Ball
	local l = light(p, color, studs * 3, 4)
	TweenService:Create(l, TweenInfo.new(seconds), { Brightness = 0 }):Play()
	fade(p, seconds, { Size = Vector3.one * studs * 2 })
end

-- A flat ring of light that runs outwards over the floor.
local function wave(at: Vector3, color: Color3, studs: number, seconds: number)
	local p = part(
		folder,
		Vector3.new(0.3, 2, 2),
		CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		0.4
	)
	p.Shape = Enum.PartType.Cylinder
	fade(p, seconds, { Size = Vector3.new(0.1, studs * 2, studs * 2) })
end

type Motes = {
	color: Color3,
	rate: number,
	size: number,
	life: number,
	speed: number,
	texture: string?,
	glow: number?,
	spread: number?,
}
local function motes(p: BasePart, m: Motes): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = m.texture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(m.color)
	e.Size = NumberSequence.new(m.size, m.size * 0.3)
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Lifetime = NumberRange.new(m.life * 0.6, m.life)
	e.Speed = NumberRange.new(m.speed * 0.5, m.speed)
	e.SpreadAngle = Vector2.new(m.spread or 15, m.spread or 15)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = m.rate
	e.LightEmission = m.glow or 1
	e.Parent = p
	return e
end

-- A handful of sparks thrown out at once.
local function sparks(at: Vector3, color: Color3, count: number, speed: number, size: number)
	local p = part(folder, Vector3.one, CFrame.new(at), color, 1)
	motes(p, { color = color, rate = 0, size = size, life = 0.7, speed = speed, spread = 180 }):Emit(count)
	task.delay(1, function()
		p:Destroy()
	end)
end

local function spikes(parent: Instance, at: Vector3, studs: number, count: number)
	for i = 1, count do
		local a = (i + math.random() * 0.7) / count * 2 * math.pi
		local r = studs * math.sqrt(math.random())
		local tall = 1 + math.random() * 2.4
		local foot = at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local lean = CFrame.Angles((math.random() - 0.5) * 0.8, a, (math.random() - 0.5) * 0.8)
		local p = Instance.new("WedgePart") -- a shard
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Material = Enum.Material.Neon
		p.Size, p.CFrame = Vector3.new(0.6, 0.2, 0.8), CFrame.new(foot) * lean
		p.Color, p.Transparency = SHARD:Lerp(ICE, math.random() * 0.6), 0.2
		p.Parent = parent
		TweenService:Create(p, TweenInfo.new(0.12), {
			Size = Vector3.new(0.6, tall, 0.8),
			CFrame = CFrame.new(foot) * lean * CFrame.new(0, tall * 0.4, 0),
		}):Play()
	end
end

local function disc(parent: Instance, at: Vector3, studs: number, color: Color3, clear: number): Part
	local p = part(
		parent,
		Vector3.new(0.12, studs * 2, studs * 2),
		CFrame.new(at + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		clear
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A circle drawn on the floor in short strokes.
local function rim(parent: Instance, at: Vector3, studs: number, color: Color3)
	local n = math.clamp(math.floor(studs * 1.6), 12, 48)
	for i = 1, n do
		local a = i / n * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local on = at + out * studs + Vector3.new(0, 0.1, 0)
		part(
			parent,
			Vector3.new(2 * math.pi * studs / n * 0.7, 0.12, 0.25),
			CFrame.lookAt(on, on + out),
			color,
			0.2
		)
	end
end

-- Places -------------------------------------------------------------------------------------------

type Look = (
	parent: Folder,
	at: Vector3,
	studs: number,
	seconds: number,
	facing: Vector3,
	m: Model?
) -> ((Vector3) -> ())?
local PLACE: { [string]: Look } = {
	mag_kindle = function(parent, at)
		local p = part(parent, Vector3.one * 1.3, CFrame.new(at + Vector3.new(0, 5, 0)), FIRE, 0.1)
		p.Shape = Enum.PartType.Ball
		local l = light(p, Color3.fromRGB(255, 176, 96), 34, 2)
		motes(p, { color = FIRE, rate = 26, size = 0.9, life = 0.7, speed = 4 })
		Audio.play("mag_kindle_burn", p)
		return function()
			local t = os.clock()
			p.CFrame = CFrame.new(at + Vector3.new(0, 5 + math.sin(t * 2) * 0.35, 0))
			l.Brightness = 2 + math.noise(t * 6) * 0.7
		end
	end,
	mag_false_dawn = function(parent, at)
		local p = part(parent, Vector3.one * 5, CFrame.new(at + Vector3.new(0, 11, 0)), HOLY, 0)
		p.Shape = Enum.PartType.Ball
		light(p, Color3.fromRGB(255, 236, 190), 60, 4)
		return nil
	end,
	mag_flame_wall = function(parent, at, studs, _seconds, facing)
		local along = Vector3.new(-facing.Z, 0, facing.X)
		local n = math.max(3, math.floor(studs / 1.4))
		for i = -n, n do
			local foot = at + along * (i / n * studs)
			local p = part(
				parent,
				Vector3.new(studs / n + 0.5, 0.4, 1.6),
				CFrame.lookAt(foot, foot + facing),
				Color3.fromRGB(255, 96, 24),
				0.1
			)
			local flame = motes(p, {
				color = FIRE,
				rate = 34,
				size = 3.4,
				life = 0.8,
				speed = 12,
				texture = "rbxasset://textures/particles/fire_main.dds",
				spread = 8,
			})
			flame.Transparency = NumberSequence.new(0.05, 0.9)
			if i % 3 == 0 then
				light(p, FIRE, 22, 1.2)
			end
		end
		-- tongues of flame, close enough together that nobody sees through
		local tongues: { { p: Part, foot: Vector3, seed: number, tall: number } } = {}
		for layer = -2, 2 do
			local deep = math.abs(layer) -- tall in the middle, low and hot on both faces
			local count = n * 2 + deep * 2
			for i = 0, count do
				local wide = studs * 2 / count
				local foot = at + along * ((i / count * 2 - 1) * studs) + facing * (layer * 0.45)
				local p = part(
					parent,
					Vector3.new(wide * (1.35 - deep * 0.25), 1, 0.4),
					CFrame.lookAt(foot, foot + facing),
					TONGUES[deep + 1],
					0.05
				)
				table.insert(
					tongues,
					{ p = p, foot = foot, seed = i * 1.7 + layer * 9.3, tall = 9.6 - deep * 3 }
				)
			end
		end
		Audio.play("mag_flame_wall_burn", tongues[1].p)
		return function()
			local t = os.clock() * 3
			for _, x in tongues do
				local tall = x.tall * (0.86 + math.noise(t, x.seed) * 0.5)
				x.p.Size = Vector3.new(x.p.Size.X, tall, 0.4)
				x.p.CFrame = CFrame.lookAt(x.foot, x.foot + facing)
					* CFrame.Angles(0, 0, math.noise(x.seed, t) * 0.35)
					* CFrame.new(0, tall / 2 - 0.2, 0)
			end
		end
	end,
	mag_winters_hold = function(parent, at, studs)
		local d = disc(parent, at, studs, Color3.fromRGB(110, 180, 235), 0.45)
		d.Material = Enum.Material.SmoothPlastic
		rim(parent, at, studs, SHARD)
		spikes(parent, at, studs * 0.95, 34)
		light(d, ICE, studs * 2, 1.4)
		wave(at, ICE, studs * 1.1, 0.35)
		Audio.play("mag_winters_hold_land", d)
		Impact.quake(at, 1.2, 60)
		return nil
	end,
	rog_smoke_vial = function(parent, at, studs)
		-- solid puffs hide whoever is behind them; the haze fills the inside
		local puffs: { { p: Part, home: Vector3, turn: number } } = {}
		for i = 1, 26 do
			local a = i * 2.4
			local r = studs * math.sqrt((i - 0.5) / 26) * 0.85
			local home = at + Vector3.new(math.cos(a) * r, 1.5 + (i % 4) * 1.9, math.sin(a) * r)
			local shade = 58 + math.random(0, 26)
			local p =
				part(parent, Vector3.one, CFrame.new(home), Color3.fromRGB(shade, shade, shade + 6), 0.06)
			p.Material = Enum.Material.SmoothPlastic
			p.Shape = Enum.PartType.Ball
			local size = Vector3.one * (5.5 + math.random() * 2.5)
			TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = size }):Play()
			table.insert(puffs, { p = p, home = home, turn = math.random() * 6 })
		end
		local haze = disc(parent, at + Vector3.new(0, 3, 0), studs, WHITE, 1)
		local e = motes(haze, {
			color = Color3.fromRGB(90, 90, 98),
			rate = 60,
			size = 6,
			life = 1.6,
			speed = 2,
			texture = "rbxasset://textures/particles/smoke_main.dds",
			glow = 0,
			spread = 180,
		})
		e.Transparency = NumberSequence.new(0.35, 1)
		Audio.play("rog_smoke_vial_burst", haze)
		return function()
			local t = os.clock()
			for _, x in puffs do
				x.p.CFrame = CFrame.new(
					x.home
						+ Vector3.new(
							math.sin(t + x.turn),
							math.sin(t * 0.7 + x.turn) * 0.5,
							math.cos(t + x.turn)
						)
				)
			end
		end
	end,
	rng_black_rain = function(parent, at, studs)
		rim(parent, at, studs, Color3.fromRGB(190, 70, 60))
		Impact.quake(at, 0.8, 50)
		local nextArrow = 0
		return function()
			local now = os.clock()
			if now < nextArrow then
				return
			end
			nextArrow = now + 0.05
			local a, r = math.random() * 2 * math.pi, studs * math.sqrt(math.random())
			local foot = at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local p = part(
				parent,
				Vector3.new(0.14, 2.6, 0.14),
				CFrame.new(foot + Vector3.new(1.5, 20, 0)) * CFrame.Angles(0, 0, -0.08),
				Color3.fromRGB(140, 116, 88),
				0
			)
			p.Material = Enum.Material.Wood
			local t = TweenService:Create(
				p,
				TweenInfo.new(0.22, Enum.EasingStyle.Linear),
				{ CFrame = CFrame.new(foot + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, -0.08) }
			)
			t:Play()
			t.Completed:Once(function()
				if math.random() < 0.25 then
					Audio.play("rng_black_rain_arrow", p)
				end
				task.delay(0.8, function()
					p:Destroy()
				end)
			end)
		end
	end,
	cle_hallow = function(parent, at, studs)
		local d = disc(parent, at, studs, HOLY, 0.72)
		rim(parent, at, studs, HOLY)
		rim(parent, at, studs * 0.55, HOLY)
		light(d, HOLY, studs * 2.2, 1.8)
		local e =
			motes(d, { color = HOLY, rate = studs * 2.5, size = 0.35, life = 1.6, speed = 4, spread = 4 })
		e.EmissionDirection = Enum.NormalId.Right -- the disc lies on its side
		shell(at, HOLY, studs * 0.9, 0.35)
		wave(at, HOLY, studs * 1.2, 0.4)
		Audio.play("cle_hallow_land", d)
		Impact.quake(at, 0.9, 45)
		return nil
	end,
}

-- `at` moves along with `owner` for a place that follows its caster.
type Shown = { folder: Folder, step: ((Vector3) -> ())?, until_: number, at: Vector3, owner: Model? }
local shown: { [number]: Shown } = {}

local function clearPlace(id: number)
	local s = shown[id]
	if s then
		shown[id] = nil
		for _, d in s.folder:GetDescendants() do
			if d:IsA("BasePart") then
				TweenService:Create(d, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			elseif d:IsA("ParticleEmitter") or d:IsA("Light") then
				d.Enabled = false
			elseif d:IsA("Sound") then
				Audio.fade(d, 0.6)
			end
		end
		task.delay(0.9, function()
			s.folder:Destroy()
		end)
	end
end

local function showPlace(
	id: string,
	at: Vector3,
	metres: number,
	seconds: number,
	key: number,
	facing: Vector3,
	m: Model?
)
	local f = Instance.new("Folder")
	f.Name = id
	f.Parent = folder
	local look: Look? = PLACE[id] or SpellsMore.PLACE[id] or SpellsOaths.PLACE[id]
	local step = nil
	if look then
		step = look(f, at, metres * S, seconds, facing, m)
	else
		rim(f, at, metres * S, WHITE)
	end
	shown[key] = {
		folder = f,
		step = step,
		until_ = os.clock() + seconds + 1,
		at = at,
		owner = if SpellsOaths.FOLLOWS[id] then m else nil,
	}
end

-- Move a place to the floor its caster stands on.
local function follow(s: Shown, owner: Model)
	local root = owner:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local floor = Impact.floorAt(root.Position, { owner, folder })
	local at = if floor then floor.Position else root.Position - Vector3.new(0, 2.8, 0)
	local way = at - s.at
	if way.Magnitude > 0.01 then
		s.at = at
		for _, d in s.folder:GetChildren() do
			if d:IsA("BasePart") then
				d.CFrame += way
			end
		end
	end
end

-- Traps --------------------------------------------------------------------------------------------

local function sameSide(m: Model?): boolean
	local owner = m and Players:GetPlayerFromCharacter(m)
	if owner == nil then
		return false
	end
	local party = owner:GetAttribute("Party")
	return owner == player or (party ~= nil and party == player:GetAttribute("Party"))
end

local function showTrap(m: Model?, at: Vector3, key: number)
	local f = Instance.new("Folder")
	f.Name = "Trap"
	f.Parent = folder
	local clear = if sameSide(m) then 0 else 0.7 -- to be found by whoever watches their feet
	for i = 1, 14 do
		local a = i / 14 * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local on = at + out * 1.5 + Vector3.new(0, 0.12, 0)
		local seg = part(f, Vector3.new(0.75, 0.2, 0.25), CFrame.lookAt(on, on + out), STEEL, clear)
		seg.Material = Enum.Material.Metal
		local tooth = part(
			f,
			Vector3.new(0.16, 0.7, 0.16),
			CFrame.lookAt(on, on + out) * CFrame.Angles(math.rad(-60), 0, 0) * CFrame.new(0, 0.35, 0),
			STEEL,
			clear
		)
		tooth.Name = "Tooth"
		tooth.Material = Enum.Material.Metal
	end
	shown[key] = { folder = f, step = nil, until_ = math.huge, at = at, owner = nil }
end

local function springTrap(key: number)
	local s = shown[key]
	if not s then
		return
	end
	s.until_ = os.clock() + 2
	local any: BasePart? = nil
	for _, d in s.folder:GetChildren() do
		if d:IsA("BasePart") then
			any = any or d
			d.Transparency = 0
			if d.Name == "Tooth" then
				local up = d.CFrame * CFrame.Angles(math.rad(75), 0, 0) * CFrame.new(0, 0.4, 0)
				TweenService
					:Create(d, TweenInfo.new(0.06), { CFrame = up, Size = Vector3.new(0.2, 1.5, 0.2) })
					:Play()
			end
		end
	end
	if any then
		Audio.play("rng_snare_sprung", any)
		Impact.dust(any.Position, Color3.fromRGB(150, 140, 130), 10, 12)
		Impact.quake(any.Position, 0.8, 30)
	end
end

-- Moments ------------------------------------------------------------------------------------------

-- A missile landed, or an announced blow came down.
local BURST: { [string]: (Vector3) -> () } = {
	mag_kindle = function(at)
		local up = at + Vector3.new(0, 3, 0)
		shell(up, FIRE, 4 * S, 0.35)
		wave(at, FIRE, 4.5 * S, 0.4)
		sparks(up, FIRE, 60, 40, 1)
		Impact.quake(at, 1.5, 55)
	end,
	mag_firebolt = function(at)
		shell(at, FIRE, 5, 0.25)
		sparks(at, FIRE, 30, 26, 0.8)
		Impact.quake(at, 0.6, 30)
	end,
	mag_frost_lance = function(at)
		shell(at, ICE, 4, 0.25)
		sparks(at, ICE, 24, 20, 0.5)
		local f = Instance.new("Folder")
		f.Parent = folder
		spikes(f, at - Vector3.new(0, 2.9, 0), 2.6, 11)
		task.delay(1.1, function()
			f:Destroy()
		end)
		Impact.quake(at, 0.5, 30)
	end,
	rng_pinning_shot = function(at)
		Impact.dust(at, Color3.fromRGB(150, 140, 130), 8, 14)
		Impact.quake(at, 0.8, 30)
	end,
	cle_binding_chain = function(at)
		shell(at, HOLY, 4, 0.3)
	end,
	cle_judgement = function(at)
		shell(at, HOLY, 2.6 * S, 0.3)
		wave(at, HOLY, 4 * S, 0.45)
		sparks(at + Vector3.new(0, 1, 0), HOLY, 40, 34, 0.8)
		Impact.rubble(at, { folder }, 2.2 * S, 12, 1.7)
		Impact.dust(at, Color3.fromRGB(170, 160, 150), 24, 26)
		Impact.quake(at, 1.8, 65)
	end,
}

-- The mark on the floor, and the hammer that comes down on it.
local function announce(at: Vector3, metres: number, seconds: number)
	local f = Instance.new("Folder")
	f.Name = "Mark"
	f.Parent = folder
	rim(f, at, metres * S, HOLY)
	local d = disc(f, at, 0.5, HOLY, 0.55)
	TweenService:Create(d, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
		Size = Vector3.new(0.12, metres * 2 * S, metres * 2 * S),
	}):Play()
	light(d, HOLY, 24, 2)
	local up = CFrame.new(at + Vector3.new(0, 24, 0))
	local head = part(f, Vector3.new(6.5, 4, 4), up, HOLY, 1)
	local haft = part(f, Vector3.new(0.9, 11, 0.9), up * CFrame.new(0, 7, 0), HOLY, 1)
	for _, p in { head, haft } do
		TweenService:Create(p, TweenInfo.new(seconds * 0.6), { Transparency = 0.15 }):Play()
	end
	local drop = math.min(0.16, seconds)
	task.delay(seconds - drop, function()
		local down = Vector3.new(0, -22, 0)
		for _, p in { head, haft } do
			TweenService:Create(p, TweenInfo.new(drop, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = p.CFrame + down,
			}):Play()
		end
	end)
	task.delay(seconds + 0.25, function()
		for _, p in f:GetChildren() do
			if p:IsA("BasePart") then
				fade(p, 0.35, {})
			end
		end
		task.wait(0.5)
		f:Destroy()
	end)
end

-- A chain of light between two people, for as long as the pull takes.
local function beam(a: BasePart, b: BasePart)
	local links: { Part } = {}
	for _ = 1, 9 do
		local p = part(folder, Vector3.new(0.5, 0.5, 1.4), a.CFrame, HOLY, 0.1)
		table.insert(links, p)
	end
	light(links[5], HOLY, 18, 2)
	sparks(b.Position, HOLY, 24, 14, 0.6)
	local start = os.clock()
	local run: RBXScriptConnection
	run = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > 0.8 or not (a.Parent and b.Parent) then
			run:Disconnect()
			for _, p in links do
				p:Destroy()
			end
			return
		end
		local from, to = a.Position + Vector3.new(0, 0.6, 0), b.Position + Vector3.new(0, 0.4, 0)
		for i, p in links do
			local at = from:Lerp(to, (i - 0.5) / #links)
			if (to - from).Magnitude > 0.1 then
				p.CFrame = CFrame.lookAt(at, to) * CFrame.Angles(0, 0, (i % 2) * math.rad(90))
			end
			p.Transparency = 0.1 + math.max(0, t - 0.5) * 3
		end
	end)
end

-- The moment an ability goes off, where the caster stands.
local RELEASE: { [string]: (Model, BasePart, Vector3) -> () } = {
	mag_kindle = function(_, root)
		Audio.play("mag_kindle", root)
	end,
	mag_firebolt = function(_, root)
		Audio.play("mag_firebolt", root)
		sparks(root.Position + root.CFrame.LookVector * 2.5, FIRE, 14, 14, 0.6)
	end,
	mag_flame_wall = function(_, root)
		Audio.play("mag_flame_wall", root)
	end,
	mag_frost_lance = function(_, root)
		Audio.play("mag_frost_lance", root)
		sparks(root.Position + root.CFrame.LookVector * 2.5, ICE, 14, 14, 0.4)
	end,
	mag_winters_hold = function(_, root)
		Audio.play("mag_winters_hold", root)
	end,
	rog_slip = function(m, root)
		Audio.play("rog_slip", root)
		-- shadows of themselves along the way
		for i = 0, 5 do
			task.delay(i * 0.05, function()
				for _, name in { "UpperTorso", "LowerTorso", "Head", "LeftUpperLeg", "RightUpperLeg" } do
					local from = m:FindFirstChild(name)
					if from and from:IsA("BasePart") then
						fade(part(folder, from.Size * 1.02, from.CFrame, SHADOW, 0.45), 0.35, {})
					end
				end
			end)
		end
	end,
	rog_ambush = function(_, root)
		Audio.play("rog_ambush", root)
	end,
	rog_smoke_vial = function(_, root)
		Audio.play("rog_smoke_vial", root)
	end,
	rog_nightfall = function(_, root)
		Audio.play("rog_nightfall", root)
		local p = part(folder, Vector3.one * 3, root.CFrame, Color3.fromRGB(12, 8, 24), 0.15)
		p.Material = Enum.Material.SmoothPlastic
		p.Shape = Enum.PartType.Ball
		fade(p, 0.6, { Size = Vector3.one * 40 * S * 0.6 })
	end,
	rng_read_signs = function(_, root)
		Audio.play("rng_read_signs", root)
	end,
	rng_snare = function(_, root)
		Audio.play("rng_snare", root)
	end,
	rng_break_away = function(_, root)
		Audio.play("rng_break_away", root)
		Impact.dust(root.Position - Vector3.new(0, 2.6, 0), Color3.fromRGB(150, 140, 130), 12, 14)
		Impact.quake(root.Position, 0.5, 25)
	end,
	rng_pinning_shot = function(_, root)
		Audio.play("rng_pinning_shot", root)
		Impact.quake(root.Position, 0.35, 15)
	end,
	rng_black_rain = function(_, root)
		Audio.play("rng_black_rain", root)
	end,
	cle_hallow = function(_, root)
		Audio.play("cle_hallow", root)
	end,
	cle_rebuke = function(_, root, look)
		Audio.play("cle_rebuke", root)
		-- a curved front of light that runs outwards, with a fainter one behind it
		local from = CFrame.lookAt(root.Position, root.Position + look)
		for ring = 0, 1 do
			for i = -5, 5 do
				local turn = from * CFrame.Angles(0, math.rad(i * 11), 0)
				local near, far = 2.5 - ring, (5 - ring * 1.2) * S
				local tall = 7 - math.abs(i) * 0.5
				local p = part(
					folder,
					Vector3.new(near * 0.25, tall * 0.6, 0.3),
					turn * CFrame.new(0, 0, -near),
					HOLY,
					0.3 + ring * 0.3
				)
				fade(p, 0.38, {
					Size = Vector3.new(far * 0.2, tall, 0.2),
					CFrame = turn * CFrame.new(0, 0, -far),
				})
			end
		end
		local flash = part(folder, Vector3.one, root.CFrame, HOLY, 1)
		TweenService:Create(light(flash, HOLY, 40, 4), TweenInfo.new(0.4), { Brightness = 0 }):Play()
		task.delay(0.5, function()
			flash:Destroy()
		end)
		Impact.quake(root.Position + look * 6, 1, 40)
	end,
	cle_lifeline = function(_, root)
		Audio.play("cle_lifeline", root)
		sparks(root.Position, HOLY, 26, 10, 0.6)
	end,
	cle_judgement = function(_, root)
		Audio.play("cle_judgement", root)
	end,
	cle_last_light = function(_, root)
		Audio.play("cle_last_light", root)
		shell(root.Position, HOLY, 10 * S, 0.7)
		wave(root.Position - Vector3.new(0, 2.8, 0), HOLY, 10 * S, 0.7)
		sparks(root.Position, HOLY, 60, 30, 0.9)
		Impact.quake(root.Position, 1.2, 70)
	end,
	cle_great_bell = function(_, root)
		Audio.play("cle_great_bell", root)
		for i = 0, 2 do
			task.delay(i * 0.1, function()
				wave(root.Position - Vector3.new(0, 2.8, 0), HOLY, 8 * S, 0.5)
			end)
		end
		shell(root.Position, HOLY, 5 * S, 0.4)
		Impact.quake(root.Position, 2.2, 90)
	end,
}

-- An ability event (AbilityFx). True if this shows it, so nobody else needs to.
function Spells.event(m: Model?, id: string, kind: string, ...: any): boolean
	if SpellsOaths.event(m, id, kind, ...) or SpellsMore.event(m, id, kind, ...) then
		return true
	end
	local a, b, c, d, e = ...
	if kind == "zone" then
		showPlace(id, a, b, c, d, e, m)
		return true
	elseif kind == "zone_end" or kind == "trap_end" then
		clearPlace(a)
		return true
	elseif kind == "trap" then
		showTrap(m, a, b)
		return true
	elseif kind == "sprung" then
		springTrap(a)
		return true
	elseif kind == "mark" then
		announce(a, b, c)
		return true
	elseif kind == "burst" then
		local burst = BURST[id]
		local p = part(folder, Vector3.one, CFrame.new(a), WHITE, 1)
		task.delay(5, function()
			p:Destroy()
		end)
		if id == "mag_kindle" or id == "mag_firebolt" then
			Audio.play(if id == "mag_kindle" then "mag_kindle_burst" else "mag_firebolt_hit", p)
		elseif id == "cle_judgement" then
			Audio.play("cle_judgement_land", p)
		else
			Audio.play(if Cues.cues[id .. "_hit"] then id .. "_hit" else "missile_hit", p)
		end
		if burst then
			burst(a)
		end
		return true
	elseif kind == "beam" then
		local from = m and m:FindFirstChild("HumanoidRootPart")
		local to = a and a:FindFirstChild("HumanoidRootPart")
		if from and to then
			beam(from :: BasePart, to :: BasePart)
		end
		return true
	elseif kind == "release" and RELEASE[id] then
		local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if m and root then
			RELEASE[id](m, root, root.CFrame.LookVector)
		end
		return true
	end
	return false
end

-- Read the Signs: a print on the floor for every few steps somebody took.
local function showTracks(list: { any }, seconds: number, oldest: number)
	local f = Instance.new("Folder")
	f.Name = "Tracks"
	f.Parent = folder
	-- prints lie on the floor, not on whoever stands there now
	local bodies: { Instance } = { folder }
	for _, m in workspace:GetChildren() do
		if m:IsA("Model") and (m:GetAttribute("Monster") or m:FindFirstChildOfClass("Humanoid")) then
			table.insert(bodies, m)
		end
	end
	for i, t in list do
		local at: Vector3, age: number, person: boolean, hurt: boolean = t[1], t[2], t[3], t[4]
		local floor = Impact.floorAt(at, bodies)
		if floor then
			local color = if hurt
				then Color3.fromRGB(230, 20, 20)
				elseif person then Color3.fromRGB(30, 110, 255)
				else Color3.fromRGB(40, 170, 30)
			local p = part(
				f,
				Vector3.new(0.08, 0.6, 1.1),
				CFrame.new(floor.Position + Vector3.new((i % 2 - 0.5) * 0.7, 0.05, 0))
					* CFrame.Angles(0, 0, math.rad(90)),
				color,
				1
			)
			TweenService
				:Create(p, TweenInfo.new(0.4), { Transparency = 0.1 + 0.75 * math.clamp(age / oldest, 0, 1) })
				:Play()
		end
	end
	task.delay(seconds, function()
		for _, p in f:GetChildren() do
			if p:IsA("BasePart") then
				fade(p, 0.8, {})
			end
		end
		task.wait(1)
		f:Destroy()
	end)
end

-- What clings to a body ----------------------------------------------------------------------------

local function on(m: Model, name: string, want: boolean, make: (BasePart) -> Instance)
	local root = m:FindFirstChild("UpperTorso") or m:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local have = root:FindFirstChild(name)
	if want and not have then
		local inst = make(root)
		inst.Name = name
		inst.Parent = root
	elseif not want and have then
		have:Destroy()
	end
end

local function makeBurn(root: BasePart): Instance
	local e = motes(root, {
		color = FIRE,
		rate = 50,
		size = 3,
		life = 0.6,
		speed = 7,
		texture = "rbxasset://textures/particles/fire_main.dds",
	})
	-- a parent of its own, so the glow goes out with the flames
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(0, -0.8, 0)
	e.Parent = a
	light(a, FIRE, 14, 2.5)
	a.Parent = root
	return a
end
local function makeRoot(root: BasePart): Instance
	return motes(root, { color = ICE, rate = 22, size = 0.7, life = 0.5, speed = 1.5, spread = 180 })
end
-- A glow over someone a Ward or Standfast shields, until it is used up. Walls hide it.
local function makeShield(root: BasePart): Instance
	local h = Instance.new("Highlight")
	h.Adornee = root.Parent
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.FillColor, h.FillTransparency = ICE, 0.7
	h.OutlineColor, h.OutlineTransparency = ICE, 0.1
	return h
end
local function makeUndying(root: BasePart): Instance
	local a = Instance.new("Attachment")
	light(a, HOLY, 16, 2)
	local h = Instance.new("ParticleEmitter")
	h.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	h.Color = ColorSequence.new(HOLY)
	h.Size = NumberSequence.new(0.6, 0.1)
	h.Rate = 30
	h.Lifetime = NumberRange.new(0.6, 1)
	h.Speed = NumberRange.new(2, 5)
	h.SpreadAngle = Vector2.new(180, 180)
	h.LightEmission = 1
	h.Parent = a
	a.Parent = root
	return a
end

local function cling(m: Model)
	on(m, "BurnFx", m:GetAttribute("Burning") == true, makeBurn)
	on(m, "RootFx", m:GetAttribute("Rooted") == true, makeRoot)
	on(m, "ShieldFx", m:GetAttribute("Shield") ~= nil and not m:GetAttribute("Faded"), makeShield)
	on(m, "UndyingFx", m:GetAttribute("Undying") == true, makeUndying)
end

-- Someone hidden is a shimmer to their enemies, and half there to their own side.
local faded: { [Model]: boolean } = {}
local function veil(m: Model, clear: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			local part_ = d :: any
			part_.LocalTransparencyModifier = if clear > 0
				then math.max(clear, if m == player.Character then part_.LocalTransparencyModifier else 0)
				else 0
		end
	end
end

function Spells.start()
	folder = Instance.new("Folder")
	folder.Name = "SpellFx"
	folder.Parent = workspace
	local blocks = {
		folder = folder,
		part = part,
		fade = fade,
		light = light,
		shell = shell,
		wave = wave,
		motes = motes,
		sparks = sparks,
		spikes = spikes,
		disc = disc,
		rim = rim,
		smoke = PLACE.rog_smoke_vial,
	}
	SpellsMore.start(blocks)
	SpellsOaths.start(blocks)
	Net.get("Tracks").OnClientEvent:Connect(showTracks)

	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterHidden"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	local hidden = Instance.new("TextLabel")
	hidden.BackgroundTransparency = 1
	hidden.AnchorPoint = Vector2.new(0.5, 1)
	hidden.Position = UDim2.new(0.5, 0, 1, -136)
	hidden.Size = UDim2.fromOffset(260, 24)
	hidden.Font = Style.FONT
	hidden.TextSize = 18
	hidden.TextColor3 = Color3.fromRGB(196, 170, 255)
	hidden.TextStrokeTransparency = 0.5
	hidden.Text = "Hidden"
	hidden.Visible = false
	hidden.Parent = gui

	local nextLook = 0
	RunService:BindToRenderStep("LewterSpells", Enum.RenderPriority.Camera.Value + 4, function()
		local now = os.clock()
		for key, s in shown do
			if now >= s.until_ then
				clearPlace(key) -- its end never arrived
			else
				if s.owner then
					follow(s, s.owner)
				end
				if s.step then
					s.step(s.at)
				end
			end
		end
		for _, p in Players:GetPlayers() do
			local m = p.Character
			if m and m:GetAttribute("Faded") then
				faded[m] = true
				veil(m, if sameSide(m) then 0.55 else 0.94)
			elseif m and faded[m] then
				faded[m] = nil
				veil(m, 0)
			end
		end
		if now >= nextLook then
			nextLook = now + 0.15
			for _, p in Players:GetPlayers() do
				if p.Character then
					cling(p.Character)
				end
			end
			for _, m in workspace:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("Monster") then
					cling(m)
				end
			end
			local me = player.Character
			hidden.Visible = me ~= nil and me:GetAttribute("Faded") == true
		end
	end)
end

return Spells
