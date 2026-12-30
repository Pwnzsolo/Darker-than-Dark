--!strict
-- What each place sounds like: its background loop, how much it echoes, and the moments of going down, dying and
-- getting home. Only for the player who is there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Floors = require(Shared.Floors)
local Net = require(Shared.Net)

local Soundscape = {}

local FADE_S = 2.5
local ECHO: { [string]: Enum.ReverbType } = {
	town = Enum.ReverbType.NoReverb,
	mansion = Enum.ReverbType.CarpettedHallway,
	dungeon = Enum.ReverbType.StoneCorridor,
	depths = Enum.ReverbType.Cave,
}

function Soundscape.start()
	local player = Players.LocalPlayer
	local playing: { Sound } = {}
	local current: string? = nil
	local diedAt = -math.huge

	local function update()
		local place = player:GetAttribute("Place") :: string?
		if not place then
			return
		end
		local info = Floors[(player:GetAttribute("Floor") :: number?) or 1]
		local now = if place == "town" or not info then "town" else info.style
		if now == current then
			return
		end
		local before = current
		current = now
		SoundService.AmbientReverb = ECHO[now]
		for _, s in playing do
			Audio.fade(s, FADE_S)
		end
		playing = Audio.play("amb_" .. now)
		for _, s in playing do
			local full = s.Volume
			s.Volume = 0
			TweenService:Create(s, TweenInfo.new(FADE_S), { Volume = full }):Play()
		end
		if now ~= "town" then
			Audio.play("floor_arrive")
		elseif before and os.clock() - diedAt > 15 then
			Audio.play("back_in_town")
		end
	end
	player:GetAttributeChangedSignal("Place"):Connect(update)
	player:GetAttributeChangedSignal("Floor"):Connect(update)
	update()

	Net.get("CombatFeedback").OnClientEvent:Connect(function(kind: string, _damage: number, target: Instance?)
		if kind == "killed" and target ~= nil and target == player.Character then
			diedAt = os.clock()
			Audio.play("you_died")
		end
	end)
end

return Soundscape
