--!strict
-- How many shadows this device can afford. Shadow maps are the largest graphics cost in the dungeon
-- (about half the GPU frame on the test laptop), and every monster near a shadow-casting light is
-- redrawn into them. A fast device stays on level 1; a slow one steps down until it keeps up.
-- Pure logic, cosmetic only: the client's Flicker module feeds it frame times and applies the level.
local ShadowBudget = {}

export type Level = { lights: number, monsters: number } -- nearest N of each cast shadows

ShadowBudget.LEVELS = {
	{ lights = 2, monsters = 4 },
	{ lights = 2, monsters = 2 },
	{ lights = 1, monsters = 2 },
	{ lights = 1, monsters = 0 },
	{ lights = 0, monsters = 0 },
} :: { Level }

local SLOW = 1 / 50 -- average frame (s) above this: too many shadows
local GOOD = 1 / 56 -- average frame (s) below this: maybe room for more
local WINDOW = 2 -- seconds averaged for each decision
local FIRST_RETRY = 10 -- seconds of good frames before trying a richer level
local MAX_RETRY = 160
local HITCH = 0.25 -- single frames longer than this (loading, window dragged) are ignored

export type State = {
	level: number,
	time: number,
	frames: number,
	good: number, -- seconds of good frames in a row
	retry: number, -- good seconds needed before the next step up
	sinceUp: number, -- seconds since the last step up
}

function ShadowBudget.new(): State
	return { level = 1, time = 0, frames = 0, good = 0, retry = FIRST_RETRY, sinceUp = math.huge }
end

-- Feed one frame; returns the level to use now.
function ShadowBudget.step(s: State, dt: number): number
	if dt > HITCH then
		return s.level
	end
	s.time += dt
	s.frames += 1
	if s.time < WINDOW then
		return s.level
	end
	local average = s.time / s.frames
	s.sinceUp += s.time
	if average > SLOW then
		s.good = 0
		if s.level < #ShadowBudget.LEVELS then
			s.level += 1
			-- the richer level just tried was too much: wait longer before trying it again
			if s.sinceUp <= FIRST_RETRY then
				s.retry = math.min(MAX_RETRY, s.retry * 2)
			end
			s.sinceUp = math.huge
		end
	elseif average < GOOD then
		s.good += s.time
		if s.good >= s.retry and s.level > 1 then
			s.level -= 1
			s.good = 0
			s.sinceUp = 0
		end
	else
		s.good = 0
	end
	s.time, s.frames = 0, 0
	return s.level
end

return ShadowBudget
