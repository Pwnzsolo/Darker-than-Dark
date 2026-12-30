--!strict
-- Plays a cue (shared/Cues). On the client only that player hears it; on the server everyone near does.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = script.Parent
local Cue = require(Shared.Core.Cue)
local Cues = require(Shared.Cues)
local SoundIds = require(Shared.SoundIds)
local Sounds = require(Shared.Sounds)

local Audio = {}

local FADE_S = 0.4
local LONGEST_S = 30 -- a sound that never loads still gets cleared away
local last: { [string]: string } = {}
local random = Random.new()

local function roll(): number
	return random:NextNumber()
end

function Audio.fade(s: Sound, seconds: number)
	local t = TweenService:Create(s, TweenInfo.new(seconds), { Volume = 0 })
	t.Completed:Once(function()
		s:Destroy()
	end)
	t:Play()
end

-- `at` is a part or attachment to play from; without one the player hears it everywhere. `louder` and `faster`
-- multiply the cue's own volume and speed. Returns what is playing: a looping cue goes on until its parent is gone.
function Audio.play(name: string, at: Instance?, louder: number?, faster: number?): { Sound }
	local row = Cues.cues[name]
	if not row then
		warn("[Lewter] no such sound cue:", name)
		return {}
	end
	local out: { Sound } = {}
	for _, l in Cue.layers(row, SoundIds[name], Sounds :: any, last[name], roll) do
		last[name] = l.id
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = l.id
		s.Volume = l.volume * (louder or 1)
		s.PlaybackSpeed = l.speed * (faster or 1)
		s.RollOffMinDistance = row.near or 7
		s.RollOffMaxDistance = math.max(row.reach, 8)
		s.Looped = row.loop == true
		s.Parent = at or SoundService
		s:Play()
		if not row.loop then
			s.Ended:Once(function()
				s:Destroy()
			end)
			task.delay(l.cut or LONGEST_S, function()
				if s.Parent then
					Audio.fade(s, FADE_S)
				end
			end)
		end
		table.insert(out, s)
	end
	return out
end

-- At a point in the world, for what outlives whoever made it.
function Audio.at(name: string, point: Vector3, louder: number?, faster: number?)
	local spot = Instance.new("Attachment")
	spot.Name = "SoundSpot"
	spot.Parent = workspace.Terrain
	spot.WorldPosition = point
	Audio.play(name, spot, louder, faster)
	task.delay(LONGEST_S + 1, function()
		spot:Destroy()
	end)
end

return Audio
