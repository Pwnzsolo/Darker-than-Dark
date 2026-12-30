--!strict
-- What the floor bosses have besides an ordinary body (D-070): Velmora's wings and Ashmaw's belly jaw. They follow what
-- the boss is doing (its Act attribute, from BossService). WeaponVisuals poses the rest of the body. Cosmetic.
local RunService = game:GetService("RunService")

local BossLimbs = {}

type Limb = { joint: Motor6D, side: number, current: CFrame }
type Body = { wings: { Limb }, jaw: Limb?, glow: { any }, hiding: boolean? }

local bodies: { [Model]: Body } = {}

local BOSSES: { [string]: boolean } =
	{ en_countess = true, en_troll_king = true, en_archfiend = true, en_mirror = true }

-- Degrees: how far up, how far folded back, how far it beats up and down, how many beats a second.
local WINGS: { [string]: { number } } = {
	asleep = { -8, 48, 2, 0.2 },
	fight = { 6, 8, 9, 0.7 },
	rush = { 24, 52, 0, 0 },
	mirror = { -4, 38, 2, 0.2 }, -- the false ones too, so nothing gives her away but her jewels
	exposed = { -34, 24, 3, 0.8 },
	cast = { 26, -14, 5, 1.6 },
}
-- Degrees: how far it hangs open, and how much it moves while it breathes.
local JAW: { [string]: { number } } = {
	fight = { 3, 2 },
	exposed = { 36, 4 },
	beam = { 34, 3 },
	cast_beam = { 24, 5 },
	cast_ring = { 20, 2 },
	cast_slam = { 22, 3 },
	cast_shell = { 16, 2 },
}

local function limb(m: Model, name: string, side: number): Limb?
	local part = m:FindFirstChild(name)
	local j = part and part:FindFirstChildOfClass("Motor6D")
	return if j then { joint = j, side = side, current = CFrame.identity } else nil
end

local function add(m: Model)
	m:WaitForChild("UpperTorso", 10)
	task.wait() -- its limbs come with the rest of it
	local body: Body = { wings = {}, jaw = limb(m, "Jaw", 1), glow = {}, hiding = nil }
	for name, side in { LeftWing = 1, RightWing = -1 } :: { [string]: number } do
		local wing = limb(m, name, side)
		if wing then
			table.insert(body.wings, wing)
		end
	end
	for _, d in m:GetDescendants() do
		if d.Name == "BossGlow" or d:IsA("ParticleEmitter") then
			table.insert(body.glow, d)
		end
	end
	bodies[m] = body
	m.Destroying:Connect(function()
		bodies[m] = nil
	end)
end

local function step(dt: number)
	local now = workspace:GetServerTimeNow() % 1000
	for m, body in bodies do
		local act = (m:GetAttribute("Act") :: string?) or "asleep"
		if m:GetAttribute("Monster") == "en_mirror" then
			act = "mirror"
		end
		local casting = string.sub(act, 1, 5) == "cast_"
		local w = WINGS[act] or (if casting then WINGS.cast else WINGS.fight)
		local up = math.rad(w[1] + w[3] * math.sin(now * w[4] * 2 * math.pi))
		for _, wing in body.wings do
			local goal = CFrame.Angles(0, wing.side * math.rad(w[2]), -wing.side * up)
			wing.current = wing.current:Lerp(goal, math.min(1, dt * 9))
		end
		local jaw = body.jaw
		if jaw then
			local j = JAW[act] or JAW.fight
			local goal = CFrame.Angles(-math.rad(j[1] + j[2] * math.sin(now * 5)), 0, 0)
			jaw.current = jaw.current:Lerp(goal, math.min(1, dt * 12))
		end
		local hiding = m:GetAttribute("Hiding") == true
		if hiding ~= body.hiding then
			body.hiding = hiding
			for _, g in body.glow do
				g.Enabled = not hiding
			end
		end
	end
end

-- Joints hold only when written inside the simulation step, as in WeaponVisuals. The glow can't be switched in there.
local function applyJoints()
	for _, body in bodies do
		for _, wing in body.wings do
			wing.joint.Transform = wing.current
		end
		if body.jaw then
			body.jaw.joint.Transform = body.jaw.current
		end
	end
end

function BossLimbs.start()
	local function maybe(inst: Instance)
		if inst:IsA("Model") and BOSSES[(inst:GetAttribute("Monster") :: string?) or ""] then
			task.spawn(add, inst)
		end
	end
	workspace.ChildAdded:Connect(maybe)
	for _, inst in workspace:GetChildren() do
		maybe(inst)
	end
	RunService.PreSimulation:Connect(step)
	local ok = pcall(function()
		(RunService :: any):BindToSimulation(function()
			applyJoints()
		end)
	end)
	if not ok then
		RunService.PreSimulation:Connect(applyJoints)
	end
end

return BossLimbs
