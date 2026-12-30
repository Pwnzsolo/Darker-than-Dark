--!strict
-- Tells the server which point in the world the crosshair is on, so arrows and spells go where the player aims.
-- The server only takes it as a direction: how far and through what is up to it (AbilityService).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)

local Aim = {}
local player = Players.LocalPlayer
local FAR = 220 -- studs
local EVERY = 1 / 15

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude

-- The point under the crosshair, looking past what stands between the camera and the character.
function Aim.point(): Vector3?
	local cam = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (cam and character and root and root:IsA("BasePart")) then
		return nil
	end
	local skip: { Instance } = { character, cam }
	for _, name in { "Projectiles", "ImpactFx", "SpellFx" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(skip, folder)
		end
	end
	-- a Necromancer aims past their own servants, or every spell would land at their backs
	for _, servant in CollectionService:GetTagged("Servant") do
		if servant:GetAttribute("MasterId") == player.UserId then
			table.insert(skip, servant)
		end
	end
	ray.FilterDescendantsInstances = skip
	local look = cam.CFrame.LookVector
	local from = cam.CFrame.Position + look * math.max(0, (root.Position - cam.CFrame.Position):Dot(look))
	local hit = workspace:Raycast(from, look * FAR, ray)
	return if hit then hit.Position else from + look * FAR
end

function Aim.start()
	local last, sent = 0, Vector3.zero
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < EVERY or player:GetAttribute("Place") ~= "raid" then
			return
		end
		last = now
		local at = Aim.point()
		if at and (at - sent).Magnitude > 0.2 then
			sent = at
			Net.get("Aim"):FireServer(at)
		end
	end)
end

return Aim
