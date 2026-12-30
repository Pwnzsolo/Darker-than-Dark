--!strict
-- Flame flicker for every light tagged "Flicker" (and carried torches). Cosmetic, client only.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ShadowBudget = require(ReplicatedStorage:WaitForChild("Shared").Core.ShadowBudget)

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

-- Monsters whose shadows are switched off, with the parts to switch back on.
local shadowless: { [Model]: { BasePart } } = {}

-- Only the monsters nearest the camera cast shadows: each one is redrawn into every shadow map near it.
local function limitMonsterShadows(cam: Vector3, limit: number)
	for m in shadowless do
		if not m.Parent then
			shadowless[m] = nil
		end
	end
	local near: { { model: Model, d: number } } = {}
	for _, m in workspace:GetChildren() do
		local kind = m:GetAttribute("Monster")
		-- Lampwraiths never cast shadows, so they must not use up a place
		if m:IsA("Model") and kind and kind ~= "en_lampwraith" then
			table.insert(near, { model = m, d = (m:GetPivot().Position - cam).Magnitude })
		end
	end
	table.sort(near, function(a: { model: Model, d: number }, b: { model: Model, d: number }): boolean
		return a.d < b.d
	end)
	for rank, e in near do
		local off = shadowless[e.model]
		if rank > limit and not off then
			local parts: { BasePart } = {}
			for _, p in e.model:GetDescendants() do
				if p:IsA("BasePart") and p.CastShadow then
					p.CastShadow = false
					table.insert(parts, p)
				end
			end
			-- a model still streaming in has no parts yet: look again next time
			if #parts > 0 then
				shadowless[e.model] = parts
			end
		elseif rank <= limit and off then
			for _, p in off do
				p.CastShadow = true
			end
			shadowless[e.model] = nil
		end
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
	-- ShadowBudget lowers the count, and how many monsters cast, on devices that can't keep up.
	local budget = ShadowBudget.new()
	local FILL_RANGE = 50
	local FLICKER_RANGE = 90
	local nextShadowCheck = 0
	local near: { Light } = {} -- the ones that flicker; further off nobody can tell, and every change costs a little
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		local level = ShadowBudget.LEVELS[ShadowBudget.step(budget, dt)]
		if t >= nextShadowCheck then
			nextShadowCheck = t + 0.25
			local cam = (workspace.CurrentCamera :: Camera).CFrame.Position
			local list: { { light: Light, d: number } } = {}
			table.clear(near)
			for light in base do
				local p = light.Parent
				if not p then
					base[light], seeds[light] = nil, nil
				elseif p:IsA("BasePart") then
					local d = (p.Position - cam).Magnitude
					if d < FLICKER_RANGE then
						table.insert(near, light)
					end
					if light:GetAttribute("CastsShadow") then
						table.insert(list, { light = light, d = d })
					end
				end
			end
			table.sort(list, function(a: { light: Light, d: number }, b: { light: Light, d: number }): boolean
				return a.d < b.d
			end)
			-- room fills: only the rooms around the camera need one (each costs a few frames)
			for _, fill in CollectionService:GetTagged("RoomFill") do
				local l = fill:FindFirstChild("Fill")
				if fill:IsA("BasePart") and l and l:IsA("Light") then
					-- "Out": somebody put out the lamp it belongs to (LightService)
					local near = (fill.Position - cam).Magnitude < FILL_RANGE and not fill:GetAttribute("Out")
					if l.Enabled ~= near then
						l.Enabled = near
					end
				end
			end
			limitMonsterShadows(cam, level.monsters)
			for rank, e in list do
				local want = rank <= level.lights
				if e.light.Shadows ~= want then
					e.light.Shadows = want
				end
			end
		end
		for _, light in near do
			local b = base[light]
			if b and light.Parent then
				local seed = seeds[light] or 0
				local n = math.noise(t * 6 + seed, seed) * 0.5 + math.noise(t * 17 + seed, 3) * 0.2
				local amount = light:GetAttribute("Flicker")
				light.Brightness = b * (1 + n * (if type(amount) == "number" then amount else 0.35))
			end
		end
	end)
end

return Flicker
