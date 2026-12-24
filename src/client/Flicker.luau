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
	-- Shadow-casting lights are the main frame cost, and the first few cost the most: only the
	-- nearest few big lights cast shadows. A light already casting keeps it until it drops out of
	-- the nearest MAX + 1, so shadows don't flicker on and off at the boundary.
	local MAX_SHADOW_LIGHTS = 2
	local nextShadowCheck = 0
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		if t >= nextShadowCheck then
			nextShadowCheck = t + 0.25
			local cam = (workspace.CurrentCamera :: Camera).CFrame.Position
			local list = {}
			for light in base do
				local p = light.Parent
				if light:GetAttribute("CastsShadow") and p and p:IsA("BasePart") then
					table.insert(list, { light = light, d = (p.Position - cam).Magnitude })
				end
			end
			table.sort(list, function(a, b)
				return a.d < b.d
			end)
			local on = 0
			for rank, e in list do
				local want = rank <= MAX_SHADOW_LIGHTS
					or (e.light.Shadows and rank <= MAX_SHADOW_LIGHTS + 1 and on < MAX_SHADOW_LIGHTS + 1)
				if want then
					on += 1
				end
				if e.light.Shadows ~= want then
					e.light.Shadows = want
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
