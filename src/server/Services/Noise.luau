--!strict
-- Every sound monsters can hear: footsteps, swings, hits, lifts. Positions in studs; radius in metres.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

export type Noise = { pos: Vector3, radius: number, at: number, source: any? }

local Noise = {}
local recent: { Noise } = {}
local MEMORY_S = 2

function Noise.emit(pos: Vector3, radiusMetres: number, source: any?)
	table.insert(recent, { pos = pos, radius = radiusMetres, at = time(), source = source })
end

-- Noises from the last couple of seconds, converted to the metre-space the AI brain uses.
function Noise.recentMetres(): { any }
	local now = time()
	local out = {}
	local keep = {}
	for _, n in recent do
		if now - n.at <= MEMORY_S then
			table.insert(keep, n)
			local m = n.pos / Config.StudsPerMetre
			table.insert(
				out,
				{ pos = { x = m.X, y = m.Y, z = m.Z }, radius = n.radius, at = n.at, source = n.source }
			)
		end
	end
	recent = keep
	return out
end

return Noise
