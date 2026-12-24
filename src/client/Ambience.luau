--!strict
-- Daylight in the village, darkness in the dungeon. The server sets the dungeon's lighting
-- (Greybox); in town (player attribute Place = "town") this client eases to a warm afternoon and
-- back again when entering the dungeon. Local only: each player sees the lighting of where they are.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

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
	Ambient = Color3.fromRGB(92, 86, 80),
	OutdoorAmbient = Color3.fromRGB(128, 122, 114),
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 1,
	atmosphere = {
		Density = 0.28,
		Color = Color3.fromRGB(200, 190, 170),
		Decay = Color3.fromRGB(110, 120, 140),
		Haze = 1.2,
		Glare = 0.3,
	},
	grade = { Contrast = 0.05, Saturation = 0.05, TintColor = Color3.fromRGB(255, 246, 232) },
	bloom = { Intensity = 0.4, Threshold = 2 },
}

local dungeon: Look? = nil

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
		if place == current then
			return
		end
		if dungeon == nil then
			dungeon = capture() -- the server's dungeon lighting, before we change anything
		end
		local first = current == nil
		current = place
		-- a respawn happens behind a short delay, so switch fast
		apply(if place == "town" then TOWN else dungeon :: Look, if first then 0 else 0.6)
	end
	player:GetAttributeChangedSignal("Place"):Connect(update)
	update()
end

return Ambience
