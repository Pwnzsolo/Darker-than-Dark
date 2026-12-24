--!strict
-- Flame flicker for every light tagged "Flicker" (and carried torches). Cosmetic, client only.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Flicker = {}
local base: { [Light]: number } = {}
local seeds: { [Light]: number } = {}
local count = 0

local function add(inst: Instance)
	if inst:IsA("Light") then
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
	-- nearest few big lights cast shadows. Switches mostly happen out of view (measured on the laptop).
	local MAX_SHADOW_LIGHTS = 2
	local FILL_RANGE = 50
	local nextShadowCheck = 0
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		if t >= nextShadowCheck then
			nextShadowCheck = t + 0.25
			local cam = (workspace.CurrentCamera :: Camera).CFrame.Position
			local list: { { light: Light, d: number } } = {}
			for light in base do
				local p = light.Parent
				if light:GetAttribute("CastsShadow") and p and p:IsA("BasePart") then
					table.insert(list, { light = light, d = (p.Position - cam).Magnitude })
				end
			end
			table.sort(list, function(a: { light: Light, d: number }, b: { light: Light, d: number }): boolean
				return a.d < b.d
			end)
			-- room fills: only the rooms around the camera need one (each costs a few frames)
			for _, fill in CollectionService:GetTagged("RoomFill") do
				local l = fill:FindFirstChild("Fill")
				if fill:IsA("BasePart") and l and l:IsA("Light") then
					local near = (fill.Position - cam).Magnitude < FILL_RANGE
					if l.Enabled ~= near then
						l.Enabled = near
					end
				end
			end
			for rank, e in list do
				local want = rank <= MAX_SHADOW_LIGHTS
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
