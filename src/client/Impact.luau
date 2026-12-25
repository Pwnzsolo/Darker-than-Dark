--!strict
-- What a heavy blow looks, sounds and feels like (T-051): dust, broken floor, camera kick, hit-stop, and what
-- happens to whoever was thrown. Cosmetic: the server has already decided everything (AbilityService). Another
-- class's ability gets its own entry in PLAY.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Sounds = require(Shared.Sounds)
local Moves = require(script.Parent:WaitForChild("Moves"))
local ViewModel = require(script.Parent:WaitForChild("ViewModel"))

local Impact = {}
local S = Config.StudsPerMetre
local player = Players.LocalPlayer
local folder: Folder

local function sound(s: any, at: Instance, speed: number, volume: number)
	local x = Instance.new("Sound")
	x.SoundId = s.id
	x.Volume = volume
	x.PlaybackSpeed = speed * (0.96 + math.random() * 0.08)
	x.RollOffMinDistance = 8
	x.RollOffMaxDistance = 110
	x.Parent = at
	x:Play()
	task.delay(4, function()
		x:Destroy()
	end)
end

local function bare(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
end

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

-- The floor under a point: where it is and what it is made of.
local function floorAt(at: Vector3, skip: { Instance }): RaycastResult?
	ray.FilterDescendantsInstances = skip
	return workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -12, 0), ray)
end

local function dust(at: Vector3, color: Color3, amount: number, speed: number)
	local p = Instance.new("Part")
	bare(p)
	p.Transparency = 1
	p.Size = Vector3.new(1, 0.2, 1)
	p.CFrame = CFrame.new(at)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color:Lerp(Color3.fromRGB(225, 215, 200), 0.55))
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Size = NumberSequence.new(1.2, 3.4)
	e.Lifetime = NumberRange.new(0.35, 0.8)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.Drag = 5
	e.SpreadAngle = Vector2.new(75, 75)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence = 1
	e.Enabled = false
	e.Parent = p
	p.Parent = folder
	e:Emit(amount)
	task.delay(1.2, function()
		p:Destroy()
	end)
end

-- Slabs of the floor itself tip up in a ring and sink back.
local function rubble(at: Vector3, skip: { Instance }, radius: number, count: number, size: number)
	for i = 1, count do
		local a = (i + math.random() * 0.6) / count * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local hit = floorAt(at + out * radius * (0.75 + math.random() * 0.35), skip)
		if hit then
			local p = Instance.new("Part")
			bare(p)
			p.Color = hit.Instance.Color:Lerp(Color3.new(0, 0, 0), 0.15)
			p.Material = hit.Material
			p.Size = Vector3.new(size * (0.8 + math.random() * 0.6), size * 0.5, size)
			local lie = CFrame.lookAt(hit.Position, hit.Position + out)
			local up = lie
				* CFrame.new(0, size * 0.1, 0)
				* CFrame.Angles(math.rad(25 + math.random() * 20), 0, 0)
			p.CFrame = lie * CFrame.new(0, -size * 0.6, 0)
			p.Parent = folder
			TweenService:Create(p, TweenInfo.new(0.09), { CFrame = up }):Play()
			task.delay(1.1 + math.random() * 0.4, function()
				local down =
					TweenService:Create(p, TweenInfo.new(0.5), { CFrame = up - Vector3.new(0, size, 0) })
				down:Play()
				down.Completed:Once(function()
					p:Destroy()
				end)
			end)
		end
	end
end

-- The path of a wide swing: a bright arc at chest height that runs round and fades behind itself.
local function arc(root: BasePart, metres: number, degrees: number, color: Color3)
	local frame = root.CFrame
	local r, n = metres * S * 0.86, 14
	local long = 2 * r * math.sin(math.rad(degrees) / n / 2) * 1.12
	for i = 1, n do
		task.delay((i - 1) * 0.008, function()
			local a = math.rad(degrees * ((i - 0.5) / n - 0.5))
			local p = Instance.new("Part")
			bare(p)
			p.Material = Enum.Material.Neon
			p.Color = color
			p.Transparency = 0.35
			p.Size = Vector3.new(long, 0.08, 0.5 + 1.1 * i / n)
			p.CFrame = frame * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.4, -r)
			p.Parent = folder
			local t = TweenService:Create(
				p,
				TweenInfo.new(0.22),
				{ Transparency = 1, Size = Vector3.new(long, 0.02, 0.1) }
			)
			t:Play()
			t.Completed:Once(function()
				p:Destroy()
			end)
		end)
	end
end

-- Client/Spells uses these too.
Impact.sound, Impact.dust, Impact.rubble, Impact.floorAt = sound, dust, rubble, floorAt

local punch = 0 -- the view jumps in a little and eases back

-- Everyone near feels a heavy blow; the one who struck feels all of it.
local function quake(at: Vector3, amount: number, reach: number)
	local cam = workspace.CurrentCamera :: Camera
	local near = math.clamp(1 - (cam.CFrame.Position - at).Magnitude / reach, 0, 1)
	ViewModel.kick(amount * near)
	punch = math.max(punch, amount * near * 3)
end

Impact.quake = quake

-- What each blow does the moment it lands. `front` is where the weapon comes down.
local PLAY: { [string]: (Model, BasePart, Vector3) -> () } = {
	war_cleave = function(_m, root)
		quake(root.Position, 0.5, 30)
	end,
	war_crush = function(m, root, front)
		local hit = floorAt(front, { m, folder })
		local at, color =
			if hit then hit.Position else front, if hit then hit.Instance.Color else Color3.new(0.5, 0.5, 0.5)
		dust(at, color, 16, 16)
		rubble(at, { m, folder }, 2.6, 7, 1.3)
		sound(Sounds.block, root, 0.5, 1)
		sound(Sounds.door, root, 0.6, 0.8)
		quake(at, 1.4, 45)
	end,
	war_groundbreaker = function(m, root)
		local hit = floorAt(root.Position, { m, folder })
		local at = if hit then hit.Position else root.Position - Vector3.new(0, 3, 0)
		local color = if hit then hit.Instance.Color else Color3.new(0.5, 0.5, 0.5)
		dust(at, color, 40, 40)
		rubble(at, { m, folder }, 5, 8, 1.6)
		task.delay(0.07, function()
			rubble(at, { m, folder }, 11, 13, 2.2)
		end)
		task.delay(0.14, function()
			rubble(at, { m, folder }, 18, 16, 1.7)
		end)
		sound(Sounds.block, root, 0.35, 1.4)
		sound(Sounds.door, root, 0.4, 1.4)
		sound(Sounds.swingHeavy, root, 0.45, 1)
		quake(at, 2.4, 90)
	end,
}

local GLOW: { [string]: Color3 } = {
	mage = Color3.fromRGB(130, 180, 255),
	rogue = Color3.fromRGB(170, 130, 230),
	ranger = Color3.fromRGB(170, 220, 120),
	cleric = Color3.fromRGB(255, 222, 130),
}
local glows: { [Model]: Highlight } = {}
local function unglow(m: Model)
	local h = glows[m]
	glows[m] = nil
	if h then
		h:Destroy()
	end
end

-- An ability event from the server (AbilityFx). True if this module shows it, so AbilityBar needn't.
function Impact.ability(m: Model, root: BasePart, id: string, kind: string): boolean
	local a = Db.abilities.abilities[id]
	if kind == "cast" then
		-- the warning: the weapon lights up and a blade is drawn back, lower for a bigger blow
		unglow(m)
		local weapon = m:FindFirstChild("HeldWeapon")
		if weapon then
			local h = Instance.new("Highlight")
			local color = GLOW[a.class] or Color3.fromRGB(255, 190, 90)
			h.FillColor, h.OutlineColor = color, color:Lerp(Color3.new(1, 1, 1), 0.4)
			h.FillTransparency = 0.45
			h.DepthMode = Enum.HighlightDepthMode.Occluded -- never through a wall
			h.Parent = weapon
			glows[m] = h
			task.delay(a.cast_ms / 1000 + 0.5, function()
				if glows[m] == h then
					unglow(m)
				end
			end)
		end
		sound(Sounds.equip, root, math.clamp(450 / a.cast_ms, 0.5, 1), 0.7)
		return true
	elseif kind == "interrupted" or kind == "loose" then
		unglow(m)
		return true
	elseif kind == "release" then
		unglow(m)
		local lands = Moves.released(m, id)
		local play = PLAY[id]
		if not (lands and play) then
			return false
		end
		sound(Sounds.swingHeavy, root, if id == "war_cleave" then 0.8 else 0.65, 1)
		if id == "war_cleave" then
			arc(root, a.radius_m, Db.abilities.p.war_cleave_arc_deg, Color3.fromRGB(255, 214, 140))
		end
		task.delay(lands, function()
			if root.Parent then
				play(m, root, root.Position + root.CFrame.LookVector * a.radius_m * S * 0.6)
			end
		end)
		return true
	elseif id == "war_hold_the_line" and kind == "stance_start" then
		local hit = floorAt(root.Position, { m, folder })
		if hit then
			dust(hit.Position, hit.Instance.Color, 8, 10)
		end
		sound(Sounds.block, root, 0.6, 0.8)
		quake(root.Position, 0.4, 25)
		return true
	end
	return false
end

-- What a blow did to someone (CombatFeedback).
local function onFeedback(kind: string, _damage: number, target: Instance?, attacker: Instance?)
	if not (target and target:IsA("Model")) then
		return
	end
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local mine = target == player.Character
	if
		attacker
		and attacker:IsA("Model")
		and (kind == "hit" or kind == "killed" or kind == "guard_broken" or kind == "blocked")
	then
		Moves.pause(attacker, 0.09)
	end
	if kind == "downed" then
		task.delay(0.2, function()
			local hit = floorAt(root.Position, { target, folder })
			if hit then
				dust(hit.Position, hit.Instance.Color, 8, 9)
			end
			sound(Sounds.block, root, 0.45, 0.6)
		end)
		quake(root.Position, if mine then 1.8 else 0.5, 40)
	elseif kind == "slammed" then
		dust(root.Position, Color3.fromRGB(150, 140, 130), 12, 14)
		sound(Sounds.block, root, 0.42, 1)
		sound(Sounds.hit, root, 0.7, 0.8)
		quake(root.Position, if mine then 2 else 0.9, 45)
	elseif kind == "shoved" then
		sound(Sounds.block, root, 0.75, 0.9)
		local by = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
		if by then
			dust(by.Position:Lerp(root.Position, 0.5), Color3.fromRGB(200, 190, 170), 5, 12)
		end
		quake(root.Position, if mine or attacker == player.Character then 0.8 else 0.3, 25)
	elseif kind == "rooted" then
		sound(Sounds.lock, root, 0.8, 0.8)
		quake(root.Position, if mine then 1 else 0.3, 25)
	elseif kind == "backstab" then
		sound(Sounds.hit, root, 0.6, 1.1)
		quake(root.Position, if mine or attacker == player.Character then 1.2 else 0.3, 25)
	elseif kind == "staggered" then
		quake(root.Position, if mine then 1 else 0.3, 25)
	elseif kind == "guard_broken" then
		sound(Sounds.block, root, 0.55, 1.1)
		quake(root.Position, 1, 30)
	end
end

folder = Instance.new("Folder")
folder.Name = "ImpactFx"
folder.Parent = workspace

function Impact.start()
	Net.get("CombatFeedback").OnClientEvent:Connect(onFeedback)
	local base: number? = nil
	RunService:BindToRenderStep("LewterPunch", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if punch > 0.05 then
			local cam = workspace.CurrentCamera :: Camera
			base = base or cam.FieldOfView
			cam.FieldOfView = (base :: number) - punch
			punch *= math.exp(-dt * 11)
		elseif base then
			(workspace.CurrentCamera :: Camera).FieldOfView = base
			base, punch = nil, 0
		end
	end)
end

return Impact
