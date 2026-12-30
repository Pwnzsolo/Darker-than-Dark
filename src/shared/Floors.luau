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
	boss: string?, -- enemies.csv id: who holds the big hall (Core/Boss)
	weights: { [string]: number }?, -- room kinds that are more or less common here than layout_kinds.csv says
	rules: { [string]: number }?, -- the same for layout_rules.csv
	smallChests: boolean?, -- no large ones
	plainChests: boolean?, -- no traps and no mimics
	shrines: { [string]: number }?, -- shrines.csv id -> how many, instead of all of them
	-- what a season may change (SeasonFloors)
	themes: { [string]: string }?, -- light palettes to use instead of others
	packs: { [string]: number }?, -- enemy -> weight, instead of layout_packs.csv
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
		ceiling = C(58, 50, 84),
		carpet = C(146, 40, 72),
		pillar = C(222, 214, 232),
		banner = C(176, 48, 74),
		ambient = C(108, 96, 124),
		haze = C(120, 104, 168),
		light = 0.6,
		enemies = {
			en_hollowed = true,
			en_bonewright = true,
			en_lampwraith = true,
			en_thrall = true,
			en_werewolf = true,
			en_vampire = true,
		},
		boss = "en_countess",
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
		ceiling = C(46, 52, 62),
		carpet = nil,
		pillar = C(134, 146, 150),
		banner = C(84, 156, 78),
		ambient = C(98, 116, 112),
		haze = C(96, 132, 118),
		light = 0.4,
		enemies = {
			en_goblin = true,
			en_goblin_archer = true,
			en_ooze_cube = true,
			en_gnoll = true,
			en_troll = true,
		},
		boss = "en_troll_king",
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
		ceiling = C(40, 30, 46),
		carpet = nil,
		pillar = C(116, 208, 232),
		banner = C(228, 84, 56),
		ambient = C(88, 74, 104),
		haze = C(120, 74, 112),
		light = 0.4,
		enemies = { en_imp = true, en_geode = true, en_stone_golem = true, en_demon_brute = true },
		boss = "en_archfiend",
	},
	-- the beginners' dungeon (dungeons.csv "cellar"): warm stone, plenty of light, nobody who shoots
	{
		name = "The Old Cellars",
		style = "dungeon",
		wall = C(150, 134, 116),
		wallMaterial = M.Cobblestone,
		panel = nil,
		trim = C(150, 102, 60),
		floor = C(150, 138, 120),
		floorMaterial = M.Cobblestone,
		ceiling = C(74, 62, 56),
		carpet = nil,
		pillar = C(164, 150, 132),
		banner = C(214, 150, 66),
		ambient = C(136, 122, 108),
		haze = C(168, 140, 104),
		light = 0.5,
		enemies = { en_hollowed = true, en_goblin = true, en_ooze_small = true },
		weights = { shrine = 0, corridor = 8 },
		rules = { ropes_per_16_cells = 1.3 }, -- two ways out
		smallChests = true,
		plainChests = true,
		shrines = { sh_mending = 1, sh_return = 1 },
	},
}

return table.freeze(Floors)
