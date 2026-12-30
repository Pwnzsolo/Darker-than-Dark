--!strict
-- Emotes (shared/Emotes): the client asks, the server puts the character attribute Emote on for everyone to see, and
-- takes it off when it is over, or when they move, fight or are hurt. It changes nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Emotes = require(Shared.Emotes)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)

local EmoteService = {}

local EVERY_S = 0.4 -- one player asks at most this often
type Show = { character: Model, ends: number, health: number }
local shows: { [Player]: Show } = {}
local asked: { [Player]: number } = {}

local BUSY =
	{ "Climbing", "Rolling", "Downed", "Casting", "Charging", "Bracing", "Blocking", "UsingItem", "Hidden" }

-- Standing still with nothing to do? In a raid that also means not in the middle of a fight.
local function free(rp: RaidPlayers.RaidPlayer, character: Model): boolean
	local hum = character:FindFirstChildOfClass("Humanoid")
	if rp.state ~= "alive" and rp.state ~= "town" or not hum or hum.MoveDirection.Magnitude > 0.1 then
		return false
	end
	local c = rp.combatant
	if rp.state == "alive" and not (c and not c.fighter.dead and c.fighter.phase == "idle") then
		return false
	end
	for _, name in BUSY do
		if character:GetAttribute(name) then
			return false
		end
	end
	return true
end

local function stop(player: Player)
	local show = shows[player]
	shows[player] = nil
	if show then
		show.character:SetAttribute("Emote", nil)
	end
end

local function healthOf(rp: RaidPlayers.RaidPlayer): number
	return if rp.combatant then rp.combatant.fighter.health else 0
end

function EmoteService.start()
	Net.get("Emote").OnServerEvent:Connect(function(player, id)
		local emote = type(id) == "string" and Emotes.byId[id]
		local rp, character, now = RaidPlayers.get(player), player.Character, os.clock()
		if not (emote and rp and character) or now - (asked[player] or 0) < EVERY_S then
			return
		end
		asked[player] = now
		if free(rp, character) then
			stop(player)
			character:SetAttribute("Emote", emote.id)
			shows[player] = { character = character, ends = now + emote.seconds, health = healthOf(rp) }
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		shows[player], asked[player] = nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			for player, show in table.clone(shows) do
				local rp = RaidPlayers.get(player)
				if
					not rp
					or player.Character ~= show.character
					or os.clock() >= show.ends
					or not free(rp, show.character)
					or healthOf(rp) < show.health
				then
					stop(player)
				end
			end
		end
	end)
end

return EmoteService
