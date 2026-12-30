# Sound list for Lewter

From `docs/specs/SPEC_SOUND.md`: 218 sounds, 322 files counting variations. **All made on 2026-12-29** with ElevenLabs' Starter plan;
the final prompts are in `tools/sound/prompts.txt`, the measurements in `SOUND_LOG.md`. The prompts below are the first drafts.

- **Order:** `tools/sound/upload.luau` sends files to Roblox in this order.
- **Files:** in `assets/sounds/`, named as below. The name before the last number is the cue the game plays, so keep it exact.
- **Add to every prompt:** "dry, close, game sound effect, no music, no voice". For monsters use "no words" instead of "no voice". For loops add "seamless loop". `floor_arrive`, `you_died` and `back_in_town` may be musical, so leave out "no music" there.
- **Style:** heavy, close and physical (wood, iron, stone, cloth). Bright storybook fantasy, not horror, no gore. The attack starts at once, with no silence before it and little echo, because the game adds each floor's.
- **Loops:** the ends must join without a click. Seconds are targets; a little shorter is fine, much longer is not.
- **Licence:** paid plan only (see SPEC_SOUND). Log each new file in `docs/sound/SOUND_LOG.md`.

## Priority 1: heard every few seconds

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 1 | `swing_light_1.ogg` to `swing_light_3.ogg` | Light attack, players and monsters | 0.5 | no | 3 | quick sword swish through air |
| 2 | `swing_heavy_1.ogg` to `swing_heavy_3.ogg` | Heavy attack by a player | 0.8 | no | 3 | heavy two-handed sword swing, deep whoosh |
| 3 | `bow_shot_1.ogg` to `bow_shot_3.ogg` | Any bow or crossbow shot, and skeleton or goblin archers | 0.7 | no | 3 | wooden bow string release, arrow leaving fast |
| 4 | `hit_flesh_1.ogg` to `hit_flesh_4.ogg` | A blow lands on a player or a living monster | 0.5 | no | 4 | blade striking a padded body, solid thud |
| 5 | `hit_bone_1.ogg` to `hit_bone_3.ogg` | A blow lands on a skeleton | 0.5 | no | 3 | blade cracking dry bones, clatter |
| 6 | `hit_stone_1.ogg` to `hit_stone_3.ogg` | A blow lands on a Geode or Stone Golem | 0.6 | no | 3 | sword chipping solid rock, sharp clack |
| 7 | `hit_slime_1.ogg` to `hit_slime_3.ogg` | A blow lands on an ooze | 0.5 | no | 3 | blade slapping into thick jelly, wet squelch |
| 8 | `hit_ghost_1.ogg` to `hit_ghost_2.ogg` | A blow lands on a ghost | 0.6 | no | 2 | blade passing through a spirit, airy hiss with a faint chime |
| 9 | `block_1.ogg` to `block_3.ogg` | A blow is blocked | 0.6 | no | 3 | sword stopped by a wooden shield with an iron rim |
| 10 | `perfect_block_1.ogg` to `perfect_block_2.ogg` | A perfectly timed block | 1.2 | no | 2 | ringing steel deflection, bright clang that sings out |
| 11 | `guard_break_1.ogg` to `guard_break_2.ogg` | A guard is broken | 1.0 | no | 2 | wooden shield battered aside, crack and iron rattle |
| 12 | `knocked_down_1.ogg` to `knocked_down_2.ogg` | Someone is knocked to the floor | 0.8 | no | 2 | armoured body falling onto a stone floor |
| 13 | `slammed_1.ogg` to `slammed_2.ogg` | Someone is thrown into a wall or door | 1.0 | no | 2 | body thrown hard into a stone wall, crunching thud, falling grit |
| 14 | `shoved_1.ogg` to `shoved_2.ogg` | Someone is shoved back | 0.6 | no | 2 | shield shoved into armour, blunt metal bump |
| 15 | `rooted_1.ogg` | Someone is held in place | 1.0 | no | 1 | iron chains snapping tight |
| 16 | `backstab_1.ogg` to `backstab_2.ogg` | A hit from behind | 0.7 | no | 2 | dagger driven in deep, sharp and heavy |
| 17 | `wind_up_1.ogg` to `wind_up_2.ogg` | An ability with a wind-up starts | 0.8 | no | 2 | weapon drawn back, leather creak and rising metal scrape |
| 18 | `step_stone_1.ogg` to `step_stone_6.ogg` | Footstep on stone | 0.4 | no | 6 | one leather boot step on stone |
| 19 | `step_wood_1.ogg` to `step_wood_6.ogg` | Footstep on wood (mansion) | 0.4 | no | 6 | one leather boot step on old floorboards, slight creak |
| 20 | `step_carpet_1.ogg` to `step_carpet_4.ogg` | Footstep on carpet (mansion) | 0.4 | no | 4 | one soft boot step on thick carpet |
| 21 | `step_grass_1.ogg` to `step_grass_4.ogg` | Footstep on grass (village) | 0.4 | no | 4 | one boot step on grass |
| 22 | `step_armour_1.ogg` to `step_armour_4.ogg` | Added to each footstep in noisy armour | 0.4 | no | 4 | chainmail and plate jingle from one step |

## Priority 2: monsters

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 23 | `voice_skeleton_attack_1.ogg` to `voice_skeleton_attack_2.ogg` | Skeleton, Skeleton Archer winds up a blow (the warning players listen for) | 0.8 | no | 2 | rattling bones, clacking jaw, hollow breath; aggressive, short |
| 24 | `voice_ghost_attack_1.ogg` to `voice_ghost_attack_2.ogg` | Candle Ghost winds up a blow (the warning players listen for) | 0.8 | no | 2 | airy moan with a flickering candle flame; aggressive, short |
| 25 | `voice_thrall_attack_1.ogg` to `voice_thrall_attack_2.ogg` | Cursed Thrall winds up a blow (the warning players listen for) | 0.8 | no | 2 | hoarse, tired human groan; aggressive, short |
| 26 | `voice_werewolf_attack_1.ogg` to `voice_werewolf_attack_2.ogg` | Werewolf winds up a blow (the warning players listen for) | 0.8 | no | 2 | deep wolf growl, snarl, short howl; aggressive, short |
| 27 | `voice_vampire_attack_1.ogg` to `voice_vampire_attack_2.ogg` | Vampire winds up a blow (the warning players listen for) | 0.8 | no | 2 | cold hiss, cloak flutter, sharp inhale; aggressive, short |
| 28 | `voice_goblin_attack_1.ogg` to `voice_goblin_attack_2.ogg` | Goblin, Goblin Archer winds up a blow (the warning players listen for) | 0.8 | no | 2 | small raspy cackle and yelp; aggressive, short |
| 29 | `voice_ooze_attack_1.ogg` to `voice_ooze_attack_2.ogg` | Ooze Cube, Little Ooze winds up a blow (the warning players listen for) | 0.8 | no | 2 | thick bubbling, gloopy stretch and pop; aggressive, short |
| 30 | `voice_gnoll_attack_1.ogg` to `voice_gnoll_attack_2.ogg` | Gnoll winds up a blow (the warning players listen for) | 0.8 | no | 2 | hyena laugh and bark; aggressive, short |
| 31 | `voice_troll_attack_1.ogg` to `voice_troll_attack_2.ogg` | Troll winds up a blow (the warning players listen for) | 0.8 | no | 2 | huge slow grunt and bellow; aggressive, short |
| 32 | `voice_imp_attack_1.ogg` to `voice_imp_attack_2.ogg` | Imp winds up a blow (the warning players listen for) | 0.8 | no | 2 | tiny shrill chitter with crackling embers; aggressive, short |
| 33 | `voice_golem_attack_1.ogg` to `voice_golem_attack_2.ogg` | Geode, Stone Golem winds up a blow (the warning players listen for) | 0.8 | no | 2 | grinding boulders with a crystal ring; aggressive, short |
| 34 | `voice_demon_attack_1.ogg` to `voice_demon_attack_2.ogg` | Demon Brute winds up a blow (the warning players listen for) | 0.8 | no | 2 | massive bull-like roar, furnace breath; aggressive, short |
| 35 | `voice_skeleton_hurt_1.ogg` to `voice_skeleton_hurt_2.ogg` | Skeleton, Skeleton Archer is struck | 0.5 | no | 2 | rattling bones, clacking jaw, hollow breath; short pain reaction |
| 36 | `voice_ghost_hurt_1.ogg` to `voice_ghost_hurt_2.ogg` | Candle Ghost is struck | 0.5 | no | 2 | airy moan with a flickering candle flame; short pain reaction |
| 37 | `voice_thrall_hurt_1.ogg` to `voice_thrall_hurt_2.ogg` | Cursed Thrall is struck | 0.5 | no | 2 | hoarse, tired human groan; short pain reaction |
| 38 | `voice_werewolf_hurt_1.ogg` to `voice_werewolf_hurt_2.ogg` | Werewolf is struck | 0.5 | no | 2 | deep wolf growl, snarl, short howl; short pain reaction |
| 39 | `voice_vampire_hurt_1.ogg` to `voice_vampire_hurt_2.ogg` | Vampire is struck | 0.5 | no | 2 | cold hiss, cloak flutter, sharp inhale; short pain reaction |
| 40 | `voice_goblin_hurt_1.ogg` to `voice_goblin_hurt_2.ogg` | Goblin, Goblin Archer is struck | 0.5 | no | 2 | small raspy cackle and yelp; short pain reaction |
| 41 | `voice_ooze_hurt_1.ogg` to `voice_ooze_hurt_2.ogg` | Ooze Cube, Little Ooze is struck | 0.5 | no | 2 | thick bubbling, gloopy stretch and pop; short pain reaction |
| 42 | `voice_gnoll_hurt_1.ogg` to `voice_gnoll_hurt_2.ogg` | Gnoll is struck | 0.5 | no | 2 | hyena laugh and bark; short pain reaction |
| 43 | `voice_troll_hurt_1.ogg` to `voice_troll_hurt_2.ogg` | Troll is struck | 0.5 | no | 2 | huge slow grunt and bellow; short pain reaction |
| 44 | `voice_imp_hurt_1.ogg` to `voice_imp_hurt_2.ogg` | Imp is struck | 0.5 | no | 2 | tiny shrill chitter with crackling embers; short pain reaction |
| 45 | `voice_golem_hurt_1.ogg` to `voice_golem_hurt_2.ogg` | Geode, Stone Golem is struck | 0.5 | no | 2 | grinding boulders with a crystal ring; short pain reaction |
| 46 | `voice_demon_hurt_1.ogg` to `voice_demon_hurt_2.ogg` | Demon Brute is struck | 0.5 | no | 2 | massive bull-like roar, furnace breath; short pain reaction |
| 47 | `voice_skeleton_death_1.ogg` | Skeleton, Skeleton Archer dies | 1.5 | no | 1 | rattling bones, clacking jaw, hollow breath; dying, fading out |
| 48 | `voice_ghost_death_1.ogg` | Candle Ghost dies | 1.5 | no | 1 | airy moan with a flickering candle flame; dying, fading out |
| 49 | `voice_thrall_death_1.ogg` | Cursed Thrall dies | 1.5 | no | 1 | hoarse, tired human groan; dying, fading out |
| 50 | `voice_werewolf_death_1.ogg` | Werewolf dies | 1.5 | no | 1 | deep wolf growl, snarl, short howl; dying, fading out |
| 51 | `voice_vampire_death_1.ogg` | Vampire dies | 1.5 | no | 1 | cold hiss, cloak flutter, sharp inhale; dying, fading out |
| 52 | `voice_goblin_death_1.ogg` | Goblin, Goblin Archer dies | 1.5 | no | 1 | small raspy cackle and yelp; dying, fading out |
| 53 | `voice_ooze_death_1.ogg` | Ooze Cube, Little Ooze dies | 1.5 | no | 1 | thick bubbling, gloopy stretch and pop; dying, fading out |
| 54 | `voice_gnoll_death_1.ogg` | Gnoll dies | 1.5 | no | 1 | hyena laugh and bark; dying, fading out |
| 55 | `voice_troll_death_1.ogg` | Troll dies | 1.5 | no | 1 | huge slow grunt and bellow; dying, fading out |
| 56 | `voice_imp_death_1.ogg` | Imp dies | 1.5 | no | 1 | tiny shrill chitter with crackling embers; dying, fading out |
| 57 | `voice_golem_death_1.ogg` | Geode, Stone Golem dies | 1.5 | no | 1 | grinding boulders with a crystal ring; dying, fading out |
| 58 | `voice_demon_death_1.ogg` | Demon Brute dies | 1.5 | no | 1 | massive bull-like roar, furnace breath; dying, fading out |
| 59 | `voice_skeleton_idle_1.ogg` to `voice_skeleton_idle_2.ogg` | Skeleton, Skeleton Archer is near and has not attacked | 2 | no | 2 | rattling bones, clacking jaw, hollow breath; quiet, restless |
| 60 | `voice_ghost_idle_1.ogg` to `voice_ghost_idle_2.ogg` | Candle Ghost is near and has not attacked | 2 | no | 2 | airy moan with a flickering candle flame; quiet, restless |
| 61 | `voice_thrall_idle_1.ogg` to `voice_thrall_idle_2.ogg` | Cursed Thrall is near and has not attacked | 2 | no | 2 | hoarse, tired human groan; quiet, restless |
| 62 | `voice_werewolf_idle_1.ogg` to `voice_werewolf_idle_2.ogg` | Werewolf is near and has not attacked | 2 | no | 2 | deep wolf growl, snarl, short howl; quiet, restless |
| 63 | `voice_vampire_idle_1.ogg` to `voice_vampire_idle_2.ogg` | Vampire is near and has not attacked | 2 | no | 2 | cold hiss, cloak flutter, sharp inhale; quiet, restless |
| 64 | `voice_goblin_idle_1.ogg` to `voice_goblin_idle_2.ogg` | Goblin, Goblin Archer is near and has not attacked | 2 | no | 2 | small raspy cackle and yelp; quiet, restless |
| 65 | `voice_ooze_idle_1.ogg` to `voice_ooze_idle_2.ogg` | Ooze Cube, Little Ooze is near and has not attacked | 2 | no | 2 | thick bubbling, gloopy stretch and pop; quiet, restless |
| 66 | `voice_gnoll_idle_1.ogg` to `voice_gnoll_idle_2.ogg` | Gnoll is near and has not attacked | 2 | no | 2 | hyena laugh and bark; quiet, restless |
| 67 | `voice_troll_idle_1.ogg` to `voice_troll_idle_2.ogg` | Troll is near and has not attacked | 2 | no | 2 | huge slow grunt and bellow; quiet, restless |
| 68 | `voice_imp_idle_1.ogg` to `voice_imp_idle_2.ogg` | Imp is near and has not attacked | 2 | no | 2 | tiny shrill chitter with crackling embers; quiet, restless |
| 69 | `voice_golem_idle_1.ogg` to `voice_golem_idle_2.ogg` | Geode, Stone Golem is near and has not attacked | 2 | no | 2 | grinding boulders with a crystal ring; quiet, restless |
| 70 | `voice_demon_idle_1.ogg` to `voice_demon_idle_2.ogg` | Demon Brute is near and has not attacked | 2 | no | 2 | massive bull-like roar, furnace breath; quiet, restless |

## Priority 3: abilities

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 71 | `war_hold_the_line_1.ogg` | Warrior, Hold the line: used | 1.0 | no | 1 | heavy shield planted into the ground |
| 72 | `war_shield_charge_1.ogg` | Warrior, Shield charge: used | 1.2 | no | 1 | armoured warrior bursting into a run behind a shield |
| 73 | `war_cleave_1.ogg` to `war_cleave_2.ogg` | Warrior, Cleave: used | 0.9 | no | 2 | huge axe sweeping in a wide circle |
| 74 | `war_crush_1.ogg` | Warrior, Crush: used | 0.8 | no | 1 | great hammer swung overhead, falling whoosh |
| 75 | `war_crush_land_1.ogg` to `war_crush_land_2.ogg` | Warrior, Crush: the blow or effect lands | 1.4 | no | 2 | great hammer smashing a stone floor, slabs cracking |
| 76 | `war_groundbreaker_1.ogg` | Warrior, Groundbreaker: used | 0.9 | no | 1 | enormous weapon brought down, rushing air |
| 77 | `war_groundbreaker_land_1.ogg` | Warrior, Groundbreaker: the blow or effect lands | 2.5 | no | 1 | the ground bursting open in waves, deep boom, falling stone |
| 78 | `mag_firebolt_1.ogg` to `mag_firebolt_2.ogg` | Mage, Firebolt: used | 0.9 | no | 2 | fireball thrown, fast roaring ignition |
| 79 | `mag_firebolt_hit_1.ogg` to `mag_firebolt_hit_2.ogg` | Mage, Firebolt: it strikes | 1.2 | no | 2 | fireball bursting on impact |
| 80 | `mag_kindle_1.ogg` | Mage, Kindle: used | 1.0 | no | 1 | small magical flame coming to life, warm whoomp |
| 81 | `mag_kindle_burn_1.ogg` | Mage, Kindle: for as long as it burns | 8 | yes | 1 | steady floating magical flame |
| 82 | `mag_kindle_burst_1.ogg` | Mage, Kindle: it bursts | 1.8 | no | 1 | magical flame exploding, wide fiery blast |
| 83 | `mag_flame_wall_1.ogg` | Mage, Flame wall: used | 1.5 | no | 1 | line of fire erupting from the floor |
| 84 | `mag_flame_wall_burn_1.ogg` | Mage, Flame wall: for as long as it burns | 10 | yes | 1 | tall wall of roaring fire |
| 85 | `mag_frost_lance_1.ogg` to `mag_frost_lance_2.ogg` | Mage, Frost lance: used | 0.9 | no | 2 | spear of ice forming and launching, crystalline |
| 86 | `mag_frost_lance_hit_1.ogg` to `mag_frost_lance_hit_2.ogg` | Mage, Frost lance: it strikes | 1.0 | no | 2 | ice spear shattering |
| 87 | `mag_winters_hold_1.ogg` | Mage, Winters hold: used | 1.2 | no | 1 | freezing wind drawn inwards |
| 88 | `mag_winters_hold_land_1.ogg` | Mage, Winters hold: the blow or effect lands | 2.5 | no | 1 | ice spikes bursting from the floor, deep freezing crack |
| 89 | `rog_slip_1.ogg` to `rog_slip_2.ogg` | Rogue, Slip: used | 0.7 | no | 2 | cloaked figure dashing, soft fast rush of cloth |
| 90 | `rog_ambush_1.ogg` to `rog_ambush_2.ogg` | Rogue, Ambush: used | 0.7 | no | 2 | two daggers striking out of nowhere |
| 91 | `rog_smoke_vial_1.ogg` | Rogue, Smoke vial: used | 0.6 | no | 1 | small glass vial thrown |
| 92 | `rog_smoke_vial_burst_1.ogg` | Rogue, Smoke vial: it bursts | 1.8 | no | 1 | vial breaking, thick smoke billowing out |
| 93 | `rog_nightfall_1.ogg` | Rogue, Nightfall: used | 2.5 | no | 1 | all light sucked out of a room, deep reversed boom, silence |
| 94 | `rng_read_signs_1.ogg` | Ranger, Read signs: used | 1.0 | no | 1 | hand brushing dirt, a quiet breath |
| 95 | `rng_snare_1.ogg` | Ranger, Snare: used | 1.0 | no | 1 | iron trap set, spring ratcheting, click |
| 96 | `rng_snare_sprung_1.ogg` | Ranger, Snare: somebody steps in it | 1.0 | no | 1 | iron jaw trap snapping shut |
| 97 | `rng_break_away_1.ogg` | Ranger, Break away: used | 0.7 | no | 1 | quick leap backwards, cloth and gravel |
| 98 | `rng_pinning_shot_1.ogg` | Ranger, Pinning shot: used | 1.0 | no | 1 | war bow at full draw, powerful release |
| 99 | `rng_pinning_shot_hit_1.ogg` | Ranger, Pinning shot: it strikes | 0.8 | no | 1 | heavy arrow punching in and quivering |
| 100 | `rng_black_rain_1.ogg` | Ranger, Black rain: used | 2.0 | no | 1 | volley of arrows loosed into the sky |
| 101 | `rng_black_rain_arrow_1.ogg` to `rng_black_rain_arrow_4.ogg` | Ranger, Black rain: each arrow lands | 0.4 | no | 4 | one arrow striking the ground |
| 102 | `cle_hallow_1.ogg` | Cleric, Hallow: used | 1.0 | no | 1 | mace struck on the ground |
| 103 | `cle_hallow_land_1.ogg` | Cleric, Hallow: the blow or effect lands | 2.0 | no | 1 | holy light spreading, warm shimmering chime |
| 104 | `cle_rebuke_1.ogg` | Cleric, Rebuke: used | 1.2 | no | 1 | blast of light pushing outwards, deep and brassy |
| 105 | `cle_lifeline_1.ogg` | Cleric, Lifeline: used | 1.5 | no | 1 | healing light, soft rising bells |
| 106 | `cle_judgement_1.ogg` | Cleric, Judgement: used | 1.5 | no | 1 | holy hammer gathering overhead, rising hum |
| 107 | `cle_judgement_land_1.ogg` | Cleric, Judgement: the blow or effect lands | 2.0 | no | 1 | giant hammer of light hitting stone, boom and bell |
| 108 | `cle_last_light_1.ogg` | Cleric, Last light: used | 3.0 | no | 1 | great protective light opening, long choir-like glow without voices |
| 109 | `cle_great_bell_1.ogg` | Cleric, Great bell: used | 4.0 | no | 1 | gigantic church bell struck once beside you |
| 110 | `aftershock_1.ogg` to `aftershock_2.ogg` | A talent adds a second blow or shock | 1.2 | no | 2 | second shock running through a stone floor, dull boom and grit |
| 111 | `aftershock_ice_1.ogg` | The same, from an ice spell | 1.0 | no | 1 | ice cracking outwards in a ring |
| 112 | `aftershock_holy_1.ogg` | The same, from the Cleric | 1.2 | no | 1 | low bell and a wash of holy light |
| 113 | `war_brace_1.ogg` | Warrior, Brace: used | 1.2 | no | 1 | heavy beam dropped across a wooden door |
| 114 | `war_hook_1.ogg` | Warrior, Hook: used | 0.9 | no | 1 | iron chain and hook thrown, links running out |
| 115 | `mag_ward_1.ogg` | Mage, Ward: used | 0.6 | no | 1 | quick magical charge, glassy |
| 116 | `mag_ward_rise_1.ogg` | Mage, Ward: the dome rises | 1.2 | no | 1 | protective dome of energy rising, deep shimmer |
| 117 | `mag_blink_1.ogg` | Mage, Blink: used | 0.6 | no | 1 | short teleport, air snapping shut |
| 118 | `mag_undertow_1.ogg` | Mage, Undertow: used | 1.3 | no | 1 | heavy pull of air towards one point |
| 119 | `mag_chain_lightning_1.ogg` | Mage, Chain lightning: used | 1.0 | no | 1 | lightning cast from a staff, sharp crackle |
| 120 | `mag_chain_lightning_hit_1.ogg` to `mag_chain_lightning_hit_2.ogg` | Mage, Chain lightning: it strikes | 0.6 | no | 2 | lightning arc striking, electric snap |
| 121 | `rog_swap_1.ogg` | Rogue, Swap: used | 0.6 | no | 1 | cloak whipped round, vanishing |
| 122 | `rog_swap_arrive_1.ogg` | Rogue, Trade Places: both arrive | 0.6 | no | 1 | person appearing out of thin air, soft pop and chime |
| 123 | `rog_caltrops_land_1.ogg` | Rogue, Caltrops: the blow or effect lands | 0.8 | no | 1 | handful of iron spikes scattering on stone |
| 124 | `rog_decoy_rattle_1.ogg` to `rog_decoy_rattle_2.ogg` | Rogue, Decoy Whistle: now and then while it runs | 0.4 | no | 2 | small metal trinket rattling |
| 125 | `rog_mirrorwalk_1.ogg` | Rogue, Mirrorwalk: used | 1.2 | no | 1 | mirror surface splitting into copies, glassy sweep |
| 126 | `rng_flare_arrow_burn_1.ogg` | Ranger, Flare arrow: for as long as it burns | 6 | yes | 1 | bright flare hissing and spitting |
| 127 | `rng_powder_fuse_1.ogg` | Ranger, Powder Arrow: before it goes off | 1.0 | no | 1 | short gunpowder fuse sizzling |
| 128 | `rng_long_hunt_1.ogg` | Ranger, Long hunt: used | 2.0 | no | 1 | distant hunting horn, low and calling |
| 129 | `cle_intercede_1.ogg` | Cleric, Intercede: used | 0.8 | no | 1 | rush of holy light, short bright chime |
| 130 | `cle_kindred_ward_1.ogg` | Cleric, Kindred ward: used | 1.0 | no | 1 | two soft bells ringing together, protective |
| 131 | `cle_light_wall_1.ogg` | Cleric, Light wall: used | 0.7 | no | 1 | mace struck on stone, calling something up |
| 132 | `cle_light_wall_rise_1.ogg` | Cleric, Wall of Light: the wall rises | 1.5 | no | 1 | wall of light rising, warm steady glow |
| 133 | `ability_1.ogg` | Any ability without its own sound | 0.6 | no | 1 | short magical activation, neutral |
| 134 | `ability_loud_1.ogg` | Any noisy ability without its own sound | 0.8 | no | 1 | forceful activation, low thump |
| 135 | `ability_ultimate_1.ogg` | Any ultimate without its own sound | 1.5 | no | 1 | great power released |
| 136 | `missile_hit_1.ogg` | An ability missile without its own hit sound lands | 0.7 | no | 1 | magical missile striking |

## Priority 4: places

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 137 | `amb_town_1.ogg` | Background in the village | 22 | yes | 1 | quiet village afternoon, birds, light wind, distant smithy |
| 138 | `amb_mansion_1.ogg` | Background on floor 1 | 22 | yes | 1 | old cursed mansion at night, wind in the walls, floorboards settling |
| 139 | `amb_dungeon_1.ogg` | Background on floor 2 | 22 | yes | 1 | damp stone dungeon, water drips, far-off drums |
| 140 | `amb_depths_1.ogg` | Background on floor 3 | 22 | yes | 1 | deep volcanic cavern, low rumble, faint crystal hum |
| 141 | `door_open_1.ogg` to `door_open_2.ogg` | A door opens | 1.0 | no | 2 | heavy wooden door creaking open, iron latch |
| 142 | `door_close_1.ogg` to `door_close_2.ogg` | A door closes | 0.9 | no | 2 | heavy wooden door shutting |
| 143 | `door_lock_1.ogg` | A door is locked or unlocked | 0.8 | no | 1 | iron bolt sliding into place |
| 144 | `lift_bell_1.ogg` | A lift is called, heard very far away | 5 | no | 1 | large iron bell tolling twice |
| 145 | `lift_arrive_1.ogg` | A lift arrives | 6 | no | 1 | chain-driven platform clanking to a stop |
| 146 | `lamp_out_1.ogg` | A player puts out a lamp | 0.5 | no | 1 | flame snuffed out |
| 147 | `lamp_light_1.ogg` | A player lights a lamp | 0.7 | no | 1 | torch catching fire |
| 148 | `chest_open_1.ogg` to `chest_open_2.ogg` | A chest or body is opened | 0.9 | no | 2 | old wooden chest opening |

## Priority 5: menus and news

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 149 | `ui_click_1.ogg` | A menu button is pressed | 0.5 | no | 1 | soft wooden tap |
| 150 | `bag_open_1.ogg` | The bag or a stall window opens | 0.6 | no | 1 | leather bag unbuckled |
| 151 | `bag_close_1.ogg` | The bag or a stall window closes | 0.5 | no | 1 | leather bag closed |
| 152 | `coins_1.ogg` to `coins_2.ogg` | Gold changes hands at a stall | 0.7 | no | 2 | handful of gold coins |
| 153 | `floor_arrive_1.ogg` | Arriving on a dungeon floor | 3.0 | no | 1 | low ominous orchestral hit, dark fantasy |
| 154 | `you_died_1.ogg` | You die | 3.0 | no | 1 | sad low bell and fading strings |
| 155 | `back_in_town_1.ogg` | You get back to the village alive | 3.0 | no | 1 | warm short horn phrase, safe at home |

## Priority 5: added with build 1.3

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 156 | `hit_wood_1.ogg` to `hit_wood_3.ogg` | A blow lands on a Mimic | 0.5 | no | 3 | blade biting into an old oak chest, splintering |
| 157 | `nec_raise_1.ogg` | Necromancer, raise | 1.2 | no | 1 | whispered call to the dead, low hollow magic, no words |
| 158 | `servant_rise_1.ogg` | Necromancer's servants, rise | 1.2 | no | 1 | skeleton clawing up through earth and stone, bones clicking together |
| 159 | `servant_crumble_1.ogg` | Necromancer's servants, crumble | 1.0 | no | 1 | skeleton falling apart, bones scattering on stone |
| 160 | `nec_grasp_1.ogg` | Necromancer, grasp | 0.8 | no | 1 | staff struck on the floor, dull hollow thump |
| 161 | `nec_grasp_land_1.ogg` | Necromancer, grasp land | 1.4 | no | 1 | many bony hands bursting out of the ground |
| 162 | `nec_spear_1.ogg` | Necromancer, spear | 0.7 | no | 1 | long spear of bone launched, dry and sharp |
| 163 | `nec_spear_hit_1.ogg` | Necromancer, spear hit | 0.9 | no | 1 | bone spear hitting and splintering |
| 164 | `nec_burst_1.ogg` | Necromancer, burst | 0.6 | no | 1 | short rising hum before a blast |
| 165 | `nec_burst_land_1.ogg` | Necromancer, burst land | 1.4 | no | 1 | pile of bones exploding, wet crack and rattling shards |
| 166 | `nec_army_1.ogg` | Necromancer, army | 3.0 | no | 1 | graves opening all around, deep rumble and hollow wind |
| 167 | `nec_giant_rise_1.ogg` | Necromancer, giant rise | 2.5 | no | 1 | enormous skeleton rising out of the floor, stone cracking |
| 168 | `nec_upon_1.ogg` | Necromancer, upon | 0.7 | no | 1 | sharp command and a rush of bones leaping |
| 169 | `nec_step_1.ogg` | Necromancer, step | 0.7 | no | 1 | cold air snapping, two bodies changing places |
| 170 | `nec_miasma_1.ogg` | Necromancer, miasma | 0.6 | no | 1 | breath of foul air pushed out |
| 171 | `nec_miasma_rise_1.ogg` | Necromancer, miasma rise | 2.0 | no | 1 | thick poisonous mist hissing out of the ground |
| 172 | `nec_siphon_1.ogg` | Necromancer, siphon | 0.9 | no | 1 | soul torn loose, thin ghostly rush |
| 173 | `drain_1.ogg` | Life drain, drain | 0.7 | no | 1 | life being drawn out, soft inward whoosh |
| 174 | `pal_radiance_1.ogg` | Paladin, radiance | 1.6 | no | 1 | warm light bursting from armour, bright choir-like chime without voices |
| 175 | `pal_smite_1.ogg` | Paladin, smite | 0.8 | no | 1 | heavy blessed blow, steel with a ring of light |
| 176 | `pal_smite_land_1.ogg` | Paladin, smite land | 1.2 | no | 1 | pillar of light striking the floor |
| 177 | `pal_shield_1.ogg` | Paladin, shield | 0.8 | no | 1 | heavy shield thrown spinning through the air |
| 178 | `pal_shield_hit_1.ogg` | Paladin, shield hit | 0.7 | no | 1 | metal shield striking and bouncing off, bright ring |
| 179 | `pal_banner_land_1.ogg` | Paladin, banner land | 1.4 | no | 1 | banner pole rammed into stone, cloth snapping, warm chime |
| 180 | `pal_wings_1.ogg` | Paladin, wings | 1.4 | no | 1 | great wings of light unfolding, powerful upward rush |
| 181 | `pal_wings_land_1.ogg` | Paladin, wings land | 1.8 | no | 1 | armoured knight crashing down in light, boom and bell |
| 182 | `pal_lay_1.ogg` | Paladin, lay | 1.5 | no | 1 | gentle healing light, soft high bells |
| 183 | `pal_lance_1.ogg` | Paladin, lance | 1.0 | no | 1 | charge behind a lance of light, rushing hum |
| 184 | `pal_blind_1.ogg` | Paladin, blind | 1.0 | no | 1 | blinding flash of light, sharp bright burst |
| 185 | `pal_hammer_1.ogg` | Paladin, hammer | 0.7 | no | 1 | war hammer hurled, heavy whoosh |
| 186 | `pal_hammer_hit_1.ogg` | Paladin, hammer hit | 1.0 | no | 1 | hammer of light knocking someone down, deep clang |
| 187 | `pal_sanctum_1.ogg` | Paladin, sanctum | 0.8 | no | 1 | holy power gathering, rising hum |
| 188 | `pal_sanctum_rise_1.ogg` | Paladin, sanctum rise | 2.5 | no | 1 | great dome of light closing, cathedral bell shimmer |
| 189 | `shk_dusk_1.ogg` | Shadow Knight, dusk | 1.6 | no | 1 | darkness pouring out and swallowing the light, low reversed swell |
| 190 | `shk_reap_1.ogg` | Shadow Knight, reap | 0.9 | no | 1 | huge blade sweeping wide, hungry low howl |
| 191 | `shk_step_1.ogg` | Shadow Knight, step | 0.7 | no | 1 | melting into shadow, muffled rush |
| 192 | `shk_spikes_1.ogg` | Shadow Knight, spikes | 1.0 | no | 1 | shadow gathering under the floor, low growl of stone |
| 193 | `shk_spikes_land_1.ogg` | Shadow Knight, spikes land | 1.0 | no | 1 | black spikes bursting out of the ground, sharp stabs |
| 194 | `shk_eclipse_1.ogg` | Shadow Knight, eclipse | 3.0 | no | 1 | sun going out, all sound sucked in, then a huge dark boom |
| 195 | `shk_price_1.ogg` | Shadow Knight, price | 0.9 | no | 1 | blade drawn across a palm, blood bursting outwards |
| 196 | `shk_lance_1.ogg` | Shadow Knight, lance | 0.8 | no | 1 | dark lance thrown, tearing whisper |
| 197 | `shk_chains_1.ogg` | Shadow Knight, chains | 1.2 | no | 1 | black iron chains whipping out of the floor and snapping tight |
| 198 | `shk_terror_1.ogg` | Shadow Knight, terror | 1.4 | no | 1 | monstrous shadow rearing up, dreadful low roar, no words |
| 199 | `shk_blade_1.ogg` | Shadow Knight, blade | 1.8 | no | 1 | sword drinking in darkness, ringing low steel |
| 200 | `boss_cast_1.ogg` | Floor boss, cast | 1.5 | no | 1 | huge creature drawing breath, power gathering |
| 201 | `boss_blast_1.ogg` to `boss_blast_2.ogg` | Floor boss, blast | 1.2 | no | 2 | magical circle on a stone floor bursting upwards, deep crack |
| 202 | `boss_puff_1.ogg` | Floor boss, puff | 0.9 | no | 1 | body turning to smoke, thick rush of air |
| 203 | `trap_click_1.ogg` | A trapped chest is touched | 0.8 | no | 1 | hidden trap triggered, sharp click and a spring twang |
| 204 | `trap_darts_1.ogg` | Darts fly out of a chest | 1.0 | no | 1 | small darts shot out of a wall trap, airy thwips |
| 205 | `trap_fire_1.ogg` | A chest bursts into flame | 1.6 | no | 1 | sudden jet of flame bursting out with a roar |
| 206 | `trap_alarm_1.ogg` | A chest alarm rings, four times over | 1.05 | no | 1 | small iron alarm bell rung fast and frantically |
| 207 | `trap_disarm_1.ogg` | A trap is taken apart | 1.0 | no | 1 | small gears clicking and a satisfying metal unlock |
| 208 | `mimic_reveal_1.ogg` | A chest turns out to be a mimic | 1.4 | no | 1 | chest lid slamming open, wooden crack and a wet snarl |
| 209 | `shrine_pray_1.ogg` | Every 1.6 s while praying at a loud shrine | 1.9 | no | 1 | ancient shrine waking, resonant drone and airy whispers without words |
| 210 | `shrine_bless_1.ogg` | A shrine gives its gift | 2.0 | no | 1 | warm stone hum blooming into soft golden chimes |
| 211 | `soul_return_1.ogg` | A fallen teammate stands up again | 2.7 | no | 1 | ghostly rush drawn in, then a hopeful bell and a warm glow |
| 212 | `dark_toll_1.ogg` | The darkness is about to close in, or closes | 5.0 | no | 1 | deep distant bell tolling once, low rumble |
| 213 | `boss_bell_1.ogg` | A floor boss wakes, and again faster when it rages | 4.0 | no | 1 | massive low bell with a deep drum and a menacing swell |
| 214 | `fire_crackle_1.ogg` | Every burning torch, brazier and candle | 8 | yes | 1 | small torch fire crackling steadily |
| 215 | `voice_mimic_attack_1.ogg` to `voice_mimic_attack_2.ogg` | Mimic winds up a blow | 0.8 | no | 2 | creaking lid, snapping wooden teeth, wet growl; aggressive, short |
| 216 | `voice_mimic_hurt_1.ogg` to `voice_mimic_hurt_2.ogg` | Mimic is struck | 0.5 | no | 2 | creaking lid, snapping wooden teeth, wet growl; short pain reaction |
| 217 | `voice_mimic_death_1.ogg` | Mimic dies | 1.5 | no | 1 | creaking lid, snapping wooden teeth, wet growl; dying, fading out |
| 218 | `voice_mimic_idle_1.ogg` to `voice_mimic_idle_2.ogg` | Mimic is near and has not attacked | 2 | no | 2 | creaking lid, snapping wooden teeth, wet growl; quiet, restless |
