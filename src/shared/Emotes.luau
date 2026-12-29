--!strict
-- Emotes: silly things to do in town or in the dungeon. Free for everyone, and only for looks. The server says who does
-- which (EmoteService), client/EmotePoses says how it looks. In the order of the wheel, clockwise from the top.
export type Emote = { id: string, name: string, icon: string, seconds: number }

local LIST: { Emote } = {
	{ id = "wave", name = "Wave", icon = "👋", seconds = 3 },
	{ id = "chicken", name = "Chicken dance", icon = "🐔", seconds = 12 },
	{ id = "laugh", name = "Goblin giggle", icon = "😂", seconds = 5 },
	{ id = "flex", name = "Mighty flex", icon = "💪", seconds = 5 },
	{ id = "faint", name = "Dramatic faint", icon = "😵", seconds = 9 },
	{ id = "violin", name = "Tiny violin", icon = "🎻", seconds = 9 },
	{ id = "noodle", name = "Wet noodle", icon = "🍜", seconds = 12 },
	{ id = "bow", name = "Grand bow", icon = "🎩", seconds = 4 },
}

local byId: { [string]: Emote } = {}
for _, e in LIST do
	byId[e.id] = e
end

return table.freeze({ list = table.freeze(LIST), byId = table.freeze(byId) })
