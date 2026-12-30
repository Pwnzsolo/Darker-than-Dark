--!strict
-- Every moment in the game that makes a sound, by name. Code plays a cue with shared/Audio and never names a sound
-- file. A cue plays our own takes (shared/SoundIds) once they exist; until then its stand-ins from shared/Sounds,
-- or nothing. What each one should sound like: docs/specs/SPEC_SOUND.md.
local Cue = require(script.Parent.Core.Cue)

local cues: { [string]: Cue.Row } = {}

local function add(
	name: string,
	volume: number,
	reach: number,
	stand: { Cue.Stand }?,
	more: { [string]: any }?
)
	local row: any = { volume = volume, reach = reach, stand = stand }
	for k, v in more or {} do
		row[k] = v
	end
	cues[name] = row
end

-- Blows
add("swing_light", 0.6, 80, { { "swingLight", 1, 0.6 } })
add("swing_heavy", 0.7, 80, { { "swingHeavy", 1, 0.7 } })
add("bow_shot", 0.6, 80, { { "swingLight", 1, 0.6 } })
add("hit_flesh", 0.8, 80, { { "hit", 1, 0.8 } })
add("hit_bone", 0.8, 80, { { "hit", 1, 0.8 } })
add("hit_stone", 0.8, 80, { { "hit", 1, 0.8 } })
add("hit_wood", 0.8, 80, { { "door", 1.6, 0.6 }, { "hit", 1, 0.5 } })
add("hit_slime", 0.8, 80, { { "hit", 1, 0.8 } })
add("hit_ghost", 0.7, 80, { { "hit", 1, 0.8 } })
add("block", 0.6, 80, { { "block", 1, 0.6 } })
add("perfect_block", 1, 110, { { "parry", 1.1, 1 }, { "block", 0.7, 0.8 } })
add("guard_break", 1.1, 110, { { "block", 0.55, 1.1 } })
add("knocked_down", 0.6, 110, { { "block", 0.45, 0.6 } })
add("slammed", 1, 110, { { "block", 0.42, 1 }, { "hit", 0.7, 0.8 } })
add("shoved", 0.9, 110, { { "block", 0.75, 0.9 } })
add("rooted", 0.8, 110, { { "lock", 0.8, 0.8 } })
add("backstab", 1.1, 110, { { "hit", 0.6, 1.1 } })
add("wind_up", 0.7, 110, { { "equip", 1, 0.7 } })

-- Feet, kept quiet: the files are as loud as the hits (docs/sound/SOUND_LOG.md). Armour adds its own layer on top
-- (client/Feel).
add("step_stone", 0.14, 80, { { "footsteps", 1, 0.25 } })
add("step_wood", 0.14, 80, { { "footsteps", 1, 0.25 } })
add("step_carpet", 0.09, 80, { { "footsteps", 1, 0.25 } })
add("step_grass", 0.11, 80, { { "footsteps", 1, 0.25 } })
add("step_armour", 0.07, 80)

-- Any ability without a sound of its own
add("ability", 0.5, 90, { { "equip", 0.9, 0.5 } })
add("ability_loud", 0.5, 90, { { "equip", 0.6, 0.5 } })
add("ability_ultimate", 0.7, 90, { { "parry", 0.6, 0.7 } })

-- Warrior
add("war_hold_the_line", 0.8, 110, { { "block", 0.6, 0.8 } })
add("war_shield_charge", 0.8, 90, { { "equip", 0.6, 0.5 } })
add("war_cleave", 1, 110, { { "swingHeavy", 0.8, 1 } })
add("war_crush", 1, 110, { { "swingHeavy", 0.65, 1 } })
add("war_crush_land", 1.2, 110, { { "block", 0.5, 1 }, { "door", 0.6, 0.8 } })
add("war_groundbreaker", 1, 110, { { "swingHeavy", 0.65, 1 } })
add(
	"war_groundbreaker_land",
	1.6,
	160,
	{ { "block", 0.35, 1.4 }, { "door", 0.4, 1.4 }, { "swingHeavy", 0.45, 1 } }
)

-- Mage
add("mag_firebolt", 0.9, 110, { { "fire", 1.8, 0.9 }, { "swingHeavy", 0.7, 0.6 } })
add("mag_firebolt_hit", 1.2, 110, { { "door", 0.7, 1.2 }, { "fire", 0.9, 1.2 } })
add("mag_kindle", 0.6, 110, { { "fire", 1.5, 0.6 } })
add("mag_kindle_burn", 0.5, 60, { { "fire", 1.3, 0.5 } }, { loop = true })
add("mag_kindle_burst", 1.3, 130, { { "door", 0.7, 1.2 }, { "fire", 0.9, 1.2 } })
add("mag_flame_wall", 1, 110, { { "fire", 0.8, 1 } })
add("mag_flame_wall_burn", 0.9, 110, { { "fire", 0.8, 1.2 } }, { loop = true })
add("mag_frost_lance", 0.7, 110, { { "parry", 1.5, 0.7 } })
add("mag_frost_lance_hit", 0.8, 110, { { "block", 1.2, 0.8 } })
add("mag_winters_hold", 0.8, 110, { { "parry", 0.6, 0.8 } })
add("mag_winters_hold_land", 1.2, 140, { { "parry", 0.55, 1 } })

-- Rogue
add("rog_slip", 0.9, 110, { { "swingHeavy", 1.35, 0.9 } })
add("rog_ambush", 0.9, 110, { { "swingLight", 1.3, 0.9 } })
add("rog_smoke_vial", 0.5, 110, { { "swingLight", 0.8, 0.5 } })
add("rog_smoke_vial_burst", 0.8, 110, { { "fire", 1.6, 0.8 } })
add("rog_nightfall", 1.2, 140, { { "door", 0.35, 1.4 } })

-- Ranger
add("rng_read_signs", 0.5, 60, { { "equip", 0.7, 0.5 } })
add("rng_snare", 0.5, 60, { { "lock", 1, 0.5 } })
add("rng_snare_sprung", 1.1, 110, { { "block", 1.4, 1.2 }, { "lock", 0.7, 1 } })
add("rng_break_away", 0.8, 110, { { "swingHeavy", 1, 0.8 } })
add("rng_pinning_shot", 1, 110, { { "swingLight", 0.6, 1 } })
add("rng_pinning_shot_hit", 0.8, 110, { { "block", 1.2, 0.8 } })
add("rng_black_rain", 1, 140, { { "swingHeavy", 0.6, 1 } })
add("rng_black_rain_arrow", 0.3, 80, { { "hit", 1.7, 0.25 } })

-- Cleric
add("cle_hallow", 0.7, 110, { { "block", 0.5, 0.7 } })
add("cle_hallow_land", 0.7, 110, { { "liftBell", 1.2, 0.6 } })
add("cle_rebuke", 1.1, 110, { { "swingHeavy", 0.55, 1 }, { "block", 0.5, 0.8 } })
add("cle_lifeline", 0.6, 110, { { "liftBell", 1.6, 0.5 } })
add("cle_judgement", 0.6, 110, { { "liftBell", 0.8, 0.6 } })
add(
	"cle_judgement_land",
	1.5,
	140,
	{ { "block", 0.35, 1.4 }, { "door", 0.45, 1.3 }, { "liftBell", 0.7, 0.7 } }
)
add("cle_last_light", 1, 130, { { "liftBell", 0.6, 1 } }, { cut = 7 })
add("cle_great_bell", 1.6, 200, { { "liftBell", 0.45, 1.6 } }, { cut = 7 })

-- Abilities chosen while levelling, and what talents add (client/SpellsMore). The rest of these borrow a cue from above.
add("aftershock", 1.1, 110, { { "door", 0.6, 1.1 }, { "block", 0.45, 1 } })
add("aftershock_ice", 0.9, 110, { { "parry", 0.6, 0.9 } })
add("aftershock_holy", 0.8, 110, { { "liftBell", 0.8, 0.8 } })
add("war_brace", 1.1, 110, { { "door", 0.7, 1.2 } })
add("war_hook", 0.6, 110, { { "liftChains", 1.5, 0.6 } })
add("mag_ward", 0.5, 110, { { "parry", 1.1, 0.5 } })
add("mag_ward_rise", 0.8, 110, { { "parry", 0.8, 0.8 } })
add("mag_blink", 0.6, 110, { { "parry", 1.7, 0.6 } })
add("mag_undertow", 0.8, 110, { { "door", 0.5, 0.8 } })
add("mag_chain_lightning", 0.9, 110, { { "parry", 1.3, 0.8 }, { "door", 1.2, 0.5 } })
add("mag_chain_lightning_hit", 0.7, 110, { { "parry", 1.9, 0.7 } })
add("rog_swap", 0.7, 110, { { "swingLight", 1.3, 0.7 } })
add("rog_swap_arrive", 0.7, 110, { { "parry", 1.4, 0.7 } })
add("rog_caltrops_land", 0.7, 110, { { "lock", 1.5, 0.7 } })
add("rog_decoy_rattle", 0.3, 110, { { "door", 1.4, 0.3 } })
add("rog_mirrorwalk", 0.8, 110, { { "parry", 0.7, 0.8 } })
add("rng_flare_arrow_burn", 0.6, 80, { { "fire", 1.6, 0.8 } }, { loop = true })
add("rng_powder_fuse", 0.7, 110, { { "fire", 2, 0.7 } })
add("rng_long_hunt", 0.7, 110, { { "liftBell", 0.7, 0.6 } })
add("cle_intercede", 0.5, 110, { { "liftBell", 1.5, 0.4 } })
add("cle_kindred_ward", 0.6, 110, { { "liftBell", 1.7, 0.5 } })
add("cle_light_wall", 0.7, 110, { { "block", 0.6, 0.7 } })
add("cle_light_wall_rise", 0.7, 110, { { "liftBell", 1.4, 0.6 } })

-- Necromancer (client/SpellsOaths)
add("nec_raise", 0.8, 110, { { "door", 0.55, 0.7 }, { "parry", 0.5, 0.4 } })
add("servant_rise", 0.8, 110, { { "door", 1.2, 0.7 }, { "hit", 0.8, 0.4 } })
add("servant_crumble", 0.6, 110, { { "lock", 0.7, 0.5 }, { "hit", 1.3, 0.4 } })
add("nec_grasp", 0.7, 110, { { "swingHeavy", 0.6, 0.7 } })
add("nec_grasp_land", 0.9, 110, { { "door", 0.7, 0.9 } })
add("nec_spear", 0.8, 110, { { "swingLight", 0.7, 0.8 } })
add("nec_spear_hit", 0.9, 110, { { "hit", 0.7, 0.9 }, { "lock", 1.4, 0.4 } })
add("nec_burst", 0.6, 110, { { "parry", 0.6, 0.5 } })
add("nec_burst_land", 1.2, 110, { { "hit", 0.45, 1.1 }, { "door", 0.6, 1 } })
add("nec_army", 1.1, 110, { { "liftBell", 0.4, 0.9 }, { "door", 0.4, 1 } })
add("nec_giant_rise", 1.4, 140, { { "door", 0.35, 1.4 }, { "block", 0.3, 1 } })
add("nec_upon", 0.7, 110, { { "swingLight", 0.6, 0.7 } })
add("nec_step", 0.7, 110, { { "parry", 0.8, 0.6 } })
add("nec_miasma", 0.6, 110, { { "swingLight", 0.6, 0.5 } })
add("nec_miasma_rise", 0.7, 110, { { "fire", 0.5, 0.6 } })
add("nec_siphon", 0.7, 110, { { "parry", 0.6, 0.6 } })
add("drain", 0.4, 110, { { "parry", 0.7, 0.3 } })

-- Paladin (client/SpellsOaths)
add("pal_radiance", 0.8, 110, { { "liftBell", 1.3, 0.6 } })
add("pal_smite", 0.9, 110, { { "swingHeavy", 0.7, 0.9 } })
add("pal_smite_land", 1, 110, { { "liftBell", 1, 0.7 }, { "block", 0.5, 0.7 } })
add("pal_shield", 0.8, 110, { { "swingHeavy", 1.1, 0.7 } })
add("pal_shield_hit", 0.9, 110, { { "block", 1.1, 0.9 }, { "liftBell", 2, 0.3 } })
add("pal_banner_land", 1, 110, { { "block", 0.5, 0.9 }, { "liftBell", 1.2, 0.5 } })
add("pal_wings", 0.9, 110, { { "swingLight", 0.5, 0.8 }, { "liftBell", 1.6, 0.4 } })
add("pal_wings_land", 1.4, 140, { { "block", 0.35, 1.2 }, { "liftBell", 0.8, 0.8 } })
add("pal_lay", 0.6, 110, { { "liftBell", 1.8, 0.5 } })
add("pal_lance", 0.9, 110, { { "swingHeavy", 0.8, 0.8 }, { "liftBell", 1.7, 0.3 } })
add("pal_blind", 0.9, 110, { { "parry", 1.5, 0.9 } })
add("pal_hammer", 0.8, 110, { { "swingHeavy", 0.75, 0.8 } })
add("pal_hammer_hit", 1.1, 110, { { "block", 0.5, 1 }, { "liftBell", 1.3, 0.4 } })
add("pal_sanctum", 0.6, 110, { { "liftBell", 0.9, 0.5 } })
add("pal_sanctum_rise", 1.1, 110, { { "liftBell", 0.7, 1 } })

-- Shadow Knight (client/SpellsOaths)
add("shk_dusk", 0.8, 110, { { "door", 0.45, 0.8 } })
add("shk_reap", 1, 110, { { "swingHeavy", 0.6, 1 } })
add("shk_step", 0.7, 110, { { "swingLight", 0.5, 0.7 } })
add("shk_spikes", 0.7, 110, { { "door", 0.8, 0.5 } })
add("shk_spikes_land", 1.1, 110, { { "hit", 0.5, 0.9 }, { "block", 0.6, 0.8 } })
add("shk_eclipse", 1.4, 140, { { "liftBell", 0.35, 1.2 }, { "door", 0.35, 1.2 } })
add("shk_price", 0.9, 110, { { "hit", 0.55, 1 } })
add("shk_lance", 0.8, 110, { { "swingLight", 0.6, 0.8 } })
add("shk_chains", 0.9, 110, { { "liftChains", 1.3, 0.9 } })
add("shk_terror", 1, 110, { { "door", 0.4, 1 }, { "swingHeavy", 0.4, 0.7 } })
add("shk_blade", 1, 110, { { "parry", 0.5, 0.9 }, { "swingHeavy", 0.5, 0.7 } })

-- Floor bosses (client/BossUi)
add("boss_cast", 1, 110, { { "equip", 0.45, 1 } })
add("boss_blast", 1.1, 110, { { "block", 0.45, 1.1 } })
add("boss_puff", 0.8, 110, { { "swingHeavy", 1, 0.8 } })

-- An ability's missile landing, when it has no sound of its own
add("missile_hit", 0.8, 110, { { "block", 1.2, 0.8 } })

-- Doors, lifts, lamps, chests
add("door_open", 0.4, 90, { { "door", 1, 0.35 } })
add("door_close", 0.4, 90, { { "door", 0.85, 0.35 } })
add("door_lock", 0.5, 90, { { "lock", 1, 0.5 } })
add("lift_bell", 1, 400, { { "liftBell", 1, 1 } }, { steady = true, cut = 7 })
add("lift_arrive", 0.8, 150, { { "liftChains", 1, 0.8 } }, { cut = 12 })
add("lamp_out", 0.4, 50)
add("lamp_light", 0.4, 50)
add("chest_open", 0.5, 50)
add("fire_crackle", 0.25, 28, { { "fire", 1, 0.25 } }, { loop = true, steady = true, near = 4 }) -- shared/Lights

-- Traps, mimics, shrines, the closing darkness, a floor boss waking (server)
add("trap_click", 0.9, 60, { { "lock", 1.5, 0.9 } })
add("trap_darts", 0.9, 90, { { "swingLight", 1.6, 0.9 } })
add("trap_fire", 1.2, 120, { { "fire", 1.5, 1.2 } }, { cut = 6 })
add("trap_alarm", 0.9, 260, { { "liftBell", 1.7, 0.9 } }, { cut = 6, steady = true })
add("trap_disarm", 0.6, 40, { { "lock", 0.9, 0.6 } })
add("mimic_reveal", 1, 120, { { "swingHeavy", 0.6, 1 } })
add("shrine_pray", 0.5, 160, { { "liftChains", 1.5, 0.5 } }, { cut = 8 })
add("shrine_bless", 0.6, 70, { { "parry", 0.55, 0.6 } })
add("soul_return", 1, 200, { { "liftBell", 1.4, 1 } }, { cut = 8, steady = true })
add("dark_toll", 0.5, 80, { { "liftBell", 0.8, 0.5 } }, { cut = 6, steady = true })
add("boss_bell", 1, 500, { { "liftBell", 0.5, 1 } }, { cut = 8, steady = true, near = 30 })

-- Menus and news about yourself: heard by one player, from nowhere in particular
local PLAIN = { steady = true }
add("ui_click", 0.25, 0, nil, PLAIN)
add("bag_open", 0.35, 0, nil, PLAIN)
add("bag_close", 0.35, 0, nil, PLAIN)
add("coins", 0.4, 0, nil, PLAIN)
add("floor_arrive", 0.6, 0, nil, PLAIN)
add("you_died", 0.7, 0, nil, PLAIN)
add("back_in_town", 0.6, 0, nil, PLAIN)

-- What a place sounds like while nothing happens (client/Soundscape)
local LOOP = { loop = true, steady = true }
add("amb_town", 0.3, 0, nil, LOOP)
add("amb_mansion", 0.35, 0, nil, LOOP)
add("amb_dungeon", 0.35, 0, nil, LOOP)
add("amb_depths", 0.35, 0, nil, LOOP)

-- Monsters: whose voice each one has, and what it sounds like when struck
export type Monster = { voice: string, body: string }
local function m(voice: string, body: string): Monster
	return { voice = voice, body = body }
end
local monsters: { [string]: Monster } = {
	en_hollowed = m("skeleton", "bone"),
	en_bonewright = m("skeleton", "bone"),
	en_servant = m("skeleton", "bone"),
	en_colossus = m("skeleton", "bone"),
	en_bulwark = m("skeleton", "bone"),
	en_lampwraith = m("ghost", "ghost"),
	en_choir_sister = m("ghost", "ghost"),
	en_gloamstalker = m("ghost", "ghost"),
	en_abbess = m("ghost", "ghost"),
	en_thrall = m("thrall", "flesh"),
	en_werewolf = m("werewolf", "flesh"),
	en_vampire = m("vampire", "flesh"),
	en_goblin = m("goblin", "flesh"),
	en_goblin_archer = m("goblin", "flesh"),
	en_ooze_cube = m("ooze", "slime"),
	en_ooze_small = m("ooze", "slime"),
	en_gnoll = m("gnoll", "flesh"),
	en_troll = m("troll", "flesh"),
	en_imp = m("imp", "flesh"),
	en_geode = m("golem", "stone"),
	en_stone_golem = m("golem", "stone"),
	en_demon_brute = m("demon", "flesh"),
	en_countess = m("vampire", "flesh"),
	en_troll_king = m("troll", "flesh"),
	en_archfiend = m("demon", "flesh"),
	en_mimic = m("mimic", "wood"),
	en_mirror = m("vampire", "flesh"),
	en_crystal_heart = m("golem", "stone"),
}
for _, row in monsters do
	if not cues["voice_" .. row.voice .. "_idle"] then
		add("voice_" .. row.voice .. "_idle", 0.4, 60)
		add("voice_" .. row.voice .. "_attack", 0.7, 90)
		add("voice_" .. row.voice .. "_hurt", 0.6, 80)
		add("voice_" .. row.voice .. "_death", 0.8, 100)
	end
end

return table.freeze({ cues = cues, monsters = monsters })
