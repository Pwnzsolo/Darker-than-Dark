--!strict
-- Daylight in the village, darkness in the dungeon. The server sets the dungeon's lighting
-- (Greybox); in town (player attribute Place = "town") this client eases to a warm afternoon and
-- back again when entering the dungeon. Local only: each player sees the lighting of where they are.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SeasonFloors = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SeasonFloors"))

local Ambience = {}

type Look = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	EnvironmentDiffuseScale: number,
	EnvironmentSpecularScale: number,
	atmosphere: { Density: number, Color: Color3, Decay: Color3, Haze: number, Glare: number }?,
	grade: { Contrast: number, Saturation: number, TintColor: Color3 }?,
	bloom: { Intensity: number, Threshold: number }?,
}

local TOWN: Look = {
	ClockTime = 15.5,
	Brightness = 2.4,
	Ambient = Color3.fromRGB(108, 106, 114),
	OutdoorAmbient = Color3.fromRGB(140, 142, 152),
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 1,
	atmosphere = {
		Density = 0.24,
		Color = Color3.fromRGB(206, 224, 240),
		Decay = Color3.fromRGB(140, 164, 200),
		Haze = 0.6,
		Glare = 0.1,
	},
	grade = { Contrast = 0.06, Saturation = 0.08, TintColor = Color3.fromRGB(255, 250, 242) },
	bloom = { Intensity = 0.4, Threshold = 2 },
}

local dungeon: Look? = nil
local ARRIVAL_S = 14 -- how long a floor starts with extra ambient light

local function capture(): Look
	local a = Lighting:FindFirstChildOfClass("Atmosphere")
	local g = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local b = Lighting:FindFirstChildOfClass("BloomEffect")
	return {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		atmosphere = a
			and { Density = a.Density, Color = a.Color, Decay = a.Decay, Haze = a.Haze, Glare = a.Glare },
		grade = g and { Contrast = g.Contrast, Saturation = g.Saturation, TintColor = g.TintColor },
		bloom = b and { Intensity = b.Intensity, Threshold = b.Threshold },
	}
end

-- The dungeon's lighting in one floor's own colours.
local function onFloor(base: Look, floor: number): Look
	local info = SeasonFloors.now(floor)
	if not info then
		return base
	end
	local look = table.clone(base)
	look.Ambient, look.OutdoorAmbient = info.ambient, info.ambient
	if base.atmosphere then
		local a = table.clone(base.atmosphere)
		a.Color, a.Decay = info.haze, info.haze
		look.atmosphere = a
	end
	return look
end

local function apply(look: Look, seconds: number)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
	-- the clock jumps (tweening it would sweep the sun through the sky)
	Lighting.ClockTime = look.ClockTime
	TweenService:Create(Lighting, info, {
		Brightness = look.Brightness,
		Ambient = look.Ambient,
		OutdoorAmbient = look.OutdoorAmbient,
		EnvironmentDiffuseScale = look.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = look.EnvironmentSpecularScale,
	}):Play()
	local a = Lighting:FindFirstChildOfClass("Atmosphere")
	if a and look.atmosphere then
		TweenService:Create(a, info, look.atmosphere :: any):Play()
	end
	local g = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if g and look.grade then
		TweenService:Create(g, info, look.grade :: any):Play()
	end
	local b = Lighting:FindFirstChildOfClass("BloomEffect")
	if b and look.bloom then
		TweenService:Create(b, info, look.bloom :: any):Play()
	end
end

function Ambience.start()
	local player = Players.LocalPlayer
	local current: string? = nil
	local function update()
		local place = player:GetAttribute("Place") :: string?
		local floor = (player:GetAttribute("Floor") :: number?) or 1
		if place == "raid" then
			place = "raid" .. floor
		end
		if place == current then
			return
		end
		if dungeon == nil then
			dungeon = capture() -- the server's dungeon lighting, before we change anything
		end
		local first = current == nil
		current = place
		local look = if place == "town" then TOWN else onFloor(dungeon :: Look, floor)
		if place ~= "town" then
			-- Roblox needs 10 to 15 s to light the rooms after the jump from town (T-046); until then only the
			-- ambient light shows, so it starts brighter and settles once the lamps have taken over
			local arrival = table.clone(look)
			arrival.Ambient = look.Ambient:Lerp(Color3.new(1, 1, 1), 0.5)
			arrival.OutdoorAmbient = arrival.Ambient
			apply(arrival, 0)
			task.delay(ARRIVAL_S, function()
				if current == place then
					apply(look, 2.5)
				end
			end)
			return
		end
		-- a respawn happens behind a short delay, so switch fast
		apply(look, if first then 0 else 0.6)
	end
	player:GetAttributeChangedSignal("Place"):Connect(update)
	player:GetAttributeChangedSignal("Floor"):Connect(update)
	update()
end

return Ambience
