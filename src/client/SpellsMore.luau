--!strict
-- What the abilities players choose as they level look like, and what talents add to any of them: second blows, ground
-- that stays broken, domes and walls that stop arrows, lightning, copies (T-058). Cosmetic, like client/Spells, which
-- asks here first and lends its building blocks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Sounds = require(Shared.Sounds)
local Impact = require(script.Parent:WaitForChild("Impact"))

local SpellsMore = {}
local S = Config.StudsPerMetre
local kit: any = nil -- client/Spells' building blocks
local folder: Folder

local FIRE = Color3.fromRGB(255, 128, 40)
local ICE = Color3.fromRGB(120, 205, 255)
local HOLY = Color3.fromRGB(255, 222, 130)
local VIOLET = Color3.fromRGB(168, 112, 255)
local BOLT = Color3.fromRGB(190, 215, 255)
local EARTH = Color3.fromRGB(150, 136, 118)
local EMBER = Color3.fromRGB(255, 176, 84)
local STEEL = Color3.fromRGB(196, 206, 222)
local ROPE = Color3.fromRGB(176, 136, 88)
local WHITE = Color3.new(1, 1, 1)

local COLORS: { [string]: Color3 } = {
	mag_firebolt = FIRE,
	mag_kindle = FIRE,
	fire_spread = FIRE,
	rng_powder = FIRE,
	mag_winters_hold = ICE,
	mag_frost_lance = ICE,
	mag_undertow = VIOLET,
	mag_blink = VIOLET,
	mag_ward = BOLT,
	mag_chain_lightning = BOLT,
}
local BY_CLASS: { [string]: Color3 } = { war = EMBER, mag = BOLT, rog = VIOLET, rng = ROPE, cle = HOLY }

local function colorOf(id: string): Color3
	return COLORS[id] or BY_CLASS[string.sub(id, 1, 3)] or WHITE
end

local function sound(s: any, at: Instance, speed: number, volume: number)
	local x = Instance.new("Sound")
	x.SoundId, x.Volume = s.id, volume
	x.PlaybackSpeed = speed * (0.96 + math.random() * 0.08)
	x.RollOffMinDistance, x.RollOffMaxDistance = 8, 110
	x.Parent = at
	x:Play()
	task.delay(4, function()
		x:Destroy()
	end)
end

-- A place to hear something from.
local function hear(at: Vector3): BasePart
	local p = kit.part(folder, Vector3.one, CFrame.new(at), WHITE, 1)
	task.delay(4.5, function()
		p:Destroy()
	end)
	return p
end

-- Lines --------------------------------------------------------------------------------------------

-- A jagged bolt between two points.
local function bolt(from: Vector3, to: Vector3)
	local n = math.clamp(math.floor((to - from).Magnitude / 2.5), 3, 14)
	local last = from
	for i = 1, n do
		local at = from:Lerp(to, i / n)
		if i < n then
			at += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.2
		end
		local long = (at - last).Magnitude
		if long > 0.05 then
			local cf = CFrame.lookAt(last:Lerp(at, 0.5), at)
			kit.fade(kit.part(folder, Vector3.new(0.22, 0.22, long), cf, WHITE, 0), 0.28, {})
			kit.fade(kit.part(folder, Vector3.new(0.6, 0.6, long), cf, BOLT, 0.5), 0.4, {})
		end
		last = at
	end
	kit.sparks(to, BOLT, 18, 20, 0.5)
	local flash = kit.part(folder, Vector3.one, CFrame.new(to), BOLT, 1)
	TweenService:Create(kit.light(flash, BOLT, 26, 5), TweenInfo.new(0.3), { Brightness = 0 }):Play()
	sound(Sounds.parry, hear(to), 1.9, 0.7)
	task.delay(0.4, function()
		flash:Destroy()
	end)
end

-- Links from a body to a point that stays put, for as long as the haul takes.
local function tether(root: BasePart, to: Vector3, color: Color3, thick: number, seconds: number)
	local links: { BasePart } = {}
	for _ = 1, 12 do
		local p = kit.part(folder, Vector3.new(thick, thick, 1), root.CFrame, color, 0)
		p.Material = Enum.Material.SmoothPlastic
		table.insert(links, p)
	end
	local start = os.clock()
	local run: RBXScriptConnection
	run = RunService.RenderStepped:Connect(function()
		if os.clock() - start > seconds or not root.Parent then
			run:Disconnect()
			for _, p in links do
				p:Destroy()
			end
			return
		end
		local from = root.Position + Vector3.new(0, 0.6, 0)
		local gap = (to - from).Magnitude
		for i, p in links do
			if gap > 0.5 then
				p.Size = Vector3.new(thick, thick, gap / #links * 0.8)
				p.CFrame = CFrame.lookAt(from:Lerp(to, (i - 0.5) / #links), to)
			end
		end
	end)
end

-- Something thrown in an arc that lands on the spot.
local function lob(from: Vector3, to: Vector3, color: Color3)
	local p = kit.part(folder, Vector3.new(0.3, 0.3, 1.4), CFrame.new(from), color, 0)
	kit.light(p, color, 10, 1.5)
	local start, seconds = os.clock(), math.clamp((to - from).Magnitude / 160, 0.08, 0.3)
	local run: RBXScriptConnection
	run = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - start) / seconds
		if t >= 1 then
			run:Disconnect()
			p:Destroy()
			return
		end
		local at = from:Lerp(to, t) + Vector3.new(0, 4 * t * (1 - t) * 3, 0)
		p.CFrame = CFrame.lookAt(at, to + Vector3.new(0, 0.01, 0))
	end)
end

-- Places -------------------------------------------------------------------------------------------

local function broken(parent: Folder, at: Vector3, studs: number)
	Impact.rubble(at, { folder }, studs * 0.6, 14, 1.6)
	local d = kit.disc(parent, at, studs, Color3.fromRGB(74, 62, 54), 0.45)
	d.Material = Enum.Material.Slate
	kit.rim(parent, at, studs, EMBER)
	return nil
end

local function frost(parent: Folder, at: Vector3, studs: number)
	local d = kit.disc(parent, at, studs, Color3.fromRGB(150, 210, 245), 0.4)
	d.Material = Enum.Material.SmoothPlastic
	kit.rim(parent, at, studs, ICE)
	kit.spikes(parent, at, studs * 0.9, 12)
	return nil
end

local function flames(parent: Folder, at: Vector3, studs: number)
	local d = kit.disc(parent, at, studs, Color3.fromRGB(150, 44, 14), 0.35)
	kit.rim(parent, at, studs, FIRE)
	kit.light(d, FIRE, studs * 2.5, 1.6)
	for i = 1, 5 do
		local a = i / 5 * 2 * math.pi
		local foot = at + Vector3.new(math.cos(a), 0, math.sin(a)) * studs * 0.55
		local p = kit.part(parent, Vector3.new(studs * 0.5, 0.2, studs * 0.5), CFrame.new(foot), FIRE, 1)
		kit.motes(p, {
			color = FIRE,
			rate = 16,
			size = 2.4,
			life = 0.7,
			speed = 6,
			texture = "rbxasset://textures/particles/fire_main.dds",
		})
	end
	return nil
end

-- Smoke needs no more than this from the ability that left it.
local function smoke(...: any)
	return kit.smoke(...)
end

SpellsMore.PLACE = {
	war_leap = broken,
	war_groundbreaker = broken,
	mag_frost_lance = frost,
	mag_firebolt = flames,
	rng_break_away = smoke,
	rng_powder = smoke,
	mag_undertow = function(parent: Folder, at: Vector3, studs: number)
		local d = kit.disc(parent, at, studs, VIOLET, 0.7)
		kit.rim(parent, at, studs, VIOLET)
		kit.light(d, VIOLET, studs * 2, 1.2)
		return nil
	end,
	-- a dome that arrows break on: seen through, but clearly there
	mag_ward = function(parent: Folder, at: Vector3, studs: number)
		local p = kit.part(parent, Vector3.one, CFrame.new(at), BOLT, 0.25)
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.ForceField
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = Vector3.one * studs * 2 })
			:Play()
		kit.rim(parent, at, studs, BOLT)
		kit.light(p, BOLT, studs * 2, 1)
		kit.wave(at, BOLT, studs * 1.1, 0.4)
		sound(Sounds.parry, p, 0.8, 0.8)
		return nil
	end,
	cle_light_wall = function(parent: Folder, at: Vector3, studs: number, _seconds: number, facing: Vector3)
		local along = Vector3.new(-facing.Z, 0, facing.X)
		local n = math.max(4, math.floor(studs / 1.5))
		for i = -n, n do
			local foot = at + along * (i / n * studs)
			local tall = 9 - math.abs(i / n) * 2
			local p = kit.part(
				parent,
				Vector3.new(studs / n * 0.82, 0.4, 0.35),
				CFrame.lookAt(foot, foot + facing),
				HOLY,
				0.55
			)
			TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Back), {
				Size = Vector3.new(p.Size.X, tall, 0.35),
				CFrame = p.CFrame * CFrame.new(0, tall / 2, 0),
			}):Play()
			if i % 3 == 0 then
				kit.light(p, HOLY, 16, 1)
			end
		end
		sound(Sounds.liftBell, hear(at), 1.4, 0.6)
		return nil
	end,
	cle_judgement = function(parent: Folder, at: Vector3, studs: number)
		local d = kit.disc(parent, at, studs, HOLY, 0.6)
		kit.rim(parent, at, studs, HOLY)
		kit.light(d, HOLY, studs * 3, 1.6)
		return nil
	end,
	rog_caltrops = function(parent: Folder, at: Vector3, studs: number)
		local n = math.floor(studs * studs * 0.35)
		for i = 1, math.clamp(n, 14, 60) do
			local a, r = i * 2.4, studs * math.sqrt(i / math.clamp(n, 14, 60))
			local foot = at + Vector3.new(math.cos(a) * r, 0.25, math.sin(a) * r)
			for turn = 0, 1 do
				local p = kit.part(
					parent,
					Vector3.new(0.12, 0.7, 0.12),
					CFrame.new(foot)
						* CFrame.Angles(math.rad(40), a + turn * math.rad(120), math.rad(turn * 70)),
					Color3.fromRGB(150, 156, 172),
					0
				)
				p.Material = Enum.Material.Metal
			end
		end
		sound(Sounds.lock, hear(at), 1.5, 0.7)
		return nil
	end,
	rng_flare_arrow = function(parent: Folder, at: Vector3)
		local p = kit.part(parent, Vector3.one * 0.9, CFrame.new(at + Vector3.new(0, 0.8, 0)), FIRE, 0)
		p.Shape = Enum.PartType.Ball
		local l = kit.light(p, Color3.fromRGB(255, 150, 90), 52, 2.6)
		kit.motes(p, {
			color = Color3.fromRGB(255, 120, 70),
			rate = 40,
			size = 0.7,
			life = 1.1,
			speed = 11,
			spread = 24,
		})
		sound(Sounds.fire, p, 1.6, 0.8)
		return function()
			l.Brightness = 2.6 + math.noise(os.clock() * 9) * 1.1
		end
	end,
} :: { [string]: any }

-- Moments ------------------------------------------------------------------------------------------

-- A blow is about to land here: a ring everyone can step out of.
local function warning(id: string, at: Vector3, metres: number, seconds: number)
	local color = colorOf(id)
	local f = Instance.new("Folder")
	f.Name = "Warning"
	f.Parent = folder
	kit.rim(f, at, metres * S, color)
	local d = kit.disc(f, at, 0.5, color, 0.7)
	TweenService:Create(d, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
		Size = Vector3.new(0.12, metres * 2 * S, metres * 2 * S),
	}):Play()
	task.delay(seconds, function()
		f:Destroy()
	end)
end

local function pulse(id: string, at: Vector3, metres: number)
	local color, studs = colorOf(id), metres * S
	kit.wave(at, color, studs * 1.1, 0.4)
	kit.sparks(at + Vector3.new(0, 1, 0), color, 28, studs * 2.4, 0.7)
	local fiery = color == FIRE
	if fiery then
		kit.shell(at + Vector3.new(0, 1.5, 0), FIRE, studs * 0.7, 0.3)
	end
	if string.sub(id, 1, 3) == "war" or fiery or id == "low_shove" then
		Impact.dust(at, EARTH, 18, 22)
		Impact.quake(at, math.clamp(metres * 0.35, 0.8, 2), 50)
	end
	if id == "war_groundbreaker" or id == "war_crush" or id == "war_leap" then
		Impact.rubble(at, { folder }, studs * 0.7, 12, 1.8)
	end
	local from = hear(at)
	if string.sub(id, 1, 3) == "cle" then
		sound(Sounds.liftBell, from, 0.8, 0.8)
	elseif color == ICE then
		sound(Sounds.parry, from, 0.6, 0.9)
	else
		sound(Sounds.door, from, 0.6, 1.1)
		sound(if fiery then Sounds.fire else Sounds.block, from, if fiery then 0.9 else 0.45, 1)
	end
end

-- Copies of the caster that run off in different directions.
local function copies(m: Model, count: number, seconds: number)
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = m:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	local was = m.Archivable
	m.Archivable = true
	local run = m:FindFirstChild("Animate") and (m :: any).Animate:FindFirstChild("run")
	local anim = run and run:FindFirstChildOfClass("Animation")
	local speed = ((m:GetAttribute("BaseSpeed") :: number?) or 10) * 1.3
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	ray.FilterDescendantsInstances = { m, folder }
	for i = 1, count do
		local twin = m:Clone()
		twin.Name = "Copy"
		for _, d in twin:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				d.LocalTransparencyModifier = 0
			elseif d:IsA("Decal") then
				d.LocalTransparencyModifier = 0
			end
		end
		local tRoot = twin:FindFirstChild("HumanoidRootPart") :: BasePart
		tRoot.Anchored = true
		local dir = CFrame.Angles(0, (i / count) * 2 * math.pi + 0.5, 0) * root.CFrame.LookVector
		dir = Vector3.new(dir.X, 0, dir.Z).Unit
		twin.Parent = folder
		local tHum = twin:FindFirstChildOfClass("Humanoid")
		local animator = tHum and tHum:FindFirstChildOfClass("Animator")
		if anim and animator then
			local track = animator:LoadAnimation(anim)
			track.Looped = true
			track:Play()
		end
		local at, start = root.Position, os.clock()
		local step: RBXScriptConnection
		step = RunService.RenderStepped:Connect(function(dt)
			if os.clock() - start > seconds or not twin.Parent then
				step:Disconnect()
				kit.sparks(at, VIOLET, 24, 14, 0.6)
				twin:Destroy()
				return
			end
			if workspace:Raycast(at, dir * 3, ray) then
				dir = CFrame.Angles(0, math.rad(100 + math.random() * 60), 0) * dir -- turn at a wall
			else
				at += dir * speed * dt
			end
			tRoot.CFrame = CFrame.lookAt(at, at + dir)
		end)
	end
	m.Archivable = was
end

-- Steps where nobody walks.
local function clatter(at: Vector3, seconds: number)
	local p = kit.part(folder, Vector3.one * 0.5, CFrame.new(at + Vector3.new(0, 0.4, 0)), STEEL, 0)
	p.Material = Enum.Material.Metal
	task.spawn(function()
		local ends = os.clock() + seconds
		while os.clock() < ends do
			local s = Sounds.footsteps[math.random(#Sounds.footsteps)]
			sound({ id = s }, p, 1, 0.9)
			if math.random() < 0.3 then
				sound(Sounds.door, p, 1.4, 0.3)
			end
			task.wait(0.3)
		end
		p:Destroy()
	end)
end

-- The Long Hunt: outlines through walls that go out as soon as they are no longer seen.
local spotted: { [Model]: { h: Highlight, until_: number } } = {}
local function spot(models: { Model })
	for _, m in models do
		local s = spotted[m]
		if s then
			s.until_ = os.clock() + 0.45
		elseif m.Parent then
			local h = Instance.new("Highlight")
			h.FillColor, h.OutlineColor = Color3.fromRGB(255, 80, 60), Color3.fromRGB(255, 190, 150)
			h.FillTransparency, h.DepthMode = 0.7, Enum.HighlightDepthMode.AlwaysOnTop
			h.Adornee = m
			h.Parent = folder
			spotted[m] = { h = h, until_ = os.clock() + 0.45 }
		end
	end
end

-- The moment one goes off. `at`: where it was aimed, if anywhere.
local RELEASE: { [string]: (Model, BasePart, Vector3?) -> () } = {
	war_brace = function(_, root)
		sound(Sounds.door, root, 0.7, 1.2)
		Impact.quake(root.Position, 0.9, 40)
	end,
	war_hook = function(_, root)
		sound(Sounds.swingHeavy, root, 1.1, 0.9)
		sound(Sounds.liftChains, root, 1.5, 0.6)
	end,
	war_leap = function(_, root)
		sound(Sounds.swingHeavy, root, 0.75, 1)
		Impact.dust(root.Position - Vector3.new(0, 2.6, 0), EARTH, 14, 14)
	end,
	mag_blink = function(_, root)
		local from = root.Position
		sound(Sounds.parry, root, 1.7, 0.6)
		kit.shell(from, VIOLET, 3.5, 0.3)
		task.delay(0.16, function()
			if root.Parent then
				kit.shell(root.Position, VIOLET, 3.5, 0.3)
				kit.sparks(root.Position, VIOLET, 30, 18, 0.6)
			end
		end)
	end,
	mag_undertow = function(_, root, at)
		sound(Sounds.door, root, 0.5, 0.8)
		if at then
			-- rings that close in on the middle
			for i = 0, 2 do
				task.delay(i * 0.09, function()
					local p = kit.disc(folder, at + Vector3.new(0, 0.2 + i * 0.2, 0), 5 * S, VIOLET, 0.6)
					kit.fade(p, 0.35, { Size = Vector3.new(0.12, 1, 1) })
				end)
			end
			kit.shell(at + Vector3.new(0, 2.5, 0), VIOLET, 3, 0.5)
		end
	end,
	mag_chain_lightning = function(_, root)
		sound(Sounds.parry, root, 1.3, 0.8)
		sound(Sounds.door, root, 1.2, 0.5)
	end,
	mag_ward = function(_, root)
		sound(Sounds.parry, root, 1.1, 0.5)
		kit.sparks(root.Position, BOLT, 20, 10, 0.5)
	end,
	rog_swap = function(_, root)
		sound(Sounds.swingLight, root, 1.3, 0.7)
	end,
	rog_vault = function(_, root)
		sound(Sounds.swingLight, root, 0.9, 0.7)
		Impact.dust(root.Position - Vector3.new(0, 2.6, 0), EARTH, 6, 9)
	end,
	rog_caltrops = function(_, root)
		sound(Sounds.swingLight, root, 1, 0.5)
	end,
	rog_decoy = function(_, root, at)
		sound(Sounds.swingLight, root, 1.1, 0.4)
		if at then
			lob(root.Position, at, STEEL)
		end
	end,
	rog_mirrorwalk = function(_, root)
		sound(Sounds.parry, root, 0.7, 0.8)
		kit.shell(root.Position, VIOLET, 5, 0.35)
	end,
	rng_rope_arrow = function(_, root, at)
		sound(Sounds.swingLight, root, 0.7, 0.9)
		if at then
			tether(
				root,
				at + Vector3.new(0, 3, 0),
				ROPE,
				0.16,
				math.clamp((at - root.Position).Magnitude / 60, 0.2, 1.4)
			)
		end
	end,
	rng_flare_arrow = function(_, root, at)
		sound(Sounds.swingLight, root, 0.7, 0.9)
		if at then
			lob(root.Position, at, FIRE)
		end
	end,
	rng_powder = function(_, root, at)
		sound(Sounds.swingLight, root, 0.65, 0.9)
		if at then
			lob(root.Position, at, FIRE)
			local fuse =
				kit.part(folder, Vector3.one * 0.7, CFrame.new(at + Vector3.new(0, 0.4, 0)), EARTH, 0)
			kit.motes(fuse, { color = EMBER, rate = 50, size = 0.4, life = 0.4, speed = 9, spread = 60 })
			sound(Sounds.fire, fuse, 2, 0.7)
			task.delay(1, function()
				fuse:Destroy()
			end)
		end
	end,
	rng_fan = function(_, root)
		sound(Sounds.swingLight, root, 0.75, 1)
		sound(Sounds.swingHeavy, root, 1.3, 0.6)
		Impact.quake(root.Position, 0.35, 15)
	end,
	rng_long_hunt = function(_, root)
		sound(Sounds.liftBell, root, 0.7, 0.6)
		kit.wave(root.Position - Vector3.new(0, 2.8, 0), Color3.fromRGB(255, 110, 80), 14 * S, 0.8)
	end,
	cle_intercede = function(_, root)
		sound(Sounds.swingHeavy, root, 0.9, 0.9)
		sound(Sounds.liftBell, root, 1.5, 0.4)
		for i = 0, 4 do
			task.delay(i * 0.06, function()
				if root.Parent then
					kit.fade(kit.part(folder, Vector3.new(2.6, 4.6, 0.5), root.CFrame, HOLY, 0.55), 0.35, {})
				end
			end)
		end
	end,
	cle_kindred_ward = function(_, root)
		sound(Sounds.liftBell, root, 1.7, 0.5)
		kit.sparks(root.Position, HOLY, 22, 10, 0.5)
	end,
	cle_light_wall = function(_, root)
		sound(Sounds.block, root, 0.6, 0.7)
	end,
}

-- An ability event (Shared/Net). True if this shows all of it.
function SpellsMore.event(m: Model?, id: string, kind: string, ...: any): boolean
	local a, b, c = ...
	local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if kind == "mark" and id ~= "cle_judgement" then
		warning(id, a, b, c)
		return true
	elseif kind == "pulse" then
		pulse(id, a, b)
		return true
	elseif kind == "arc" then
		bolt(a, b)
		return true
	elseif kind == "decoy" then
		if id == "rog_mirrorwalk" and m then
			copies(m, c, b)
		else
			clatter(a, b)
		end
		return true
	elseif kind == "spotted" then
		spot(a)
		return true
	elseif kind == "burst" and id == "war_hook" and root then
		tether(root, a, STEEL, 0.45, 0.4)
		sound(Sounds.liftChains, hear(a), 1.2, 0.8)
		sound(Sounds.block, hear(a), 0.9, 0.8)
		return true
	elseif kind == "burst" and id == "rog_swap" and root then
		kit.shell(a, VIOLET, 4, 0.35)
		kit.shell(root.Position, VIOLET, 4, 0.35)
		sound(Sounds.parry, hear(a), 1.4, 0.7)
		return true
	elseif kind == "release" and m and root and RELEASE[id] then
		RELEASE[id](m, root, a)
		return true
	end
	return false
end

function SpellsMore.start(blocks: any)
	kit, folder = blocks, blocks.folder
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for m, s in spotted do
			if now >= s.until_ or not m.Parent then
				spotted[m] = nil
				s.h:Destroy()
			end
		end
	end)
end

return SpellsMore
