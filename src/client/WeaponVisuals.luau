--!strict
-- Greybox swing telegraphs for every character, driven by the server's CombatPhase attributes.
-- No animation assets yet (D-023), so a blade part is posed per phase: raised in wind-up (readable
-- from the front), swept during active, lowered in recovery, held across the body when blocking.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local WeaponVisuals = {}
local blades: { [Model]: { part: BasePart, weld: Weld } } = {}

local POSES = {
	idle = CFrame.new(0, -1, -1.6) * CFrame.Angles(math.rad(-80), 0, 0),
	block = CFrame.new(-0.6, 0.2, -1.2)
		* CFrame.Angles(0, 0, math.rad(90))
		* CFrame.Angles(math.rad(-90), 0, 0),
	windup_left = CFrame.new(1.2, 1.2, 0.4) * CFrame.Angles(math.rad(30), 0, math.rad(-60)),
	windup_right = CFrame.new(-0.8, 1.2, 0.4) * CFrame.Angles(math.rad(30), 0, math.rad(60)),
	windup_overhead = CFrame.new(0, 2.2, 0.6) * CFrame.Angles(math.rad(40), 0, 0),
	active_left = CFrame.new(-1.6, 0, -2) * CFrame.Angles(math.rad(-90), math.rad(60), 0),
	active_right = CFrame.new(1.6, 0, -2) * CFrame.Angles(math.rad(-90), math.rad(-60), 0),
	active_overhead = CFrame.new(0, -0.5, -2.4) * CFrame.Angles(math.rad(-120), 0, 0),
	recovery = CFrame.new(0.4, -1.2, -1.4) * CFrame.Angles(math.rad(-100), 0, 0),
	stagger = CFrame.new(0.8, -1.4, 0.2) * CFrame.Angles(math.rad(-150), 0, 0),
}

local function attach(character: Model)
	local arm = character:WaitForChild("RightHand", 5) or character:FindFirstChild("Right Arm")
	if not arm or not arm:IsA("BasePart") then
		return
	end
	local blade = Instance.new("Part")
	blade.Name = "GreyboxBlade"
	blade.Size = Vector3.new(0.25, 0.1, 3.6)
	blade.Color = Color3.fromRGB(170, 170, 180)
	blade.Material = Enum.Material.Metal
	blade.CanCollide = false
	blade.CanQuery = false
	blade.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = arm
	weld.Part1 = blade
	weld.C0 = POSES.idle
	weld.Parent = blade
	blade.Parent = character
	blades[character] = { part = blade, weld = weld }
	character.Destroying:Connect(function()
		blades[character] = nil
	end)
end

local function poseFor(m: Model): CFrame
	local phase = m:GetAttribute("CombatPhase") or "idle"
	local dir = m:GetAttribute("SwingDir") or "left"
	if m:GetAttribute("Blocking") then
		return POSES.block
	elseif phase == "windup" or phase == "active" then
		return POSES[phase .. "_" .. dir] or POSES.idle
	end
	return POSES[phase] or POSES.idle
end

function WeaponVisuals.start()
	local function watch(p: Player)
		p.CharacterAdded:Connect(attach)
		if p.Character then
			task.spawn(attach, p.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	local function monster(inst: Instance)
		if inst:IsA("Model") and inst:GetAttribute("Monster") then
			task.spawn(attach, inst)
		end
	end
	workspace.ChildAdded:Connect(monster)
	for _, inst in workspace:GetChildren() do
		monster(inst)
	end
	RunService.RenderStepped:Connect(function(dt)
		local alpha = math.min(1, dt * 18)
		for m, b in blades do
			b.weld.C0 = b.weld.C0:Lerp(poseFor(m), alpha)
		end
	end)
end

-- Monsters can use the same telegraphs.
WeaponVisuals.attach = attach

return WeaponVisuals
