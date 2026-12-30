--!strict
-- What the Necromancer, Paladin and Shadow Knight's abilities look like (T-061): the dead climbing out of the floor,
-- shields and banners of light, darkness that walks with its knight. Cosmetic, like client/Spells, which asks here
-- first and lends its building blocks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Db = require(Shared.Data.Db)
local Audio = require(Shared.Audio)
local Impact = require(script.Parent:WaitForChild("Impact"))

local SpellsOaths = {}
local S = Config.StudsPerMetre
local kit: any = nil -- client/Spells' building blocks
local folder: Folder

local GRAVE = Color3.fromRGB(110, 236, 140)
local BONE = Color3.fromRGB(232, 224, 200)
local MIST = Color3.fromRGB(84, 150, 84)
local DAWN = Color3.fromRGB(255, 226, 140)
local WHITE = Color3.new(1, 1, 1)
local BLOOD = Color3.fromRGB(206, 36, 58)
local DUSK = Color3.fromRGB(20, 12, 30)
local SHADE = Color3.fromRGB(96, 40, 112)
local EARTH = Color3.fromRGB(120, 108, 92)

local FEET = Vector3.new(0, 2.8, 0) -- from a character's root to the floor

-- A place to hear something from, or to hang a light on.
local function here(at: Vector3, seconds: number?): BasePart
	local p = kit.part(folder, Vector3.one, CFrame.new(at), WHITE, 1)
	task.delay(seconds or 4.5, function()
		p:Destroy()
	end)
	return p
end

local function flash(at: Vector3, color: Color3, range: number, seconds: number)
	local l = kit.light(here(at, seconds + 0.1), color, range, 5)
	TweenService:Create(l, TweenInfo.new(seconds), { Brightness = 0 }):Play()
end

-- Things that shoot up out of the floor and sink back: bones, black spikes.
local function shoots(at: Vector3, studs: number, count: number, color: Color3, tall: number, seconds: number)
	for i = 1, count do
		local a = i * 2.4
		local r = studs * math.sqrt((i - 0.5) / count)
		local foot = at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local high = tall * (0.7 + math.random() * 0.6)
		local lean = CFrame.new(foot)
			* CFrame.Angles((math.random() - 0.5) * 0.5, a, (math.random() - 0.5) * 0.5)
		local p = kit.part(folder, Vector3.new(0.5, high, 0.5), lean * CFrame.new(0, -high / 2, 0), color, 0)
		p.Material = Enum.Material.SmoothPlastic
		TweenService:Create(p, TweenInfo.new(0.08), { CFrame = lean * CFrame.new(0, high * 0.45, 0) }):Play()
		task.delay(seconds, function()
			kit.fade(p, 0.3, { CFrame = lean * CFrame.new(0, -high / 2, 0) })
		end)
	end
end

-- A hand of bone reaching up out of the floor.
local function hand(parent: Instance, foot: Vector3, turn: number)
	local base = CFrame.new(foot) * CFrame.Angles(0, turn, 0) * CFrame.Angles(math.rad(14), 0, 0)
	local function bone(size: Vector3, off: CFrame)
		local p = kit.part(parent, size, base * CFrame.new(0, -2.4, 0) * off, BONE, 0)
		p.Material = Enum.Material.SmoothPlastic
		TweenService:Create(p, TweenInfo.new(0.16 + math.random() * 0.1, Enum.EasingStyle.Back), {
			CFrame = base * off,
		}):Play()
	end
	bone(Vector3.new(0.4, 1.7, 0.4), CFrame.new(0, 0.8, 0))
	bone(Vector3.new(0.9, 0.5, 0.35), CFrame.new(0, 1.8, 0))
	for i = -1, 1 do
		bone(
			Vector3.new(0.2, 0.75, 0.2),
			CFrame.new(i * 0.32, 2.3, -0.12) * CFrame.Angles(math.rad(-28), 0, 0)
		)
	end
end

-- Places -------------------------------------------------------------------------------------------

local function mist(parent: Folder, at: Vector3, studs: number)
	local d = kit.disc(parent, at, studs, MIST, 0.6)
	kit.rim(parent, at, studs, GRAVE)
	kit.light(d, GRAVE, studs * 1.8, 0.8)
	for i = 1, 7 do
		local a, r = i * 2.4, studs * math.sqrt((i - 0.5) / 7) * 0.85
		local p = kit.part(
			parent,
			Vector3.new(studs * 0.5, 0.2, studs * 0.5),
			CFrame.new(at + Vector3.new(math.cos(a) * r, 0.3, math.sin(a) * r)),
			MIST,
			1
		)
		local e = kit.motes(p, {
			color = MIST,
			rate = 12,
			size = 5,
			life = 1.8,
			speed = 2.5,
			texture = "rbxasset://textures/particles/smoke_main.dds",
			glow = 0.3,
			spread = 60,
		})
		e.Transparency = NumberSequence.new(0.5, 1)
	end
	Audio.play("nec_miasma_rise", here(at))
	return nil
end

local function lit(parent: Folder, at: Vector3, studs: number)
	local d = kit.disc(parent, at, studs, DAWN, 0.75)
	kit.rim(parent, at, studs, DAWN)
	kit.light(d, DAWN, studs * 2.4, 1.8)
	kit.wave(at, DAWN, studs * 1.1, 0.4)
	return nil
end

SpellsOaths.PLACE = {
	nec_miasma = mist,
	nec_burst = mist,
	nec_grasp = function(parent: Folder, at: Vector3, studs: number)
		kit.disc(parent, at, studs, Color3.fromRGB(46, 40, 34), 0.35).Material = Enum.Material.Slate
		kit.rim(parent, at, studs, GRAVE)
		local n = math.clamp(math.floor(studs * studs * 0.14), 10, 26)
		for i = 1, n do
			local a, r = i * 2.4, studs * math.sqrt((i - 0.5) / n) * 0.95
			hand(parent, at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), a)
		end
		Impact.dust(at, EARTH, 24, 16)
		Impact.quake(at, 0.8, 45)
		Audio.play("nec_grasp_land", here(at))
		return nil
	end,
	pal_smite = lit,
	pal_wings = lit,
	pal_banner = function(parent: Folder, at: Vector3, studs: number)
		lit(parent, at, studs)
		local pole = kit.part(
			parent,
			Vector3.new(0.35, 11, 0.35),
			CFrame.new(at + Vector3.new(0, 18, 0)),
			Color3.fromRGB(176, 132, 70),
			0
		)
		pole.Material = Enum.Material.Wood
		TweenService:Create(pole, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(at + Vector3.new(0, 5.2, 0)),
		}):Play()
		local strips: { BasePart } = {}
		for i = 1, 5 do
			local p = kit.part(
				parent,
				Vector3.new(0.75, 5 - math.abs(i - 3) * 0.5, 0.12),
				CFrame.new(at + Vector3.new(i * 0.72, 7.6, 0)),
				if i % 2 == 0 then WHITE else DAWN,
				0
			)
			p.Material = Enum.Material.Fabric
			table.insert(strips, p)
		end
		Impact.quake(at, 1, 45)
		Impact.dust(at, EARTH, 14, 16)
		Audio.play("pal_banner_land", here(at))
		return function()
			local t = os.clock() * 4
			for i, p in strips do
				p.CFrame = CFrame.new(at + Vector3.new(i * 0.72, 7.6, math.sin(t - i * 0.8) * 0.12 * i))
			end
		end
	end,
	pal_radiance = function(parent: Folder, at: Vector3, studs: number)
		local d = kit.disc(parent, at, studs, DAWN, 0.85)
		kit.rim(parent, at, studs, DAWN)
		kit.rim(parent, at, 4 * S, WHITE) -- this near, it burns
		local core = kit.part(parent, Vector3.one, CFrame.new(at + Vector3.new(0, 4, 0)), DAWN, 1)
		kit.light(core, Color3.fromRGB(255, 238, 190), studs * 3, 2.6)
		kit.motes(d, { color = DAWN, rate = studs * 2, size = 0.4, life = 1.4, speed = 4, spread = 6 }).EmissionDirection =
			Enum.NormalId.Right
		return nil
	end,
	-- a dome nobody but the Paladin's side gets into
	pal_sanctum = function(parent: Folder, at: Vector3, studs: number)
		local p = kit.part(parent, Vector3.one, CFrame.new(at), DAWN, 0.2)
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.ForceField
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = Vector3.one * studs * 2 })
			:Play()
		kit.light(p, DAWN, studs * 2.4, 2)
		kit.rim(parent, at, studs * 0.98, WHITE)
		lit(parent, at, studs)
		Impact.quake(at, 1.4, 60)
		Audio.play("pal_sanctum_rise", here(at))
		return nil
	end,
	shk_spikes = function(parent: Folder, at: Vector3, studs: number)
		kit.disc(parent, at, studs, DUSK, 0.25).Material = Enum.Material.SmoothPlastic
		kit.rim(parent, at, studs, SHADE)
		return nil
	end,
	-- solid enough to hide who is in it; the knight who carries it sees out
	shk_dusk = function(
		parent: Folder,
		at: Vector3,
		studs: number,
		_seconds: number,
		_facing: Vector3,
		m: Model?
	)
		local mine = m ~= nil and m == Players.LocalPlayer.Character
		local puffs: { { p: BasePart, turn: number, out: number, up: number } } = {}
		for i = 1, 24 do
			local p = kit.part(parent, Vector3.one, CFrame.new(at), DUSK, if mine then 0.82 else 0.08)
			p.Material = Enum.Material.SmoothPlastic
			p.Shape = Enum.PartType.Ball
			TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Back), {
				Size = Vector3.one * (5 + math.random() * 2.5),
			}):Play()
			table.insert(puffs, {
				p = p,
				turn = i * 2.4,
				out = studs * math.sqrt((i - 0.5) / 24) * 0.9,
				up = 1.4 + (i % 4) * 1.9,
			})
		end
		kit.rim(parent, at, studs, SHADE)
		return function(now: Vector3)
			local t = os.clock() * 0.8
			for _, x in puffs do
				local a = x.turn + t
				x.p.CFrame = CFrame.new(now + Vector3.new(math.cos(a) * x.out, x.up, math.sin(a) * x.out))
			end
		end
	end,
} :: { [string]: any }

-- Places that go where their caster goes. The step function of one gets the floor they stand on.
SpellsOaths.FOLLOWS = { pal_radiance = true, shk_dusk = true } :: { [string]: boolean }

-- Moments ------------------------------------------------------------------------------------------

-- Life on its way from someone to whoever took it.
local function drain(from: BasePart, to: BasePart, color: Color3, amount: number)
	local n = math.clamp(math.floor(amount / 2), 2, 9)
	for i = 1, n do
		local p = kit.part(folder, Vector3.one * (0.5 + math.random() * 0.4), from.CFrame, color, 0.1)
		p.Shape = Enum.PartType.Ball
		local side = Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5) * 7
		local start = os.clock() + i * 0.03
		local run: RBXScriptConnection
		run = RunService.RenderStepped:Connect(function()
			local t = math.clamp((os.clock() - start) / 0.4, 0, 1)
			if t >= 1 or not (from.Parent and to.Parent) then
				run:Disconnect()
				p:Destroy()
				return
			end
			p.CFrame = CFrame.new(from.Position:Lerp(to.Position, t * t) + side * 4 * t * (1 - t) * 0.5)
		end)
	end
	Audio.play("drain", to, math.clamp(amount / 10, 0.4, 1))
end

-- The dead come out of the floor, or go back into it.
local function rise(at: Vector3, giant: boolean)
	local size = if giant then 2 else 1
	Impact.dust(at, EARTH, 16 * size, 16)
	Impact.rubble(at, { folder }, 2.2 * size, 7 * size, 0.9 * size)
	shoots(at, 2.2 * size, 6 * size, BONE, 2 * size, 0.35)
	flash(at + Vector3.new(0, 2, 0), GRAVE, 20 * size, 0.6)
	kit.wave(at, GRAVE, 5 * size, 0.4)
	Audio.play(if giant then "nec_giant_rise" else "servant_rise", here(at))
	Impact.quake(at, if giant then 2 else 0.5, if giant then 80 else 30)
end

local function crumble(at: Vector3)
	Impact.dust(at, BONE, 12, 10)
	kit.sparks(at, GRAVE, 14, 10, 0.5)
	for _ = 1, 6 do
		local p = kit.part(folder, Vector3.new(0.3, 1.1, 0.3), CFrame.new(at), BONE, 0)
		p.Material = Enum.Material.SmoothPlastic
		local way = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 7
		kit.fade(p, 0.8, {
			CFrame = CFrame.new(at + way - Vector3.new(0, 2, 0)) * CFrame.Angles(math.random() * 6, 0, 1.5),
		})
	end
	Audio.play("servant_crumble", here(at))
end

-- A shield of light on its way to its next target.
local function shield(from: Vector3, to: Vector3)
	local p = kit.part(folder, Vector3.new(0.4, 3.2, 3.2), CFrame.new(from), DAWN, 0.05)
	p.Shape = Enum.PartType.Cylinder
	kit.light(p, DAWN, 18, 2)
	-- it lies flat and spins
	local seconds = math.clamp((to - from).Magnitude / 130, 0.06, 0.3)
	local start = os.clock()
	local run: RBXScriptConnection
	run = RunService.RenderStepped:Connect(function()
		local t = math.min((os.clock() - start) / seconds, 1)
		p.CFrame = CFrame.new(from:Lerp(to, t)) * CFrame.Angles(0, t * 14, math.rad(90))
		if t < 1 then
			return
		end
		run:Disconnect()
		p:Destroy()
		kit.sparks(to, DAWN, 20, 22, 0.6)
		flash(to, DAWN, 18, 0.3)
		Impact.quake(to, 0.6, 30)
		Audio.play("pal_shield_hit", here(to))
	end)
end

-- Wings of light at someone's back, for as long as they are in the air.
local function wings(root: BasePart)
	local feathers: { { p: BasePart, side: number, i: number } } = {}
	for _, side in { -1, 1 } do
		for i = 1, 5 do
			local p = kit.part(folder, Vector3.new(0.5, 5.4 - i * 0.6, 0.15), root.CFrame, DAWN, 0.15)
			table.insert(feathers, { p = p, side = side, i = i })
		end
	end
	kit.light(feathers[1].p, DAWN, 30, 3)
	local start = os.clock()
	local run: RBXScriptConnection
	run = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > 1 or not root.Parent then
			run:Disconnect()
			for _, f in feathers do
				kit.fade(f.p, 0.3, {})
			end
			return
		end
		local open = math.min(t / 0.18, 1) + math.sin(t * 14) * 0.12
		for _, f in feathers do
			f.p.CFrame = root.CFrame
				* CFrame.new(f.side * 0.5, 0.9, 0.7)
				* CFrame.Angles(0, f.side * -0.35, f.side * -(0.35 + f.i * 0.3) * open)
				* CFrame.new(0, 2.6, f.i * 0.05)
		end
	end)
end

-- Shadows of someone, left where they were.
local function shadows(m: Model, count: number, color: Color3)
	for i = 0, count do
		task.delay(i * 0.04, function()
			for _, name in { "UpperTorso", "LowerTorso", "Head", "LeftUpperLeg", "RightUpperLeg" } do
				local from = m:FindFirstChild(name)
				if from and from:IsA("BasePart") then
					kit.fade(kit.part(folder, from.Size * 1.04, from.CFrame, color, 0.35), 0.4, {})
				end
			end
		end)
	end
end

-- A front that runs out over the floor ahead: light, or fear.
local function front(root: BasePart, metres: number, degrees: number, color: Color3)
	local from = CFrame.lookAt(root.Position, root.Position + root.CFrame.LookVector * Vector3.new(1, 0, 1))
	local n = math.floor(degrees / 14)
	for i = -n, n do
		local turn = from * CFrame.Angles(0, math.rad(degrees / 2 * i / n), 0)
		local p = kit.part(folder, Vector3.new(0.6, 4, 0.3), turn * CFrame.new(0, 0, -2.5), color, 0.3)
		kit.fade(p, 0.35, {
			Size = Vector3.new(metres * S * math.rad(degrees) / (n * 2), 6, 0.2),
			CFrame = turn * CFrame.new(0, 0, -metres * S),
		})
	end
end

-- A chain that runs out over the floor and snaps back.
local function chains(root: BasePart, metres: number)
	local middle = root.Position - FEET + Vector3.new(0, 0.6, 0)
	for i = 1, 10 do
		local a = i / 10 * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		for link = 1, 6 do
			local at = middle + out * (link / 6 * metres * S)
			local p = kit.part(
				folder,
				Vector3.new(if link % 2 == 0 then 0.5 else 0.2, if link % 2 == 0 then 0.2 else 0.5, 1.9),
				CFrame.lookAt(middle, middle + out),
				Color3.fromRGB(52, 40, 60),
				0
			)
			p.Material = Enum.Material.Metal
			TweenService:Create(p, TweenInfo.new(0.12), { CFrame = CFrame.lookAt(at, at + out) }):Play()
			task.delay(0.7, function()
				kit.fade(p, 0.35, {})
			end)
		end
	end
end

local RELEASE: { [string]: (Model, BasePart, Vector3?) -> () } = {
	nec_raise = function(_, root)
		Audio.play("nec_raise", root)
		kit.sparks(root.Position, GRAVE, 18, 12, 0.5)
	end,
	nec_grasp = function(_, root)
		Audio.play("nec_grasp", root)
	end,
	nec_spear = function(_, root)
		Audio.play("nec_spear", root)
		kit.sparks(root.Position + root.CFrame.LookVector * 2.5, BONE, 12, 14, 0.4)
	end,
	nec_burst = function(_, root)
		Audio.play("nec_burst", root)
	end,
	nec_army = function(_, root)
		Audio.play("nec_army", root)
		kit.wave(root.Position - FEET, GRAVE, 6 * S, 0.7)
		flash(root.Position, GRAVE, 50, 0.8)
		Impact.quake(root.Position, 1.8, 80)
	end,
	nec_upon = function(_, root, at)
		Audio.play("nec_upon", root)
		if at then
			kit.wave(at, GRAVE, 2.5 * S, 0.35)
		end
	end,
	nec_step = function(m, root)
		Audio.play("nec_step", root)
		shadows(m, 1, GRAVE)
		kit.shell(root.Position, GRAVE, 4, 0.35)
		task.delay(0.15, function()
			if root.Parent then
				kit.shell(root.Position, GRAVE, 4, 0.35)
			end
		end)
	end,
	nec_miasma = function(_, root)
		Audio.play("nec_miasma", root)
	end,
	nec_siphon = function(_, root)
		Audio.play("nec_siphon", root)
		kit.sparks(root.Position + root.CFrame.LookVector * 2.5, GRAVE, 14, 14, 0.5)
	end,
	nec_giant = function(_, root)
		Audio.play("nec_army", root)
	end,
	pal_radiance = function(_, root)
		Audio.play("pal_radiance", root)
		kit.shell(root.Position, DAWN, 3 * S, 0.4)
		kit.wave(root.Position - FEET, DAWN, 6 * S, 0.5)
	end,
	pal_smite = function(_, root)
		Audio.play("pal_smite", root)
		task.delay(0.08, function()
			if root.Parent then
				local at = root.Position + root.CFrame.LookVector * 5
				kit.sparks(at, DAWN, 24, 22, 0.6)
				flash(at, DAWN, 22, 0.3)
				Impact.quake(at, 0.9, 35)
			end
		end)
	end,
	pal_shield = function(_, root)
		Audio.play("pal_shield", root)
	end,
	pal_banner = function(_, root)
		Audio.play("swing_heavy", root)
	end,
	pal_wings = function(_, root)
		Audio.play("pal_wings", root)
		wings(root)
		kit.wave(root.Position - FEET, DAWN, 3 * S, 0.4)
	end,
	pal_lay = function(_, root)
		Audio.play("pal_lay", root)
		kit.sparks(root.Position, DAWN, 26, 10, 0.6)
	end,
	pal_lance = function(m, root)
		Audio.play("pal_lance", root)
		shadows(m, 5, DAWN)
		local p = kit.part(folder, Vector3.new(0.8, 0.8, 9), root.CFrame, DAWN, 0.1)
		kit.light(p, DAWN, 24, 3)
		local start = os.clock()
		local run: RBXScriptConnection
		run = RunService.RenderStepped:Connect(function()
			if os.clock() - start > 0.5 or not root.Parent then
				run:Disconnect()
				kit.fade(p, 0.2, {})
				return
			end
			p.CFrame = root.CFrame * CFrame.new(1, 0.4, -5)
		end)
	end,
	pal_blind = function(_, root)
		Audio.play("pal_blind", root)
		front(root, Db.abilities.abilities.pal_blind.radius_m, Db.abilities.p.pal_blind_arc_deg, WHITE)
		flash(root.Position + root.CFrame.LookVector * 3, WHITE, 60, 0.5)
		kit.shell(root.Position + root.CFrame.LookVector * 3, WHITE, 5, 0.25)
		Impact.quake(root.Position, 0.8, 35)
	end,
	pal_hammer = function(_, root)
		Audio.play("pal_hammer", root)
	end,
	pal_sanctum = function(_, root)
		Audio.play("pal_sanctum", root)
	end,
	shk_dusk = function(_, root)
		Audio.play("shk_dusk", root)
	end,
	shk_reap = function(_, root)
		Audio.play("shk_reap", root)
		Impact.arc(root, 3.4, Db.abilities.p.shk_reap_arc_deg, BLOOD)
		Impact.quake(root.Position, 0.6, 30)
	end,
	shk_step = function(m, root)
		Audio.play("shk_step", root)
		shadows(m, 2, DUSK)
		kit.shell(root.Position, SHADE, 4, 0.3)
		task.delay(0.16, function()
			if root.Parent then
				kit.shell(root.Position, SHADE, 4, 0.3)
			end
		end)
	end,
	shk_spikes = function(_, root)
		Audio.play("shk_spikes", root)
	end,
	shk_eclipse = function(_, root)
		Audio.play("shk_eclipse", root)
		local p = kit.part(folder, Vector3.one * 60, root.CFrame, DUSK, 0.9)
		p.Material = Enum.Material.SmoothPlastic
		p.Shape = Enum.PartType.Ball
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.one * 4,
			Transparency = 0.1,
		}):Play()
		task.delay(0.32, function()
			kit.fade(p, 0.4, { Size = Vector3.one * 26 })
			if root.Parent then
				kit.wave(root.Position - FEET, SHADE, 9 * S, 0.5)
			end
		end)
		Impact.quake(root.Position, 2, 80)
	end,
	shk_price = function(_, root)
		Audio.play("shk_price", root)
		local at = root.Position - FEET
		kit.wave(at, BLOOD, 4 * S, 0.35)
		kit.sparks(root.Position, BLOOD, 40, 32, 0.8)
		shoots(at, 3 * S, 14, BLOOD, 2.4, 0.2)
		Impact.quake(root.Position, 1, 40)
	end,
	shk_lance = function(_, root)
		Audio.play("shk_lance", root)
		kit.sparks(root.Position + root.CFrame.LookVector * 2.5, SHADE, 14, 14, 0.5)
	end,
	shk_chains = function(_, root)
		Audio.play("shk_chains", root)
		chains(root, Db.abilities.abilities.shk_chains.radius_m)
		Impact.quake(root.Position, 0.8, 40)
	end,
	shk_terror = function(m, root)
		Audio.play("shk_terror", root)
		front(root, Db.abilities.abilities.shk_terror.radius_m, Db.abilities.p.shk_terror_arc_deg, SHADE)
		for _, name in { "UpperTorso", "LowerTorso", "Head", "LeftUpperArm", "RightUpperArm" } do
			local from = m:FindFirstChild(name)
			if from and from:IsA("BasePart") then
				local up = root.CFrame:ToObjectSpace(from.CFrame)
				local p = kit.part(folder, from.Size, from.CFrame, DUSK, 0.2)
				kit.fade(p, 0.6, {
					Size = from.Size * 3,
					CFrame = root.CFrame * CFrame.new(0, 4, 1) * (up.Rotation + up.Position * 3),
				})
			end
		end
		Impact.quake(root.Position, 1.2, 45)
	end,
	shk_blade = function(m, root)
		Audio.play("shk_blade", root)
		kit.shell(root.Position, BLOOD, 5, 0.4)
		local weapon = m:FindFirstChild("HeldWeapon")
		if weapon then
			local h = Instance.new("Highlight")
			h.FillColor, h.OutlineColor = DUSK, BLOOD
			h.FillTransparency = 0.1
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Parent = weapon
			local start = os.clock()
			local run: RBXScriptConnection
			run = RunService.Heartbeat:Connect(function()
				-- until the server says it is over (the blade's own time grows with a talent)
				local on = false
				for i = 1, 5 do
					on = on
						or m:GetAttribute("Ability" .. i) == "shk_blade"
							and m:GetAttribute("AbilityOn" .. i) == true
				end
				if (not on and os.clock() - start > 1) or not weapon.Parent then
					run:Disconnect()
					h:Destroy()
				end
			end)
		end
	end,
}

-- A missile that landed, or a body that burst.
local BURST: { [string]: (Vector3) -> () } = {
	nec_spear = function(at)
		kit.sparks(at, BONE, 26, 24, 0.6)
		shoots(at - FEET, 2.4, 7, BONE, 2.2, 0.4)
		Impact.quake(at, 0.7, 30)
		Audio.play("nec_spear_hit", here(at))
	end,
	nec_siphon = function(at)
		kit.shell(at, GRAVE, 4, 0.3)
		Audio.play("missile_hit", here(at))
	end,
	nec_burst = function(at)
		kit.shell(at + Vector3.new(0, 2, 0), GRAVE, 3 * S, 0.3)
		kit.sparks(at + Vector3.new(0, 1.5, 0), BONE, 50, 40, 0.8)
		kit.wave(at, GRAVE, 4 * S, 0.35)
		shoots(at, 2.6 * S, 16, BONE, 2.6, 0.3)
		Impact.dust(at, EARTH, 24, 26)
		Impact.quake(at, 1.6, 60)
		Audio.play("nec_burst_land", here(at))
	end,
	pal_hammer = function(at)
		kit.shell(at, DAWN, 5, 0.3)
		kit.sparks(at, DAWN, 30, 26, 0.7)
		Impact.dust(at - FEET, EARTH, 14, 16)
		Impact.quake(at, 1.3, 45)
		Audio.play("pal_hammer_hit", here(at))
	end,
	shk_lance = function(at)
		kit.shell(at, SHADE, 4, 0.3)
		kit.sparks(at, BLOOD, 18, 20, 0.6)
		Impact.quake(at, 0.6, 30)
		Audio.play("missile_hit", here(at))
	end,
}

-- A blow that was announced lands, or something bursts on the floor.
local PULSE: { [string]: (Vector3, number) -> () } = {
	shk_spikes = function(at, metres)
		shoots(at, metres * S * 0.95, math.floor(18 * metres / 3), DUSK, 5, 0.5)
		kit.wave(at, SHADE, metres * S * 1.1, 0.3)
		kit.sparks(at + Vector3.new(0, 1, 0), SHADE, 26, 28, 0.6)
		Impact.dust(at, EARTH, 18, 20)
		Impact.quake(at, 1.5, 50)
		Audio.play("shk_spikes_land", here(at))
	end,
	pal_smite = function(at, metres)
		local p = kit.part(
			folder,
			Vector3.new(40, 5, 5),
			CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
			DAWN,
			0.25
		)
		p.Shape = Enum.PartType.Cylinder
		kit.fade(p, 0.45, { Size = Vector3.new(40, 1, 1) })
		kit.wave(at, DAWN, metres * S * 1.2, 0.4)
		kit.sparks(at + Vector3.new(0, 1, 0), DAWN, 30, 28, 0.7)
		flash(at + Vector3.new(0, 3, 0), DAWN, 36, 0.4)
		Impact.quake(at, 1.2, 45)
		Audio.play("pal_smite_land", here(at))
	end,
	pal_wings = function(at, metres)
		kit.shell(at + Vector3.new(0, 1, 0), DAWN, metres * S * 0.6, 0.35)
		kit.wave(at, DAWN, metres * S * 1.2, 0.45)
		Impact.rubble(at, { folder }, metres * S * 0.6, 14, 1.8)
		Impact.dust(at, EARTH, 30, 30)
		Impact.quake(at, 2.2, 80)
		Audio.play("pal_wings_land", here(at))
	end,
	nec_upon = function(at, metres)
		Impact.dust(at, EARTH, 12, 16)
		kit.wave(at, GRAVE, metres * S, 0.3)
		Impact.quake(at, 0.8, 35)
		Audio.play("knocked_down", here(at))
	end,
}

-- An ability event (Shared/Net). True if this shows all of it.
function SpellsOaths.event(m: Model?, id: string, kind: string, ...: any): boolean
	local a, b = ...
	local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if kind == "raised" then
		rise(a, b == true)
	elseif kind == "crumble" then
		crumble(a)
	elseif kind == "drain" then
		local from = a and a:FindFirstChild("HumanoidRootPart")
		if root and from then
			drain(from, root, if string.sub(id, 1, 3) == "nec" then GRAVE else BLOOD, b)
		end
	elseif kind == "arc" and id == "pal_shield" then
		shield(a, b)
	elseif kind == "burst" and BURST[id] then
		BURST[id](a)
	elseif kind == "pulse" and PULSE[id] then
		PULSE[id](a, b)
	elseif kind == "release" and m and root and RELEASE[id] then
		RELEASE[id](m, root, a)
	else
		return false
	end
	return true
end

function SpellsOaths.start(blocks: any)
	kit, folder = blocks, blocks.folder
end

return SpellsOaths
