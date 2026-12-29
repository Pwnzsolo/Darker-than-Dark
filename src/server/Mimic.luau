--!strict
-- A chest with teeth. It has the proportions of Greybox's large chest, so the change from one to the other is seen as
-- the chest waking up. The lid turns about the Motor6D "LidHinge", which each client moves (client/PerilFx).
local C = Color3.fromRGB
local M = Enum.Material

local W, H, D = 4.6, 2.4, 2.8 -- the large chest (Greybox)
local FOOT = 0.7 -- it stands on feet once awake

local function build(): Model
	local model = Instance.new("Model")
	model.Name = "Mimic"
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "HumanoidRootPart", Vector3.new(2, 2, 1), 1
	root.CanCollide = false
	root.CFrame = CFrame.new(0, 2, 0)
	root.Parent = model

	local function part(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.Parent = model
		return p
	end
	local function on(host: BasePart, p: BasePart)
		p.CanQuery, p.CanTouch, p.Massless = false, false, true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = host, p
		w.Parent = p
	end
	local function joint(name: string, host: BasePart, p: BasePart, at: CFrame)
		local j = Instance.new("Motor6D")
		j.Name, j.Part0, j.Part1 = name, host, p
		j.C0, j.C1 = host.CFrame:ToObjectSpace(at), p.CFrame:ToObjectSpace(at)
		j.Parent = p
	end

	local wood, iron, gum = C(150, 74, 150), C(240, 190, 84), C(126, 32, 58)
	local base = CFrame.new(0, FOOT, 0)
	-- "Wood" is painted like the chest it was (ChestService)
	local body = part("Wood", Vector3.new(W, H, D), base * CFrame.new(0, H / 2, 0), wood, M.WoodPlanks)
	joint("Root", root, body, root.CFrame)
	local lid = part(
		"Wood",
		Vector3.new(W, D * 0.9, D),
		base * CFrame.new(0, H, 0),
		wood,
		M.WoodPlanks,
		Enum.PartType.Cylinder
	)
	joint("LidHinge", body, lid, base * CFrame.new(0, H, D / 2))

	for _, x in { -W / 2 + 0.35, 0, W / 2 - 0.35 } do
		on(
			body,
			part("Band", Vector3.new(0.22, H + 0.06, D + 0.08), base * CFrame.new(x, H / 2, 0), iron, M.Metal)
		)
		on(
			lid,
			part(
				"Band",
				Vector3.new(0.22, D * 0.92, D * 1.02),
				base * CFrame.new(x, H, 0),
				iron,
				M.Metal,
				Enum.PartType.Cylinder
			)
		)
	end
	-- the mouth: gums along the rim, dark inside
	on(
		body,
		part(
			"Gum",
			Vector3.new(W - 0.3, 0.3, D - 0.3),
			base * CFrame.new(0, H - 0.02, 0),
			gum,
			M.SmoothPlastic
		)
	)
	on(
		body,
		part(
			"Maw",
			Vector3.new(W - 0.9, 0.34, D - 0.9),
			base * CFrame.new(0, H, 0),
			C(34, 10, 24),
			M.SmoothPlastic
		)
	)
	on(
		lid,
		part(
			"Gum",
			Vector3.new(W - 0.3, 0.3, D - 0.3),
			base * CFrame.new(0, H + 0.08, 0),
			gum,
			M.SmoothPlastic
		)
	)

	local ivory = C(248, 240, 216)
	local function tooth(host: BasePart, x: number, z: number, long: number, down: boolean, turn: number)
		local w = Instance.new("CornerWedgePart")
		w.Name = "Tooth"
		w.Size = Vector3.new(0.42, long, 0.36)
		w.Color, w.Material = ivory, M.SmoothPlastic
		w.CanCollide = false
		w.CFrame = base
			* CFrame.new(x, H + (if down then 0.1 - long / 2 else long / 2 - 0.05), z)
			* CFrame.Angles(0, turn, 0)
			* CFrame.Angles(0, 0, if down then math.pi else 0)
		w.Parent = model
		on(host, w)
	end
	local n = 7
	for i = 1, n do
		local x = (i - (n + 1) / 2) * (W - 0.7) / (n - 1)
		local fang = i == 2 or i == n - 1
		tooth(lid, x, -D / 2 + 0.16, if fang then 1.15 else 0.7, true, 0)
		if i < n then
			tooth(body, x + 0.32, -D / 2 + 0.3, 0.6, false, 0)
		end
	end
	for _, side in { -1, 1 } do
		for i = 1, 3 do
			tooth(lid, side * (W / 2 - 0.2), -D / 2 + 0.3 + i * 0.6, 0.55, true, math.rad(90))
			tooth(body, side * (W / 2 - 0.3), -D / 2 + 0.1 + i * 0.6, 0.45, false, math.rad(90))
		end
	end

	-- a long tongue over the front, and what is left of the lock hanging from it
	local pink = C(232, 88, 116)
	local roots = CFrame.new(0.3, FOOT + H + 0.16, -0.2)
	for i, s in { { 1.3, 0, 0 }, { 1.2, -0.12, 14 }, { 1.05, -0.62, 62 }, { 0.8, -1.35, 84 } } do
		local wide, y, turn = s[1], s[2], s[3]
		on(
			body,
			part(
				"Tongue",
				Vector3.new(wide, 0.24, 0.95),
				roots
					* CFrame.new(0, y, -(math.min(i, 3) - 1) * 0.72 - 0.3)
					* CFrame.Angles(math.rad(-turn), 0, 0),
				pink:Lerp(gum, (4 - i) * 0.12),
				M.SmoothPlastic
			)
		)
	end

	-- two eyes that push up through the lid
	for _, side in { -1, 1 } do
		local at = base * CFrame.new(side * 0.95, H + D * 0.42, -0.62)
		on(lid, part("Eye", Vector3.one * 1.05, at, C(255, 226, 96), M.Neon, Enum.PartType.Ball))
		on(
			lid,
			part(
				"Pupil",
				Vector3.new(0.16, 0.62, 0.16),
				at * CFrame.new(-side * 0.06, 0, -0.48),
				C(30, 14, 34),
				M.SmoothPlastic
			)
		)
		on(
			lid,
			part(
				"Wood",
				Vector3.new(1.25, 0.34, 1.1),
				at * CFrame.new(0, 0.42, 0) * CFrame.Angles(math.rad(-16), 0, side * math.rad(20)),
				wood,
				M.WoodPlanks
			)
		)
	end

	-- clawed feet
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local at = CFrame.new(x * (W / 2 - 0.5), 0.35, z * (D / 2 - 0.4))
			on(body, part("Paw", Vector3.new(0.9, FOOT, 1), at, gum:Lerp(wood, 0.4), M.SmoothPlastic))
			for toe = -1, 1 do
				on(
					body,
					part(
						"Claw",
						Vector3.new(0.2, 0.24, 0.45),
						at * CFrame.new(toe * 0.28, -0.2, -0.6),
						ivory,
						M.SmoothPlastic
					)
				)
			end
		end
	end

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.AutomaticScalingEnabled = false
	hum.HipHeight = 1 -- the root's underside is this far above the floor
	hum.Parent = model
	model.PrimaryPart = root
	return model
end

return build
