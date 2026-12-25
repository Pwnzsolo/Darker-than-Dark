--!strict
-- Lamps and fires that players put out and light again, to hide in the dark or to see who does. Works on every fixture
-- tagged "LightFixture" (Shared/Lights: what burns; crystals and lava can't be put out). The prompt sits on the
-- fixture, and the client only shows the one the player looks at (client/Reach). Lampwraiths use `set` as well.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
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
		LightService.set(fixture, not LightService.isLit(fixture))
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

function LightService.start()
	for _, inst in CollectionService:GetTagged("LightFixture") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("LightFixture"):Connect(add)
end

return LightService
