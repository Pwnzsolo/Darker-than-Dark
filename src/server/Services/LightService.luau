--!strict
-- Lamps and fires that players put out and light again, to hide in the dark or to see who does. Works on every fixture
-- tagged "LightFixture" (Shared/Lights: what burns; crystals and lava can't be put out). The prompt sits on the
-- fixture, and the client only shows the one the player looks at (client/Reach). Lampwraiths use `set` as well.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Config = require(Shared.Config)
local AbilityService = require(script.Parent.AbilityService)
local Combatants = require(script.Parent.Combatants)
local RaidPlayers = require(script.Parent.RaidPlayers)

local LightService = {}
local prompts: { [Instance]: ProximityPrompt } = {}
local lit: { [Instance]: boolean } = {}

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
sight.RespectCanCollide = true

-- A room's soft fill light belongs to the lamp on its ceiling. The client switches fills (client/Flicker).
local function fillUnder(fixture: Model, out: boolean)
	local at = fixture:GetPivot().Position * Vector3.new(1, 0, 1)
	for _, fill in CollectionService:GetTagged("RoomFill") do
		if fill:IsA("BasePart") and (fill.Position * Vector3.new(1, 0, 1) - at).Magnitude < 10 then
			fill:SetAttribute("Out", out)
			return
		end
	end
end

function LightService.isLit(fixture: Instance): boolean
	return lit[fixture] ~= false
end

function LightService.set(fixture: Model, on: boolean)
	if LightService.isLit(fixture) == on then
		return
	end
	lit[fixture] = on
	fixture:SetAttribute("Out", not on)
	for _, d in fixture:GetDescendants() do
		if d:IsA("Light") then
			d.Enabled = on
			-- a dark lamp must not use up one of the few shadows (client/Flicker)
			if not on then
				d:SetAttribute("CouldCast", d:GetAttribute("CastsShadow"))
				d:SetAttribute("CastsShadow", false)
			else
				d:SetAttribute("CastsShadow", d:GetAttribute("CouldCast"))
			end
		elseif d:IsA("BasePart") and d.Name == "Flame" then
			if not on then
				d:SetAttribute("LitTransparency", d.Transparency)
			end
			d.Transparency = if on then (d:GetAttribute("LitTransparency") :: number?) or 0 else 1
		elseif d:IsA("ParticleEmitter") then
			if not on then
				d:SetAttribute("WasOn", d.Enabled) -- some palettes have no smoke
			end
			d.Enabled = on and d:GetAttribute("WasOn") ~= false
		elseif d:IsA("Sound") then
			if on then
				d:Play()
			else
				d:Stop()
			end
		end
	end
	if fixture:GetAttribute("Mount") == "ceiling" then
		fillUnder(fixture, not on)
	end
	local pp = prompts[fixture]
	if pp then
		pp.ActionText = if on then "Put out" else "Light"
		pp.HoldDuration = if on then 0 else Config.LightRelightS
	end
end

-- Near enough, and nothing solid between the player and the fixture.
local function reaches(player: Player, spot: BasePart): boolean
	local rp = RaidPlayers.get(player)
	local c = rp and rp.combatant
	local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (rp and c and root) or rp.state ~= "alive" then
		return false
	end
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	local way = spot.Position - eye
	if way.Magnitude > Config.LightReach + 3 then
		return false
	end
	sight.FilterDescendantsInstances = { c.model, spot.Parent :: Instance }
	local hit = workspace:Raycast(eye, way * math.max(0, 1 - 1.5 / way.Magnitude), sight) -- stops short of its own wall
	return hit == nil or (hit.Position - spot.Position).Magnitude < 3
end

local function toggle(player: Player, fixture: Model, spot: BasePart)
	if reaches(player, spot) then
		local on = not LightService.isLit(fixture)
		LightService.set(fixture, on)
		Audio.play(if on then "lamp_light" else "lamp_out", spot)
	end
end

local spots: { [Instance]: BasePart } = {}

local function add(inst: Instance)
	if not inst:IsA("Model") or prompts[inst] then
		return
	end
	local fixture = inst :: Model
	local flame = fixture:FindFirstChild("Flame", true)
	local spot = Instance.new("Part")
	spot.Name = "Switch"
	spot.Anchored = true
	spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = false, false, false, false
	spot.Transparency = 1
	spot.Size = Vector3.one * 0.2
	spot.CFrame = if flame and flame:IsA("BasePart")
		then CFrame.new(flame.Position)
		else CFrame.new(fixture:GetPivot().Position)
	if fixture:GetAttribute("Mount") == "ceiling" then
		spot.CFrame = CFrame.new(fixture:GetPivot().Position - Vector3.new(0, 3.5, 0)) -- the middle of it, not one candle
	end
	spot.Parent = fixture
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Put out"
	pp.ObjectText = "Light"
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 0
	pp.MaxActivationDistance = Config.LightReach
	pp.RequiresLineOfSight = false
	pp.Parent = spot
	prompts[fixture], spots[fixture] = pp, spot
	pp.Triggered:Connect(function(player)
		toggle(player, fixture, spot)
	end)
	CollectionService:AddTag(pp, "LightPrompt")
	fixture.Destroying:Connect(function()
		prompts[fixture], spots[fixture], lit[fixture] = nil, nil, nil
	end)
end

-- A tap on a lamp on a touch screen. Returns true if `inst` is one.
function LightService.tapped(player: Player, inst: Instance): boolean
	local spot = spots[inst]
	if spot then
		toggle(player, inst :: Model, spot)
	end
	return spot ~= nil
end

-- The nearest lit lamp within `studs` that can be seen from here, and where its flame is.
local function lampNear(from: Vector3, studs: number): (Model?, Vector3?)
	local best: Model?, bestAt: Vector3?, bestD = nil, nil, studs
	local bodies: { Instance } = {}
	for model in Combatants.all() do
		table.insert(bodies, model)
	end
	for fixture, spot in spots do
		local way = spot.Position - from
		if way.Magnitude <= bestD and LightService.isLit(fixture) then
			local filter = table.clone(bodies)
			table.insert(filter, fixture)
			sight.FilterDescendantsInstances = filter
			if
				workspace:Raycast(from, way * math.max(0, 1 - 1 / math.max(way.Magnitude, 1)), sight) == nil
			then
				best, bestAt, bestD = fixture :: Model, spot.Position, way.Magnitude
			end
		end
	end
	return best, bestAt
end

-- Nightfall: every lamp and carried torch around goes out for some seconds, through walls too. Lamps that were
-- lit come back by themselves unless someone has seen to them since.
local function snuffArea(at: Vector3, studs: number, seconds: number, by: Model)
	local dark: { Model } = {}
	for fixture, spot in spots do
		if (spot.Position - at).Magnitude <= studs and LightService.isLit(fixture) then
			table.insert(dark, fixture :: Model)
		end
	end
	task.defer(function() -- not inside the simulation step
		for _, fixture in dark do
			LightService.set(fixture, false)
		end
		for _, c in Combatants.all() do
			local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if c.player and c.model ~= by and root and (root.Position - at).Magnitude <= studs then
				RaidPlayers.snuff(c.model, seconds)
			end
		end
		task.wait(seconds)
		for _, fixture in dark do
			if fixture.Parent then
				LightService.set(fixture, true)
			end
		end
	end)
end

function LightService.start()
	AbilityService.lampNear = lampNear
	AbilityService.snuffArea = snuffArea
	AbilityService.snuffLamp = function(fixture)
		task.defer(LightService.set, fixture, false)
	end
	for _, inst in CollectionService:GetTagged("LightFixture") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("LightFixture"):Connect(add)
end

return LightService
