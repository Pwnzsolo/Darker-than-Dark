--!strict
-- What each floor of the raid looks like and who lives there (D-037). The layout generator arranges rooms;
-- Greybox builds them with these colours and dresses them for `style`. A floor goes live once its monsters
-- can be spawned (MonsterModels).
local C = Color3.fromRGB
local M = Enum.Material

export type Floor = {
	name: string,
	style: string, -- "mansion" | "dungeon" | "depths": which furniture Greybox uses
	wall: Color3,
	wallMaterial: Enum.Material,
	panel: Color3?, -- lower wall panelling and door frames; nil = bare walls
	trim: Color3,
	floor: Color3,
	floorMaterial: Enum.Material,
	ceiling: Color3,
	carpet: Color3?,
	pillar: Color3,
	banner: Color3,
	ambient: Color3, -- how bright the unlit parts are
	haze: Color3,
	light: number, -- every fixture's strength is multiplied by this: bright ambient needs softer lamps
	enemies: { [string]: boolean },
}

local Floors: { Floor } = {
	{
		name = "The Cursed Mansion",
		style = "mansion",
		wall = C(98, 108, 170),
		wallMaterial = M.SmoothPlastic,
		panel = C(112, 70, 52),
		trim = C(226, 184, 96),
		floor = C(158, 108, 76),
		floorMaterial = M.WoodPlanks,
		ceiling = C(74, 74, 120),
		carpet = C(146, 40, 72),
		pillar = C(222, 214, 232),
		banner = C(176, 48, 74),
		ambient = C(118, 108, 142),
		haze = C(120, 104, 168),
		light = 0.3,
		enemies = {
			en_hollowed = true,
			en_bonewright = true,
			en_lampwraith = true,
			en_thrall = true,
			en_werewolf = true,
			en_vampire = true,
		},
	},
	{
		name = "The Goblin Dungeon",
		style = "dungeon",
		wall = C(112, 128, 138),
		wallMaterial = M.Cobblestone,
		panel = nil,
		trim = C(122, 84, 52),
		floor = C(128, 134, 128),
		floorMaterial = M.Cobblestone,
		ceiling = C(78, 88, 98),
		carpet = nil,
		pillar = C(134, 146, 150),
		banner = C(84, 156, 78),
		ambient = C(98, 116, 112),
		haze = C(96, 132, 118),
		light = 0.4,
		enemies = {}, -- goblins, ooze cubes, gnolls and trolls (K-30)
	},
	{
		name = "The Crystal Depths",
		style = "depths",
		wall = C(104, 62, 76),
		wallMaterial = M.Basalt,
		panel = nil,
		trim = C(255, 140, 72),
		floor = C(88, 58, 78),
		floorMaterial = M.Basalt,
		ceiling = C(66, 42, 66),
		carpet = nil,
		pillar = C(116, 208, 232),
		banner = C(228, 84, 56),
		ambient = C(126, 88, 108),
		haze = C(170, 84, 96),
		light = 0.4,
		enemies = {}, -- demons, earthen and crystal creatures (K-30)
	},
}

return table.freeze(Floors)
