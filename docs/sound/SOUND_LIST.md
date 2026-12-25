# Sound list for Lewter

Made from `docs/specs/SPEC_SOUND.md` on 2026-12-25: 155 sounds, 253 files counting variations.

- **Order:** work from the top and stop when the credits run out. The free ElevenLabs plan has 10,000 credits a month; check the real cost of the first sound before making more. Buy or upgrade nothing.
- **If one generation returns several variations,** use those as the takes instead of generating again.
- **Files:** put them in `assets/sounds/`, named as below. The name before the last number is the cue the game plays, so keep it exact. If the format isn't mp3, keep the name and change the ending.
- **Add to every prompt:** "dry, close, game sound effect, no music, no voice". For monsters use "no words" instead of "no voice". For loops add "seamless loop". `floor_arrive`, `you_died` and `back_in_town` may be musical, so leave out "no music" there.
- **Style:** heavy, close and physical (wood, iron, stone, cloth). Bright storybook fantasy, not horror, no gore. The attack starts at once, with no silence before it and little echo, because the game adds each floor's.
- **Loops:** the ends must join without a click. Seconds are targets; a little shorter is fine, much longer is not.
- **Licence:** sounds from the free plan are placeholders (see SPEC_SOUND). Log each file in `docs/sound/SOUND_LOG.md`: file name, final prompt, settings, credits used, date, "ElevenLabs, free plan".
- **Don't** upload to Roblox, change code or merge to main; that happens in the sound thread.

## Priority 1: heard every few seconds

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 1 | `swing_light_1.mp3` to `swing_light_3.mp3` | Light attack, players and monsters | 0.5 | no | 3 | quick sword swish through air |
| 2 | `swing_heavy_1.mp3` to `swing_heavy_3.mp3` | Heavy attack by a player | 0.8 | no | 3 | heavy two-handed sword swing, deep whoosh |
| 3 | `bow_shot_1.mp3` to `bow_shot_3.mp3` | Any bow or crossbow shot, and skeleton or goblin archers | 0.7 | no | 3 | wooden bow string release, arrow leaving fast |
| 4 | `hit_flesh_1.mp3` to `hit_flesh_4.mp3` | A blow lands on a player or a living monster | 0.5 | no | 4 | blade striking a padded body, solid thud |
| 5 | `hit_bone_1.mp3` to `hit_bone_3.mp3` | A blow lands on a skeleton | 0.5 | no | 3 | blade cracking dry bones, clatter |
| 6 | `hit_stone_1.mp3` to `hit_stone_3.mp3` | A blow lands on a Geode or Stone Golem | 0.6 | no | 3 | sword chipping solid rock, sharp clack |
| 7 | `hit_slime_1.mp3` to `hit_slime_3.mp3` | A blow lands on an ooze | 0.5 | no | 3 | blade slapping into thick jelly, wet squelch |
| 8 | `hit_ghost_1.mp3` to `hit_ghost_2.mp3` | A blow lands on a ghost | 0.6 | no | 2 | blade passing through a spirit, airy hiss with a faint chime |
| 9 | `block_1.mp3` to `block_3.mp3` | A blow is blocked | 0.6 | no | 3 | sword stopped by a wooden shield with an iron rim |
| 10 | `perfect_block_1.mp3` to `perfect_block_2.mp3` | A perfectly timed block | 1.2 | no | 2 | ringing steel deflection, bright clang that sings out |
| 11 | `guard_break_1.mp3` to `guard_break_2.mp3` | A guard is broken | 1.0 | no | 2 | wooden shield battered aside, crack and iron rattle |
| 12 | `knocked_down_1.mp3` to `knocked_down_2.mp3` | Someone is knocked to the floor | 0.8 | no | 2 | armoured body falling onto a stone floor |
| 13 | `slammed_1.mp3` to `slammed_2.mp3` | Someone is thrown into a wall or door | 1.0 | no | 2 | body thrown hard into a stone wall, crunching thud, falling grit |
| 14 | `shoved_1.mp3` to `shoved_2.mp3` | Someone is shoved back | 0.6 | no | 2 | shield shoved into armour, blunt metal bump |
| 15 | `rooted_1.mp3` | Someone is held in place | 1.0 | no | 1 | iron chains snapping tight |
| 16 | `backstab_1.mp3` to `backstab_2.mp3` | A hit from behind | 0.7 | no | 2 | dagger driven in deep, sharp and heavy |
| 17 | `wind_up_1.mp3` to `wind_up_2.mp3` | An ability with a wind-up starts | 0.8 | no | 2 | weapon drawn back, leather creak and rising metal scrape |
| 18 | `step_stone_1.mp3` to `step_stone_6.mp3` | Footstep on stone | 0.4 | no | 6 | one leather boot step on stone |
| 19 | `step_wood_1.mp3` to `step_wood_6.mp3` | Footstep on wood (mansion) | 0.4 | no | 6 | one leather boot step on old floorboards, slight creak |
| 20 | `step_carpet_1.mp3` to `step_carpet_4.mp3` | Footstep on carpet (mansion) | 0.4 | no | 4 | one soft boot step on thick carpet |
| 21 | `step_grass_1.mp3` to `step_grass_4.mp3` | Footstep on grass (village) | 0.4 | no | 4 | one boot step on grass |
| 22 | `step_armour_1.mp3` to `step_armour_4.mp3` | Added to each footstep in noisy armour | 0.4 | no | 4 | chainmail and plate jingle from one step |

## Priority 2: monsters

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 23 | `voice_skeleton_attack_1.mp3` to `voice_skeleton_attack_2.mp3` | Skeleton, Skeleton Archer winds up a blow (the warning players listen for) | 0.8 | no | 2 | rattling bones, clacking jaw, hollow breath; aggressive, short |
| 24 | `voice_ghost_attack_1.mp3` to `voice_ghost_attack_2.mp3` | Candle Ghost winds up a blow (the warning players listen for) | 0.8 | no | 2 | airy moan with a flickering candle flame; aggressive, short |
| 25 | `voice_thrall_attack_1.mp3` to `voice_thrall_attack_2.mp3` | Cursed Thrall winds up a blow (the warning players listen for) | 0.8 | no | 2 | hoarse, tired human groan; aggressive, short |
| 26 | `voice_werewolf_attack_1.mp3` to `voice_werewolf_attack_2.mp3` | Werewolf winds up a blow (the warning players listen for) | 0.8 | no | 2 | deep wolf growl, snarl, short howl; aggressive, short |
| 27 | `voice_vampire_attack_1.mp3` to `voice_vampire_attack_2.mp3` | Vampire winds up a blow (the warning players listen for) | 0.8 | no | 2 | cold hiss, cloak flutter, sharp inhale; aggressive, short |
| 28 | `voice_goblin_attack_1.mp3` to `voice_goblin_attack_2.mp3` | Goblin, Goblin Archer winds up a blow (the warning players listen for) | 0.8 | no | 2 | small raspy cackle and yelp; aggressive, short |
| 29 | `voice_ooze_attack_1.mp3` to `voice_ooze_attack_2.mp3` | Ooze Cube, Little Ooze winds up a blow (the warning players listen for) | 0.8 | no | 2 | thick bubbling, gloopy stretch and pop; aggressive, short |
| 30 | `voice_gnoll_attack_1.mp3` to `voice_gnoll_attack_2.mp3` | Gnoll winds up a blow (the warning players listen for) | 0.8 | no | 2 | hyena laugh and bark; aggressive, short |
| 31 | `voice_troll_attack_1.mp3` to `voice_troll_attack_2.mp3` | Troll winds up a blow (the warning players listen for) | 0.8 | no | 2 | huge slow grunt and bellow; aggressive, short |
| 32 | `voice_imp_attack_1.mp3` to `voice_imp_attack_2.mp3` | Imp winds up a blow (the warning players listen for) | 0.8 | no | 2 | tiny shrill chitter with crackling embers; aggressive, short |
| 33 | `voice_golem_attack_1.mp3` to `voice_golem_attack_2.mp3` | Geode, Stone Golem winds up a blow (the warning players listen for) | 0.8 | no | 2 | grinding boulders with a crystal ring; aggressive, short |
| 34 | `voice_demon_attack_1.mp3` to `voice_demon_attack_2.mp3` | Demon Brute winds up a blow (the warning players listen for) | 0.8 | no | 2 | massive bull-like roar, furnace breath; aggressive, short |
| 35 | `voice_skeleton_hurt_1.mp3` to `voice_skeleton_hurt_2.mp3` | Skeleton, Skeleton Archer is struck | 0.5 | no | 2 | rattling bones, clacking jaw, hollow breath; short pain reaction |
| 36 | `voice_ghost_hurt_1.mp3` to `voice_ghost_hurt_2.mp3` | Candle Ghost is struck | 0.5 | no | 2 | airy moan with a flickering candle flame; short pain reaction |
| 37 | `voice_thrall_hurt_1.mp3` to `voice_thrall_hurt_2.mp3` | Cursed Thrall is struck | 0.5 | no | 2 | hoarse, tired human groan; short pain reaction |
| 38 | `voice_werewolf_hurt_1.mp3` to `voice_werewolf_hurt_2.mp3` | Werewolf is struck | 0.5 | no | 2 | deep wolf growl, snarl, short howl; short pain reaction |
| 39 | `voice_vampire_hurt_1.mp3` to `voice_vampire_hurt_2.mp3` | Vampire is struck | 0.5 | no | 2 | cold hiss, cloak flutter, sharp inhale; short pain reaction |
| 40 | `voice_goblin_hurt_1.mp3` to `voice_goblin_hurt_2.mp3` | Goblin, Goblin Archer is struck | 0.5 | no | 2 | small raspy cackle and yelp; short pain reaction |
| 41 | `voice_ooze_hurt_1.mp3` to `voice_ooze_hurt_2.mp3` | Ooze Cube, Little Ooze is struck | 0.5 | no | 2 | thick bubbling, gloopy stretch and pop; short pain reaction |
| 42 | `voice_gnoll_hurt_1.mp3` to `voice_gnoll_hurt_2.mp3` | Gnoll is struck | 0.5 | no | 2 | hyena laugh and bark; short pain reaction |
| 43 | `voice_troll_hurt_1.mp3` to `voice_troll_hurt_2.mp3` | Troll is struck | 0.5 | no | 2 | huge slow grunt and bellow; short pain reaction |
| 44 | `voice_imp_hurt_1.mp3` to `voice_imp_hurt_2.mp3` | Imp is struck | 0.5 | no | 2 | tiny shrill chitter with crackling embers; short pain reaction |
| 45 | `voice_golem_hurt_1.mp3` to `voice_golem_hurt_2.mp3` | Geode, Stone Golem is struck | 0.5 | no | 2 | grinding boulders with a crystal ring; short pain reaction |
| 46 | `voice_demon_hurt_1.mp3` to `voice_demon_hurt_2.mp3` | Demon Brute is struck | 0.5 | no | 2 | massive bull-like roar, furnace breath; short pain reaction |
| 47 | `voice_skeleton_death_1.mp3` | Skeleton, Skeleton Archer dies | 1.5 | no | 1 | rattling bones, clacking jaw, hollow breath; dying, fading out |
| 48 | `voice_ghost_death_1.mp3` | Candle Ghost dies | 1.5 | no | 1 | airy moan with a flickering candle flame; dying, fading out |
| 49 | `voice_thrall_death_1.mp3` | Cursed Thrall dies | 1.5 | no | 1 | hoarse, tired human groan; dying, fading out |
| 50 | `voice_werewolf_death_1.mp3` | Werewolf dies | 1.5 | no | 1 | deep wolf growl, snarl, short howl; dying, fading out |
| 51 | `voice_vampire_death_1.mp3` | Vampire dies | 1.5 | no | 1 | cold hiss, cloak flutter, sharp inhale; dying, fading out |
| 52 | `voice_goblin_death_1.mp3` | Goblin, Goblin Archer dies | 1.5 | no | 1 | small raspy cackle and yelp; dying, fading out |
| 53 | `voice_ooze_death_1.mp3` | Ooze Cube, Little Ooze dies | 1.5 | no | 1 | thick bubbling, gloopy stretch and pop; dying, fading out |
| 54 | `voice_gnoll_death_1.mp3` | Gnoll dies | 1.5 | no | 1 | hyena laugh and bark; dying, fading out |
| 55 | `voice_troll_death_1.mp3` | Troll dies | 1.5 | no | 1 | huge slow grunt and bellow; dying, fading out |
| 56 | `voice_imp_death_1.mp3` | Imp dies | 1.5 | no | 1 | tiny shrill chitter with crackling embers; dying, fading out |
| 57 | `voice_golem_death_1.mp3` | Geode, Stone Golem dies | 1.5 | no | 1 | grinding boulders with a crystal ring; dying, fading out |
| 58 | `voice_demon_death_1.mp3` | Demon Brute dies | 1.5 | no | 1 | massive bull-like roar, furnace breath; dying, fading out |
| 59 | `voice_skeleton_idle_1.mp3` to `voice_skeleton_idle_2.mp3` | Skeleton, Skeleton Archer is near and has not attacked | 2 | no | 2 | rattling bones, clacking jaw, hollow breath; quiet, restless |
| 60 | `voice_ghost_idle_1.mp3` to `voice_ghost_idle_2.mp3` | Candle Ghost is near and has not attacked | 2 | no | 2 | airy moan with a flickering candle flame; quiet, restless |
| 61 | `voice_thrall_idle_1.mp3` to `voice_thrall_idle_2.mp3` | Cursed Thrall is near and has not attacked | 2 | no | 2 | hoarse, tired human groan; quiet, restless |
| 62 | `voice_werewolf_idle_1.mp3` to `voice_werewolf_idle_2.mp3` | Werewolf is near and has not attacked | 2 | no | 2 | deep wolf growl, snarl, short howl; quiet, restless |
| 63 | `voice_vampire_idle_1.mp3` to `voice_vampire_idle_2.mp3` | Vampire is near and has not attacked | 2 | no | 2 | cold hiss, cloak flutter, sharp inhale; quiet, restless |
| 64 | `voice_goblin_idle_1.mp3` to `voice_goblin_idle_2.mp3` | Goblin, Goblin Archer is near and has not attacked | 2 | no | 2 | small raspy cackle and yelp; quiet, restless |
| 65 | `voice_ooze_idle_1.mp3` to `voice_ooze_idle_2.mp3` | Ooze Cube, Little Ooze is near and has not attacked | 2 | no | 2 | thick bubbling, gloopy stretch and pop; quiet, restless |
| 66 | `voice_gnoll_idle_1.mp3` to `voice_gnoll_idle_2.mp3` | Gnoll is near and has not attacked | 2 | no | 2 | hyena laugh and bark; quiet, restless |
| 67 | `voice_troll_idle_1.mp3` to `voice_troll_idle_2.mp3` | Troll is near and has not attacked | 2 | no | 2 | huge slow grunt and bellow; quiet, restless |
| 68 | `voice_imp_idle_1.mp3` to `voice_imp_idle_2.mp3` | Imp is near and has not attacked | 2 | no | 2 | tiny shrill chitter with crackling embers; quiet, restless |
| 69 | `voice_golem_idle_1.mp3` to `voice_golem_idle_2.mp3` | Geode, Stone Golem is near and has not attacked | 2 | no | 2 | grinding boulders with a crystal ring; quiet, restless |
| 70 | `voice_demon_idle_1.mp3` to `voice_demon_idle_2.mp3` | Demon Brute is near and has not attacked | 2 | no | 2 | massive bull-like roar, furnace breath; quiet, restless |

## Priority 3: abilities

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 71 | `war_hold_the_line_1.mp3` | Warrior, Hold the line: used | 1.0 | no | 1 | heavy shield planted into the ground |
| 72 | `war_shield_charge_1.mp3` | Warrior, Shield charge: used | 1.2 | no | 1 | armoured warrior bursting into a run behind a shield |
| 73 | `war_cleave_1.mp3` to `war_cleave_2.mp3` | Warrior, Cleave: used | 0.9 | no | 2 | huge axe sweeping in a wide circle |
| 74 | `war_crush_1.mp3` | Warrior, Crush: used | 0.8 | no | 1 | great hammer swung overhead, falling whoosh |
| 75 | `war_crush_land_1.mp3` to `war_crush_land_2.mp3` | Warrior, Crush: the blow or effect lands | 1.4 | no | 2 | great hammer smashing a stone floor, slabs cracking |
| 76 | `war_groundbreaker_1.mp3` | Warrior, Groundbreaker: used | 0.9 | no | 1 | enormous weapon brought down, rushing air |
| 77 | `war_groundbreaker_land_1.mp3` | Warrior, Groundbreaker: the blow or effect lands | 2.5 | no | 1 | the ground bursting open in waves, deep boom, falling stone |
| 78 | `mag_firebolt_1.mp3` to `mag_firebolt_2.mp3` | Mage, Firebolt: used | 0.9 | no | 2 | fireball thrown, fast roaring ignition |
| 79 | `mag_firebolt_hit_1.mp3` to `mag_firebolt_hit_2.mp3` | Mage, Firebolt: it strikes | 1.2 | no | 2 | fireball bursting on impact |
| 80 | `mag_kindle_1.mp3` | Mage, Kindle: used | 1.0 | no | 1 | small magical flame coming to life, warm whoomp |
| 81 | `mag_kindle_burn_1.mp3` | Mage, Kindle: for as long as it burns | 8 | yes | 1 | steady floating magical flame |
| 82 | `mag_kindle_burst_1.mp3` | Mage, Kindle: it bursts | 1.8 | no | 1 | magical flame exploding, wide fiery blast |
| 83 | `mag_flame_wall_1.mp3` | Mage, Flame wall: used | 1.5 | no | 1 | line of fire erupting from the floor |
| 84 | `mag_flame_wall_burn_1.mp3` | Mage, Flame wall: for as long as it burns | 10 | yes | 1 | tall wall of roaring fire |
| 85 | `mag_frost_lance_1.mp3` to `mag_frost_lance_2.mp3` | Mage, Frost lance: used | 0.9 | no | 2 | spear of ice forming and launching, crystalline |
| 86 | `mag_frost_lance_hit_1.mp3` to `mag_frost_lance_hit_2.mp3` | Mage, Frost lance: it strikes | 1.0 | no | 2 | ice spear shattering |
| 87 | `mag_winters_hold_1.mp3` | Mage, Winters hold: used | 1.2 | no | 1 | freezing wind drawn inwards |
| 88 | `mag_winters_hold_land_1.mp3` | Mage, Winters hold: the blow or effect lands | 2.5 | no | 1 | ice spikes bursting from the floor, deep freezing crack |
| 89 | `rog_slip_1.mp3` to `rog_slip_2.mp3` | Rogue, Slip: used | 0.7 | no | 2 | cloaked figure dashing, soft fast rush of cloth |
| 90 | `rog_ambush_1.mp3` to `rog_ambush_2.mp3` | Rogue, Ambush: used | 0.7 | no | 2 | two daggers striking out of nowhere |
| 91 | `rog_smoke_vial_1.mp3` | Rogue, Smoke vial: used | 0.6 | no | 1 | small glass vial thrown |
| 92 | `rog_smoke_vial_burst_1.mp3` | Rogue, Smoke vial: it bursts | 1.8 | no | 1 | vial breaking, thick smoke billowing out |
| 93 | `rog_nightfall_1.mp3` | Rogue, Nightfall: used | 2.5 | no | 1 | all light sucked out of a room, deep reversed boom, silence |
| 94 | `rng_read_signs_1.mp3` | Ranger, Read signs: used | 1.0 | no | 1 | hand brushing dirt, a quiet breath |
| 95 | `rng_snare_1.mp3` | Ranger, Snare: used | 1.0 | no | 1 | iron trap set, spring ratcheting, click |
| 96 | `rng_snare_sprung_1.mp3` | Ranger, Snare: somebody steps in it | 1.0 | no | 1 | iron jaw trap snapping shut |
| 97 | `rng_break_away_1.mp3` | Ranger, Break away: used | 0.7 | no | 1 | quick leap backwards, cloth and gravel |
| 98 | `rng_pinning_shot_1.mp3` | Ranger, Pinning shot: used | 1.0 | no | 1 | war bow at full draw, powerful release |
| 99 | `rng_pinning_shot_hit_1.mp3` | Ranger, Pinning shot: it strikes | 0.8 | no | 1 | heavy arrow punching in and quivering |
| 100 | `rng_black_rain_1.mp3` | Ranger, Black rain: used | 2.0 | no | 1 | volley of arrows loosed into the sky |
| 101 | `rng_black_rain_arrow_1.mp3` to `rng_black_rain_arrow_4.mp3` | Ranger, Black rain: each arrow lands | 0.4 | no | 4 | one arrow striking the ground |
| 102 | `cle_hallow_1.mp3` | Cleric, Hallow: used | 1.0 | no | 1 | mace struck on the ground |
| 103 | `cle_hallow_land_1.mp3` | Cleric, Hallow: the blow or effect lands | 2.0 | no | 1 | holy light spreading, warm shimmering chime |
| 104 | `cle_rebuke_1.mp3` | Cleric, Rebuke: used | 1.2 | no | 1 | blast of light pushing outwards, deep and brassy |
| 105 | `cle_lifeline_1.mp3` | Cleric, Lifeline: used | 1.5 | no | 1 | healing light, soft rising bells |
| 106 | `cle_judgement_1.mp3` | Cleric, Judgement: used | 1.5 | no | 1 | holy hammer gathering overhead, rising hum |
| 107 | `cle_judgement_land_1.mp3` | Cleric, Judgement: the blow or effect lands | 2.0 | no | 1 | giant hammer of light hitting stone, boom and bell |
| 108 | `cle_last_light_1.mp3` | Cleric, Last light: used | 3.0 | no | 1 | great protective light opening, long choir-like glow without voices |
| 109 | `cle_great_bell_1.mp3` | Cleric, Great bell: used | 4.0 | no | 1 | gigantic church bell struck once beside you |
| 110 | `aftershock_1.mp3` to `aftershock_2.mp3` | A talent adds a second blow or shock | 1.2 | no | 2 | second shock running through a stone floor, dull boom and grit |
| 111 | `aftershock_ice_1.mp3` | The same, from an ice spell | 1.0 | no | 1 | ice cracking outwards in a ring |
| 112 | `aftershock_holy_1.mp3` | The same, from the Cleric | 1.2 | no | 1 | low bell and a wash of holy light |
| 113 | `war_brace_1.mp3` | Warrior, Brace: used | 1.2 | no | 1 | heavy beam dropped across a wooden door |
| 114 | `war_hook_1.mp3` | Warrior, Hook: used | 0.9 | no | 1 | iron chain and hook thrown, links running out |
| 115 | `mag_ward_1.mp3` | Mage, Ward: used | 0.6 | no | 1 | quick magical charge, glassy |
| 116 | `mag_ward_rise_1.mp3` | Mage, Ward: the dome rises | 1.2 | no | 1 | protective dome of energy rising, deep shimmer |
| 117 | `mag_blink_1.mp3` | Mage, Blink: used | 0.6 | no | 1 | short teleport, air snapping shut |
| 118 | `mag_undertow_1.mp3` | Mage, Undertow: used | 1.3 | no | 1 | heavy pull of air towards one point |
| 119 | `mag_chain_lightning_1.mp3` | Mage, Chain lightning: used | 1.0 | no | 1 | lightning cast from a staff, sharp crackle |
| 120 | `mag_chain_lightning_hit_1.mp3` to `mag_chain_lightning_hit_2.mp3` | Mage, Chain lightning: it strikes | 0.6 | no | 2 | lightning arc striking, electric snap |
| 121 | `rog_swap_1.mp3` | Rogue, Swap: used | 0.6 | no | 1 | cloak whipped round, vanishing |
| 122 | `rog_swap_arrive_1.mp3` | Rogue, Trade Places: both arrive | 0.6 | no | 1 | person appearing out of thin air, soft pop and chime |
| 123 | `rog_caltrops_land_1.mp3` | Rogue, Caltrops: the blow or effect lands | 0.8 | no | 1 | handful of iron spikes scattering on stone |
| 124 | `rog_decoy_rattle_1.mp3` to `rog_decoy_rattle_2.mp3` | Rogue, Decoy Whistle: now and then while it runs | 0.4 | no | 2 | small metal trinket rattling |
| 125 | `rog_mirrorwalk_1.mp3` | Rogue, Mirrorwalk: used | 1.2 | no | 1 | mirror surface splitting into copies, glassy sweep |
| 126 | `rng_flare_arrow_burn_1.mp3` | Ranger, Flare arrow: for as long as it burns | 6 | yes | 1 | bright flare hissing and spitting |
| 127 | `rng_powder_fuse_1.mp3` | Ranger, Powder Arrow: before it goes off | 1.0 | no | 1 | short gunpowder fuse sizzling |
| 128 | `rng_long_hunt_1.mp3` | Ranger, Long hunt: used | 2.0 | no | 1 | distant hunting horn, low and calling |
| 129 | `cle_intercede_1.mp3` | Cleric, Intercede: used | 0.8 | no | 1 | rush of holy light, short bright chime |
| 130 | `cle_kindred_ward_1.mp3` | Cleric, Kindred ward: used | 1.0 | no | 1 | two soft bells ringing together, protective |
| 131 | `cle_light_wall_1.mp3` | Cleric, Light wall: used | 0.7 | no | 1 | mace struck on stone, calling something up |
| 132 | `cle_light_wall_rise_1.mp3` | Cleric, Wall of Light: the wall rises | 1.5 | no | 1 | wall of light rising, warm steady glow |
| 133 | `ability_1.mp3` | Any ability without its own sound | 0.6 | no | 1 | short magical activation, neutral |
| 134 | `ability_loud_1.mp3` | Any noisy ability without its own sound | 0.8 | no | 1 | forceful activation, low thump |
| 135 | `ability_ultimate_1.mp3` | Any ultimate without its own sound | 1.5 | no | 1 | great power released |
| 136 | `missile_hit_1.mp3` | An ability missile without its own hit sound lands | 0.7 | no | 1 | magical missile striking |

## Priority 4: places

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 137 | `amb_town_1.mp3` | Background in the village | 22 | yes | 1 | quiet village afternoon, birds, light wind, distant smithy |
| 138 | `amb_mansion_1.mp3` | Background on floor 1 | 22 | yes | 1 | old cursed mansion at night, wind in the walls, floorboards settling |
| 139 | `amb_dungeon_1.mp3` | Background on floor 2 | 22 | yes | 1 | damp stone dungeon, water drips, far-off drums |
| 140 | `amb_depths_1.mp3` | Background on floor 3 | 22 | yes | 1 | deep volcanic cavern, low rumble, faint crystal hum |
| 141 | `door_open_1.mp3` to `door_open_2.mp3` | A door opens | 1.0 | no | 2 | heavy wooden door creaking open, iron latch |
| 142 | `door_close_1.mp3` to `door_close_2.mp3` | A door closes | 0.9 | no | 2 | heavy wooden door shutting |
| 143 | `door_lock_1.mp3` | A door is locked or unlocked | 0.8 | no | 1 | iron bolt sliding into place |
| 144 | `lift_bell_1.mp3` | A lift is called, heard very far away | 5 | no | 1 | large iron bell tolling twice |
| 145 | `lift_arrive_1.mp3` | A lift arrives | 6 | no | 1 | chain-driven platform clanking to a stop |
| 146 | `lamp_out_1.mp3` | A player puts out a lamp | 0.5 | no | 1 | flame snuffed out |
| 147 | `lamp_light_1.mp3` | A player lights a lamp | 0.7 | no | 1 | torch catching fire |
| 148 | `chest_open_1.mp3` to `chest_open_2.mp3` | A chest or body is opened | 0.9 | no | 2 | old wooden chest opening |

## Priority 5: menus and news

| # | File name | What triggers it | Seconds | Loops | Variations | Draft prompt |
|---|---|---|---|---|---|---|
| 149 | `ui_click_1.mp3` | A menu button is pressed | 0.5 | no | 1 | soft wooden tap |
| 150 | `bag_open_1.mp3` | The bag or a stall window opens | 0.6 | no | 1 | leather bag unbuckled |
| 151 | `bag_close_1.mp3` | The bag or a stall window closes | 0.5 | no | 1 | leather bag closed |
| 152 | `coins_1.mp3` to `coins_2.mp3` | Gold changes hands at a stall | 0.7 | no | 2 | handful of gold coins |
| 153 | `floor_arrive_1.mp3` | Arriving on a dungeon floor | 3.0 | no | 1 | low ominous orchestral hit, dark fantasy |
| 154 | `you_died_1.mp3` | You die | 3.0 | no | 1 | sad low bell and fading strings |
| 155 | `back_in_town_1.mp3` | You get back to the village alive | 3.0 | no | 1 | warm short horn phrase, safe at home |
