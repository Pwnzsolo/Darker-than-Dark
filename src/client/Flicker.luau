--!strict
-- Flame flicker for every light tagged "Flicker" (and carried torches). Cosmetic, client only.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Flicker = {}
local base: { [PointLight]: number } = {}
local seeds: { [PointLight]: number } = {}
local count = 0

local function add(inst: Instance)
	if inst:IsA("PointLight") then
		base[inst] = inst.Brightness
		count += 1
		seeds[inst] = count * 1.37
	end
end

function Flicker.start()
	for _, l in CollectionService:GetTagged("Flicker") do
		add(l)
	end
	CollectionService:GetInstanceAddedSignal("Flicker"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Flicker"):Connect(function(inst)
		base[inst :: any] = nil
	end)
	workspace.DescendantAdded:Connect(function(inst)
		if inst.Name == "TorchLight" then
			add(inst)
		end
	end)
	-- Shadows only on big lights near the camera: shadow-casting lights are the main frame cost.
	local SHADOW_RANGE = 70
	local nextShadowCheck = 0
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		if t >= nextShadowCheck then
			nextShadowCheck = t + 0.25
			local cam = (workspace.CurrentCamera :: Camera).CFrame.Position
			for light in base do
				if light:GetAttribute("CastsShadow") then
					local p = light.Parent
					local near = p ~= nil
						and p:IsA("BasePart")
						and (p.Position - cam).Magnitude < SHADOW_RANGE
					if light.Shadows ~= near then
						light.Shadows = near
					end
				end
			end
		end
		for light, b in base do
			if light.Parent then
				local seed = seeds[light] or 0
				local n = math.noise(t * 6 + seed, seed) * 0.5 + math.noise(t * 17 + seed, 3) * 0.2
				local amount = light:GetAttribute("Flicker")
				light.Brightness = b * (1 + n * (if type(amount) == "number" then amount else 0.35))
			else
				base[light] = nil
				seeds[light] = nil
			end
		end
	end)
end

return Flicker
