--!strict
-- Footprints for Read the Signs: where everyone, monsters too, has walked lately. Only what a Ranger asks for is
-- sent, and only to them, so nobody's client knows more than it should.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)

local Tracks = {}

local MOST = 1500 -- remembered, over the whole dungeon
local SENT = 200 -- the freshest of those in range
local APART = 4 -- studs between two prints of the same feet

type Print = { at: Vector3, time: number, who: Model, hurt: boolean, player: boolean }
local prints: { Print } = {} -- a ring: `cursor` is the oldest once it is full
local cursor = 1
local last: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any

-- Someone is walking here. Call it as often as you like.
function Tracks.step(who: Model, at: Vector3, hurt: boolean, player: boolean)
	local before = last[who]
	if before and (before - at).Magnitude < APART then
		return
	end
	last[who] = at
	prints[cursor] = { at = at, time = time(), who = who, hurt = hurt, player = player }
	cursor = cursor % MOST + 1
end

-- Show a player the prints around them, for some seconds. Not their own.
function Tracks.show(player: Player, around: Vector3, studs: number, oldest: number, seconds: number)
	local now = time()
	local near: { Print } = {}
	for _, p in prints do
		if now - p.time <= oldest and p.who ~= player.Character and (p.at - around).Magnitude <= studs then
			table.insert(near, p)
		end
	end
	table.sort(near, function(a: Print, b: Print): boolean
		return a.time > b.time
	end)
	local out = {}
	for i = 1, math.min(#near, SENT) do
		local p = near[i]
		table.insert(out, { p.at, now - p.time, p.player, p.hurt })
	end
	-- not inside the simulation step
	task.defer(function()
		Net.get("Tracks"):FireClient(player, out, seconds, oldest)
	end)
end

return Tracks
