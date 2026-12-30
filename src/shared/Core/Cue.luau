--!strict
-- Chooses what one cue plays: one of our own takes, never the same twice running, or else its stand-ins.
local Cue = {}

-- A stand-in: a name in shared/Sounds, how fast to play it and how loud.
export type Stand = { [number]: any }
export type Row = {
	volume: number,
	reach: number, -- studs until it can't be heard
	near: number?, -- studs within which it is at full volume; 7 unless given
	stand: { Stand }?,
	loop: boolean?, -- plays until whatever it is attached to is gone
	steady: boolean?, -- always the same pitch: music, bells, menus
	cut: number?, -- seconds after which a stand-in fades out, for long recordings
}
export type Layer = { id: string, speed: number, volume: number, cut: number? }

local JITTER = 0.04

function Cue.layers(
	row: Row,
	takes: { string }?,
	base: { [string]: any },
	last: string?,
	random: () -> number
): { Layer }
	local function pick(list: { string }): string
		local i = math.min(#list, 1 + math.floor(random() * #list))
		if #list > 1 and list[i] == last then
			i = i % #list + 1
		end
		return list[i]
	end
	local pitch = if row.steady then 1 else 1 - JITTER + random() * JITTER * 2
	if takes and #takes > 0 then
		return { { id = pick(takes), speed = pitch, volume = row.volume } }
	end
	local out: { Layer } = {}
	for _, s in row.stand or {} do
		local from = base[s[1]]
		table.insert(out, {
			id = if from.id then from.id else pick(from),
			speed = s[2] * pitch,
			volume = s[3],
			cut = if row.loop then nil else row.cut or 4,
		})
	end
	return out
end

return Cue
