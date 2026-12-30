--!strict
-- Code-built monster models in the clean cartoon style (D-037): a plain R15 body, recoloured, with a few
-- simple parts for its silhouette. No uploaded assets. Each kind is built once and then cloned.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mimic = require(script.Parent:WaitForChild("Mimic"))

local MonsterModels = {}

local C = Color3.fromRGB
local SMOOTH = Enum.Material.SmoothPlastic
local A = function(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

type Skin = { head: Color3, torso: Color3, arms: Color3, legs: Color3 }

local function rig(skin: Skin): Model
	local d = Instance.new("HumanoidDescription")
	d.HeadColor, d.TorsoColor = skin.head, skin.torso
	d.LeftArmColor, d.RightArmColor = skin.arms, skin.arms
	d.LeftLegColor, d.RightLegColor = skin.legs, skin.legs
	local model = Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
	local face = model:FindFirstChild("Head")
	if face and face:IsA("MeshPart") then
		face.TextureID = "" -- the default smile is part of the head's texture
	end
	for _, x in model:GetDescendants() do
		if x:IsA("Decal") or x:IsA("LuaSourceContainer") then
			x:Destroy() -- the default smile, and scripts (the client animates monsters: Feel)
		elseif x:IsA("BasePart") then
			x.Material = SMOOTH
		end
	end
	return model
end

-- A decoration welded to a body part; `offset` is in that part's space (front is -Z).
local function add(
	model: Model,
	host: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	shape: ("Part" | "WedgePart" | "Ball")?,
	material: Enum.Material?
)
	local on = model:FindFirstChild(host) :: BasePart
	local p: BasePart
	if shape == "WedgePart" then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if shape == "Ball" then
			q.Shape = Enum.PartType.Ball
		end
		p = q
	end
	p.Name = "Deco"
	p.Size = size
	p.Color = color
	p.Material = material or SMOOTH
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CFrame = on.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = on, p
	w.Parent = p
	p.Parent = model
end

local function eyes(model: Model, color: Color3, size: number)
	for _, x in { -0.26, 0.26 } do
		add(
			model,
			"Head",
			Vector3.new(size, size, 0.1),
			CFrame.new(x, 0.12, -0.6),
			color,
			"Part",
			Enum.Material.Neon
		)
	end
end

local BONE, SOCKET = C(236, 228, 206), C(62, 50, 78)

-- A slim cartoon skeleton: big round skull, dark sockets with a glow, ribs and a bare spine.
local function skeleton(glow: Color3): Model
	local m = rig({ head = BONE, torso = BONE, arms = BONE, legs = BONE })
	-- the body itself is hidden (it still takes hits); thin bones stand in for it
	for _, x in m:GetChildren() do
		if x:IsA("BasePart") and x.Name ~= "Head" and x.Name ~= "HumanoidRootPart" then
			x.Transparency = 1
			local limb = string.find(x.Name, "Arm") or string.find(x.Name, "Leg")
			if limb then
				add(m, x.Name, Vector3.new(0.36, x.Size.Y * 0.9, 0.36), CFrame.new(), BONE)
				add(m, x.Name, Vector3.new(0.56, 0.3, 0.56), CFrame.new(0, x.Size.Y * 0.42, 0), BONE)
			elseif x.Name ~= "UpperTorso" and x.Name ~= "LowerTorso" then
				add(m, x.Name, Vector3.new(0.6, 0.34, x.Size.Z), CFrame.new(), BONE) -- hands and feet
			end
		end
	end
	add(m, "LowerTorso", Vector3.new(1.4, 0.44, 0.8), CFrame.new(), BONE)
	for _, x in { -0.27, 0.27 } do
		add(m, "Head", Vector3.new(0.4, 0.42, 0.1), CFrame.new(x, 0.1, -0.58), SOCKET)
		add(
			m,
			"Head",
			Vector3.new(0.16, 0.16, 0.1),
			CFrame.new(x, 0.1, -0.64),
			glow,
			"Part",
			Enum.Material.Neon
		)
	end
	add(m, "Head", Vector3.new(0.14, 0.16, 0.1), CFrame.new(0, -0.16, -0.6), SOCKET)
	for _, x in { -0.24, 0, 0.24 } do
		add(m, "Head", Vector3.new(0.06, 0.2, 0.1), CFrame.new(x, -0.42, -0.6), SOCKET)
	end
	local torso = (m:FindFirstChild("UpperTorso") :: BasePart).Size
	add(m, "UpperTorso", Vector3.new(2, 0.26, 0.5), CFrame.new(0, torso.Y * 0.44, 0), BONE) -- collarbone
	for i = 0, 2 do
		local w = torso.X * (0.86 - i * 0.12)
		add(
			m,
			"UpperTorso",
			Vector3.new(w, 0.22, torso.Z * 0.9),
			CFrame.new(0, torso.Y * (0.22 - i * 0.22), 0),
			BONE
		)
	end
	add(m, "UpperTorso", Vector3.new(0.3, torso.Y, 0.3), CFrame.new(), BONE)
	return m
end

local function servant(): Model
	local glow = C(110, 255, 140)
	local m = skeleton(glow)
	add(
		m,
		"UpperTorso",
		Vector3.new(0.5, 0.5, 0.5),
		CFrame.new(0, 0.1, -0.1) * A(0, 45, 45),
		glow,
		"Part",
		Enum.Material.Neon
	)
	return m
end

local BUILD: { [string]: () -> Model } = {
	en_mimic = Mimic,
	en_hollowed = function()
		return skeleton(C(255, 176, 72))
	end,
	-- a Necromancer's dead: a green glow in the eyes and between the ribs, so nobody takes one for a Hollowed
	en_servant = function()
		return servant()
	end,
	-- the same, broader: slabs of bone on its shoulders and fists, and horns (ServantService makes it tall)
	en_colossus = function()
		local m = servant()
		local old = C(214, 206, 180)
		for _, x in { -1, 1 } do
			add(
				m,
				"UpperTorso",
				Vector3.new(1.3, 0.7, 1.3),
				CFrame.new(x * 1.35, 0.75, 0) * A(0, 0, -x * 16),
				old
			)
			add(m, "Head", Vector3.new(0.26, 0.9, 0.26), CFrame.new(x * 0.6, 0.75, 0) * A(0, 0, -x * 28), old)
		end
		add(m, "UpperTorso", Vector3.new(1.9, 0.5, 1.2), CFrame.new(0, 0.3, 0.1), old)
		for _, hand in { "LeftHand", "RightHand" } do
			add(m, hand, Vector3.new(1.2, 0.95, 1.2), CFrame.new(0, -0.1, 0), old)
		end
		return m
	end,
	-- the archer wears a green hood and quiver, so it reads from across a hall (MonsterService adds the bow)
	en_bonewright = function()
		local m = skeleton(C(120, 236, 150))
		local green = C(66, 140, 92)
		add(m, "Head", Vector3.new(1.4, 0.4, 1.4), CFrame.new(0, 0.55, 0.06), green)
		add(m, "Head", Vector3.new(1.4, 1.2, 0.3), CFrame.new(0, 0, 0.6), green)
		for _, x in { -0.66, 0.66 } do
			add(m, "Head", Vector3.new(0.16, 1.2, 1.1), CFrame.new(x, 0, 0.12), green)
		end
		add(
			m,
			"UpperTorso",
			Vector3.new(0.6, 1.8, 0.6),
			CFrame.new(0.25, 0.3, 0.75) * A(0, 0, -20),
			C(140, 88, 56)
		)
		for i = -1, 1 do
			add(
				m,
				"UpperTorso",
				Vector3.new(0.12, 0.7, 0.12),
				CFrame.new(0.62 + i * 0.16, 1.35, 0.75) * A(0, 0, -20),
				C(255, 244, 220)
			)
		end
		return m
	end,
	-- a round-eyed blue ghost with a candle on its head and no legs
	en_lampwraith = function()
		local blue = C(150, 204, 255)
		local m = rig({ head = blue, torso = blue, arms = blue, legs = blue })
		for _, x in m:GetChildren() do
			if x:IsA("BasePart") and x.Name ~= "HumanoidRootPart" then
				local leg = string.find(x.Name, "Leg") or string.find(x.Name, "Foot")
				x.Transparency = if leg then 1 else 0
				x.CastShadow = false
			end
		end
		for _, x in { -0.26, 0.26 } do
			add(m, "Head", Vector3.new(0.28, 0.4, 0.1), CFrame.new(x, 0.1, -0.6), C(48, 56, 110))
		end
		add(m, "Head", Vector3.new(0.3, 0.34, 0.1), CFrame.new(0, -0.32, -0.6), C(48, 56, 110))
		add(m, "Head", Vector3.new(0.4, 0.7, 0.4), CFrame.new(0, 0.9, 0), C(250, 244, 226))
		add(
			m,
			"Head",
			Vector3.new(0.26, 0.45, 0.26),
			CFrame.new(0, 1.45, 0),
			C(255, 196, 84),
			"Part",
			Enum.Material.Neon
		)
		for i, w in { 1.9, 1.4, 0.8 } do
			add(m, "LowerTorso", Vector3.new(w, 0.8, w * 0.6), CFrame.new(0, 0.1 - i * 0.7, i * 0.12), blue)
		end
		return m
	end,
	-- a villager under the mansion's curse: pale green, torn shirt, broken shackles, a glowing collar
	en_thrall = function()
		local skin = C(146, 190, 142)
		local m = rig({ head = skin, torso = C(214, 196, 164), arms = skin, legs = C(96, 82, 112) })
		eyes(m, C(196, 120, 255), 0.24)
		add(m, "Head", Vector3.new(0.5, 0.1, 0.1), CFrame.new(0, -0.3, -0.6), C(66, 92, 70))
		add(m, "Head", Vector3.new(1.3, 0.3, 1.3), CFrame.new(0, 0.55, 0.05), C(70, 58, 74))
		add(m, "Head", Vector3.new(0.4, 0.5, 0.4), CFrame.new(0.35, 0.8, 0) * A(0, 20, -18), C(70, 58, 74))
		add(
			m,
			"UpperTorso",
			Vector3.new(1.3, 0.22, 1.2),
			CFrame.new(0, 0.78, 0),
			C(186, 104, 255),
			"Part",
			Enum.Material.Neon
		)
		for _, arm in { "LeftLowerArm", "RightLowerArm" } do
			add(m, arm, Vector3.new(1.15, 0.35, 1.15), CFrame.new(0, -0.35, 0), C(120, 124, 140))
			add(m, arm, Vector3.new(0.22, 0.6, 0.22), CFrame.new(0, -0.7, 0.62), C(150, 154, 170))
		end
		return m
	end,
	-- big shoulders, long snout, ears, claws and a bushy tail
	en_werewolf = function()
		local fur, dark, cream = C(118, 92, 84), C(84, 64, 62), C(214, 190, 164)
		local m = rig({ head = fur, torso = fur, arms = fur, legs = C(72, 86, 128) })
		eyes(m, C(255, 214, 64), 0.24)
		add(m, "Head", Vector3.new(0.7, 0.46, 0.75), CFrame.new(0, -0.2, -0.85), cream)
		add(m, "Head", Vector3.new(0.34, 0.24, 0.2), CFrame.new(0, -0.02, -1.26), C(40, 34, 40))
		for _, x in { -0.22, 0.22 } do
			add(m, "Head", Vector3.new(0.12, 0.2, 0.12), CFrame.new(x, -0.5, -1.1), C(255, 255, 255))
		end
		for _, x in { -0.4, 0.4 } do
			add(
				m,
				"Head",
				Vector3.new(0.42, 0.55, 0.44),
				CFrame.new(x, 0.78, 0) * A(0, 180, 0),
				dark,
				"WedgePart"
			)
		end
		add(m, "UpperTorso", Vector3.new(2.5, 0.8, 1.4), CFrame.new(0, 0.6, 0.1), dark)
		add(m, "UpperTorso", Vector3.new(1.1, 1.0, 0.1), CFrame.new(0, -0.1, -0.52), cream)
		add(m, "LowerTorso", Vector3.new(0.5, 0.5, 1.5), CFrame.new(0, 0, 1.1) * A(35, 0, 0), dark)
		add(m, "LowerTorso", Vector3.new(0.4, 0.4, 0.5), CFrame.new(0, 0.62, 1.8) * A(35, 0, 0), cream)
		for _, hand in { "LeftHand", "RightHand" } do
			for i = -1, 1 do
				add(
					m,
					hand,
					Vector3.new(0.16, 0.5, 0.2),
					CFrame.new(i * 0.3, -0.3, -0.35) * A(20, 0, 0),
					C(245, 240, 230),
					"WedgePart"
				)
			end
		end
		m:ScaleTo(1.25)
		return m
	end,
	-- pale and tidy: slick hair, red eyes, fangs, a black cape with a red lining and tall collar
	en_vampire = function()
		local pale, black, red = C(226, 214, 236), C(44, 36, 58), C(206, 44, 70)
		local m = rig({ head = pale, torso = C(92, 40, 74), arms = black, legs = black })
		eyes(m, C(255, 60, 84), 0.22)
		add(m, "Head", Vector3.new(1.32, 0.34, 1.3), CFrame.new(0, 0.55, 0.06), black)
		add(m, "Head", Vector3.new(0.4, 0.4, 0.14), CFrame.new(0, 0.42, -0.6) * A(0, 0, 45), black)
		add(m, "Head", Vector3.new(0.5, 0.08, 0.1), CFrame.new(0, -0.28, -0.6), C(120, 40, 60))
		for _, x in { -0.18, 0.18 } do
			add(m, "Head", Vector3.new(0.1, 0.2, 0.1), CFrame.new(x, -0.4, -0.6), C(255, 255, 255))
		end
		add(m, "UpperTorso", Vector3.new(0.5, 0.5, 0.12), CFrame.new(0, 0.5, -0.54), C(250, 246, 255))
		add(
			m,
			"UpperTorso",
			Vector3.new(0.22, 0.22, 0.12),
			CFrame.new(0, 0.32, -0.6) * A(0, 0, 45),
			red,
			"Part",
			Enum.Material.Neon
		)
		add(m, "UpperTorso", Vector3.new(2.6, 3.9, 0.12), CFrame.new(0, -1.15, 0.85) * A(-7, 0, 0), black)
		add(m, "UpperTorso", Vector3.new(2.4, 3.7, 0.12), CFrame.new(0, -1.15, 0.76) * A(-7, 0, 0), red)
		for _, x in { -1, 1 } do
			add(
				m,
				"UpperTorso",
				Vector3.new(0.12, 1.1, 0.9),
				CFrame.new(x * 0.78, 1.15, 0.35) * A(0, 0, -x * 14),
				black
			)
		end
		add(m, "UpperTorso", Vector3.new(1.6, 1.1, 0.12), CFrame.new(0, 1.15, 0.8) * A(-8, 0, 0), red)
		m:ScaleTo(1.08)
		return m
	end,
}

-- A crystal that feeds Ashmaw's shell: our own blue crystals from the depths, with a light beating inside.
BUILD.en_crystal_heart = function()
	local m = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "HumanoidRootPart", Vector3.new(2, 2, 1), 1
	root.CanCollide = false
	root.Parent = m
	m.PrimaryPart = root
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	local found = props and props:FindFirstChild("c_blue")
	local body: BasePart
	if found and found:IsA("BasePart") then
		body = found:Clone()
		body.Size *= 5.6 / body.Size.Y
	else
		body = Instance.new("Part")
		body.Size = Vector3.new(2.4, 5.6, 2.4)
		body.Color, body.Material = C(70, 200, 255), Enum.Material.Glass
	end
	body.Name = "UpperTorso"
	body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = false, false, false, true
	body.CFrame = CFrame.new(0, body.Size.Y / 2 - 3, 0) -- its foot is on the floor: hips 2, half a root 1
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = root, body
	w.Parent = body
	body.Parent = m
	add(
		m,
		"UpperTorso",
		Vector3.one * 1.5,
		CFrame.new(0, 0.4, 0),
		C(150, 240, 255),
		"Ball",
		Enum.Material.Neon
	)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = C(90, 210, 255), 16, 2, false
	glow.Parent = body
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.AutomaticScalingEnabled = false
	hum.HipHeight = 2
	hum.Parent = m
	return m
end

-- A crown with glowing points, and light around whoever wears it.
local function crown(m: Model, metal: Color3, gem: Color3)
	local head = m:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local size = head.Size
	local r, tall = math.max(size.X, size.Z) * 0.42, size.Y * 0.22
	for i = 1, 8 do
		local turn = CFrame.Angles(0, i / 8 * 2 * math.pi, 0)
		local at = CFrame.new(0, size.Y * 0.46, 0) * turn * CFrame.new(0, 0, -r)
		add(m, "Head", Vector3.new(r * 0.86, tall, 0.14), at, metal, "Part", Enum.Material.Metal)
		if i % 2 == 0 then
			add(m, "Head", Vector3.new(0.22, tall * 1.6, 0.18), at * CFrame.new(0, tall, 0), metal)
			local jewel = Vector3.one * tall * 0.55
			add(m, "Head", jewel, at * CFrame.new(0, tall * 2, 0), gem, "Ball", Enum.Material.Neon)
		end
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = gem, 20, 1.2, false
	glow.Parent = m:FindFirstChild("UpperTorso") or head
end

local made: { [string]: Model } = {}

-- A fresh copy of the model for this enemy id (a skeleton if it has none yet). The first call for a kind waits
-- for Roblox to make its body.
-- Monsters that borrow another's body: the archer is a goblin with a bow, the Little Ooze a small Ooze Cube.
local SAME_BODY: { [string]: { as: string, scale: number, dress: ((Model) -> ())? } } = {
	-- the floor bosses (D-049) while their own models (OWN_BODY) are missing: the biggest of their kind, crowned
	en_mirror = { as = "en_vampire", scale = 1.5 },
	en_countess = {
		as = "en_vampire",
		scale = 1.5,
		dress = function(m)
			crown(m, C(196, 160, 90), C(255, 40, 72))
		end,
	},
	en_troll_king = {
		as = "en_troll",
		scale = 1.55,
		dress = function(m)
			crown(m, C(240, 190, 84), C(120, 255, 130))
		end,
	},
	en_archfiend = {
		as = "en_demon_brute",
		scale = 1.4,
		dress = function(m)
			crown(m, C(60, 40, 58), C(110, 226, 255))
		end,
	},
	en_goblin_archer = { as = "en_goblin", scale = 1 },
	en_ooze_small = { as = "en_ooze_cube", scale = 0.55 },
}

-- The bosses' own bodies (D-070). Where something glows, in the space of the sculpted chest: front is -Z.
local MARK = {
	brooch = Vector3.new(0, -0.12, -0.48),
	hill = Vector3.new(0.2, 2, 0.8),
	maw = Vector3.new(0.05, -1, -0.85),
}
local function light(m: Model, color: Color3, range: number, bright: number)
	local chest = m:FindFirstChild("UpperTorso")
	local glow = Instance.new("PointLight")
	glow.Name = "BossGlow" -- goes out while she hides, with the sparks (client/BossLimbs)
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = color, range, bright, false
	glow.Parent = chest
end

local function specks(
	m: Model,
	name: string,
	at: Vector3,
	color: Color3,
	rate: number,
	rise: number,
	size: number
)
	local chest = m:FindFirstChild("UpperTorso")
	local spot = Instance.new("Attachment")
	spot.Name = name
	spot.Position = at
	spot.Parent = chest
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Size = NumberSequence.new(size, 0)
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(rise * 0.5, rise)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Parent = spot
end

local OWN_BODY: { [string]: { scale: number, dress: (Model) -> () } } = {
	en_countess = {
		scale = 1.45,
		dress = function(m)
			-- only the real one's jewels shine: that is how to find her in the Masquerade
			local red = C(255, 40, 72)
			local ruby = CFrame.new(MARK.brooch)
			add(m, "UpperTorso", Vector3.new(0.3, 0.38, 0.16), ruby, red, "Part", Enum.Material.Neon)
			specks(m, "Jewel", MARK.brooch, red, 7, 1.5, 0.22)
			light(m, red, 20, 1.2)
		end,
	},
	en_troll_king = {
		scale = 1.5,
		dress = function(m)
			specks(m, "Spores", MARK.hill, C(120, 255, 220), 9, 1.4, 0.2)
			light(m, C(96, 235, 205), 20, 1)
		end,
	},
	en_archfiend = {
		scale = 1.35,
		dress = function(m)
			local fire = C(255, 132, 36)
			add(
				m,
				"UpperTorso",
				Vector3.new(2, 0.75, 0.5),
				CFrame.new(MARK.maw),
				fire,
				"Part",
				Enum.Material.Neon
			)
			specks(m, "Maw", MARK.maw, fire, 16, 3.5, 0.4)
			light(m, fire, 24, 1.8)
		end,
	},
	en_mirror = { scale = 1.45, dress = function() end },
}

function MonsterModels.get(id: string): Model
	local own = OWN_BODY[id]
	if own then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local folder = assets and assets:FindFirstChild("Monsters")
		local body = folder and folder:FindFirstChild(if id == "en_mirror" then "en_countess" else id)
		if body and body:IsA("Model") then
			local model = body:Clone()
			model.Name = id
			own.dress(model)
			model:ScaleTo(own.scale)
			return model
		end
	end
	local same = SAME_BODY[id]
	if same then
		local model = MonsterModels.get(same.as)
		if same.scale ~= 1 then
			model:ScaleTo(model:GetScale() * same.scale)
		end
		if same.dress then
			same.dress(model)
		end
		return model
	end
	-- our sculpted model (tools/models, D-038) when it has been uploaded
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sculpted = assets and assets:FindFirstChild("Monsters")
	local found = sculpted and sculpted:FindFirstChild(id)
	if found and found:IsA("Model") then
		return found:Clone()
	end
	local build = BUILD[id] or BUILD.en_hollowed
	local source = made[id]
	if source == nil then
		source = build()
		made[id] = source
	end
	return source:Clone()
end

return MonsterModels
