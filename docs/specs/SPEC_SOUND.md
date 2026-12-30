# Spec: Sound v0.1

Version 0.1 · 2026-12-25 · Owner: Lead

## How it works
- Code plays a **cue** by name with `shared/Audio`; `shared/Cues` lists them with volume and reach.
- A cue plays our own takes from `shared/SoundIds`. Until it has any, it plays its stand-ins (`shared/Sounds`), or nothing.
- To add a sound: make it, listen, upload it with `tools/sound/upload.luau` (it writes `SoundIds`), and record it in `docs/sound/SOUND_LOG.md`.
- `client/Soundscape` runs background loops, echo for each floor, and the stings for arriving, dying and getting home.
- `tests/specs/Cue.spec.luau` checks that the code, the cue list and this page agree.

## Licence
The sounds in `assets/sounds` were made on 2026-12-29 (New York) with a paid ElevenLabs plan (Starter). ElevenLabs' help page
says all paid plans include a commercial licence, provided no Beta Services are used, and no credit is needed
([source](https://elevenlabs.io/docs/help-center/legal/can-i-publish-the-content-i-generate-on-the-platform), read
2026-12-29). Sounds made on the free plan can't be used commercially, even after upgrading later: the four `hit_flesh`
placeholders of 2026-12-25 were such sounds. They stay in the game only until the new ones are uploaded.

## The sound of Lewter
Heavy, close and physical: wood, iron, stone, cloth. Bright storybook fantasy, not horror and no gore (R-15). Short
attacks, little built-in echo (the game adds each floor's), no speech, no music under effects. Sound is information
first: you should know what is coming, and from where, with your eyes shut.

Add to every prompt: *"dry, close, game sound effect, no music, no voice"* (monsters: *"no words"*; loops: *"seamless loop"*).

## 1. First batch: what is heard every few seconds

| Cue | Takes | Seconds | Prompt |
|---|---|---|---|
| `swing_light` | 3 | 0.5 | quick sword swish through air |
| `swing_heavy` | 3 | 0.8 | heavy two-handed sword swing, deep whoosh |
| `bow_shot` | 3 | 0.7 | wooden bow string release, arrow leaving fast |
| `hit_flesh` | 4 | 0.5 | blade striking a padded body, solid thud |
| `hit_bone` | 3 | 0.5 | blade cracking dry bones, clatter |
| `hit_stone` | 3 | 0.6 | sword chipping solid rock, sharp clack |
| `hit_slime` | 3 | 0.5 | blade slapping into thick jelly, wet squelch |
| `hit_wood` | 3 | 0.5 | blade biting into an old oak chest, splintering |
| `hit_ghost` | 2 | 0.6 | blade passing through a spirit, airy hiss with a faint chime |
| `block` | 3 | 0.6 | sword stopped by a wooden shield with an iron rim |
| `perfect_block` | 2 | 1.2 | ringing steel deflection, bright clang that sings out |
| `guard_break` | 2 | 1.0 | wooden shield battered aside, crack and iron rattle |
| `knocked_down` | 2 | 0.8 | armoured body falling onto a stone floor |
| `slammed` | 2 | 1.0 | body thrown hard into a stone wall, crunching thud, falling grit |
| `shoved` | 2 | 0.6 | shield shoved into armour, blunt metal bump |
| `rooted` | 1 | 1.0 | iron chains snapping tight |
| `backstab` | 2 | 0.7 | dagger driven in deep, sharp and heavy |
| `wind_up` | 2 | 0.8 | weapon drawn back, leather creak and rising metal scrape |
| `step_stone` | 6 | 0.4 | one leather boot step on stone |
| `step_wood` | 6 | 0.4 | one leather boot step on old floorboards, slight creak |
| `step_carpet` | 4 | 0.4 | one soft boot step on thick carpet |
| `step_grass` | 4 | 0.4 | one boot step on grass |
| `step_armour` | 4 | 0.4 | chainmail and plate jingle from one step |

## 2. Monsters

Four cues each: `voice_<name>_idle` (2 takes, 2 s), `_attack` (2, 0.8 s: the warning before a blow), `_hurt` (2, 0.5 s), `_death` (1, 1.5 s).

| Voice | Who | Character |
|---|---|---|
| `skeleton` | Skeleton, Skeleton Archer | rattling bones, clacking jaw, hollow breath |
| `ghost` | Candle Ghost | airy moan with a flickering candle flame |
| `thrall` | Cursed Thrall | hoarse, tired human groan |
| `werewolf` | Werewolf | deep wolf growl, snarl, short howl |
| `vampire` | Vampire, Countess Velmora | cold hiss, cloak flutter, sharp inhale |
| `goblin` | Goblin, Goblin Archer | small raspy cackle and yelp |
| `ooze` | Ooze Cube, Little Ooze | thick bubbling, gloopy stretch and pop |
| `gnoll` | Gnoll | hyena laugh and bark |
| `troll` | Troll, Mossback the Troll King | huge slow grunt and bellow |
| `imp` | Imp | tiny shrill chitter with crackling embers |
| `golem` | Geode, Stone Golem | grinding boulders with a crystal ring |
| `demon` | Demon Brute, Ashmaw the Crystal Fiend | massive bull-like roar, furnace breath |
| `mimic` | Mimic | creaking lid, snapping wooden teeth, wet growl |

## 3. Abilities

| Cue | Takes | Seconds | Prompt |
|---|---|---|---|
| `war_hold_the_line` | 1 | 1.0 | heavy shield planted into the ground |
| `war_shield_charge` | 1 | 1.2 | armoured warrior bursting into a run behind a shield |
| `war_cleave` | 2 | 0.9 | huge axe sweeping in a wide circle |
| `war_crush` | 1 | 0.8 | great hammer swung overhead, falling whoosh |
| `war_crush_land` | 2 | 1.4 | great hammer smashing a stone floor, slabs cracking |
| `war_groundbreaker` | 1 | 0.9 | enormous weapon brought down, rushing air |
| `war_groundbreaker_land` | 1 | 2.5 | the ground bursting open in waves, deep boom, falling stone |
| `mag_firebolt` | 2 | 0.9 | fireball thrown, fast roaring ignition |
| `mag_firebolt_hit` | 2 | 1.2 | fireball bursting on impact |
| `mag_kindle` | 1 | 1.0 | small magical flame coming to life, warm whoomp |
| `mag_kindle_burn` | 1 | 8, loop | steady floating magical flame |
| `mag_kindle_burst` | 1 | 1.8 | magical flame exploding, wide fiery blast |
| `mag_flame_wall` | 1 | 1.5 | line of fire erupting from the floor |
| `mag_flame_wall_burn` | 1 | 10, loop | tall wall of roaring fire |
| `mag_frost_lance` | 2 | 0.9 | spear of ice forming and launching, crystalline |
| `mag_frost_lance_hit` | 2 | 1.0 | ice spear shattering |
| `mag_winters_hold` | 1 | 1.2 | freezing wind drawn inwards |
| `mag_winters_hold_land` | 1 | 2.5 | ice spikes bursting from the floor, deep freezing crack |
| `rog_slip` | 2 | 0.7 | cloaked figure dashing, soft fast rush of cloth |
| `rog_ambush` | 2 | 0.7 | two daggers striking out of nowhere |
| `rog_smoke_vial` | 1 | 0.6 | small glass vial thrown |
| `rog_smoke_vial_burst` | 1 | 1.8 | vial breaking, thick smoke billowing out |
| `rog_nightfall` | 1 | 2.5 | all light sucked out of a room, deep reversed boom, silence |
| `rng_read_signs` | 1 | 1.0 | hand brushing dirt, a quiet breath |
| `rng_snare` | 1 | 1.0 | iron trap set, spring ratcheting, click |
| `rng_snare_sprung` | 1 | 1.0 | iron jaw trap snapping shut |
| `rng_break_away` | 1 | 0.7 | quick leap backwards, cloth and gravel |
| `rng_pinning_shot` | 1 | 1.0 | war bow at full draw, powerful release |
| `rng_pinning_shot_hit` | 1 | 0.8 | heavy arrow punching in and quivering |
| `rng_black_rain` | 1 | 2.0 | volley of arrows loosed into the sky |
| `rng_black_rain_arrow` | 4 | 0.4 | one arrow striking the ground |
| `cle_hallow` | 1 | 1.0 | mace struck on the ground |
| `cle_hallow_land` | 1 | 2.0 | holy light spreading, warm shimmering chime |
| `cle_rebuke` | 1 | 1.2 | blast of light pushing outwards, deep and brassy |
| `cle_lifeline` | 1 | 1.5 | healing light, soft rising bells |
| `cle_judgement` | 1 | 1.5 | holy hammer gathering overhead, rising hum |
| `cle_judgement_land` | 1 | 2.0 | giant hammer of light hitting stone, boom and bell |
| `cle_last_light` | 1 | 3.0 | great protective light opening, long choir-like glow without voices |
| `cle_great_bell` | 1 | 4.0 | gigantic church bell struck once beside you |
| `aftershock` | 2 | 1.2 | second shock running through a stone floor, dull boom and grit |
| `aftershock_ice` | 1 | 1.0 | ice cracking outwards in a ring |
| `aftershock_holy` | 1 | 1.2 | low bell and a wash of holy light |
| `war_brace` | 1 | 1.2 | heavy beam dropped across a wooden door |
| `war_hook` | 1 | 0.9 | iron chain and hook thrown, links running out |
| `mag_ward` | 1 | 0.6 | quick magical charge, glassy |
| `mag_ward_rise` | 1 | 1.2 | protective dome of energy rising, deep shimmer |
| `mag_blink` | 1 | 0.6 | short teleport, air snapping shut |
| `mag_undertow` | 1 | 1.3 | heavy pull of air towards one point |
| `mag_chain_lightning` | 1 | 1.0 | lightning cast from a staff, sharp crackle |
| `mag_chain_lightning_hit` | 2 | 0.6 | lightning arc striking, electric snap |
| `rog_swap` | 1 | 0.6 | cloak whipped round, vanishing |
| `rog_swap_arrive` | 1 | 0.6 | person appearing out of thin air, soft pop and chime |
| `rog_caltrops_land` | 1 | 0.8 | handful of iron spikes scattering on stone |
| `rog_decoy_rattle` | 2 | 0.4 | small metal trinket rattling |
| `rog_mirrorwalk` | 1 | 1.2 | mirror surface splitting into copies, glassy sweep |
| `rng_flare_arrow_burn` | 1 | 6, loop | bright flare hissing and spitting |
| `rng_powder_fuse` | 1 | 1.0 | short gunpowder fuse sizzling |
| `rng_long_hunt` | 1 | 2.0 | distant hunting horn, low and calling |
| `cle_intercede` | 1 | 0.8 | rush of holy light, short bright chime |
| `cle_kindred_ward` | 1 | 1.0 | two soft bells ringing together, protective |
| `cle_light_wall` | 1 | 0.7 | mace struck on stone, calling something up |
| `cle_light_wall_rise` | 1 | 1.5 | wall of light rising, warm steady glow |
| `nec_raise` | 1 | 1.2 | whispered call to the dead, low hollow magic, no words |
| `servant_rise` | 1 | 1.2 | skeleton clawing up through earth and stone, bones clicking together |
| `servant_crumble` | 1 | 1.0 | skeleton falling apart, bones scattering on stone |
| `nec_grasp` | 1 | 0.8 | staff struck on the floor, dull hollow thump |
| `nec_grasp_land` | 1 | 1.4 | many bony hands bursting out of the ground |
| `nec_spear` | 1 | 0.7 | long spear of bone launched, dry and sharp |
| `nec_spear_hit` | 1 | 0.9 | bone spear hitting and splintering |
| `nec_burst` | 1 | 0.6 | short rising hum before a blast |
| `nec_burst_land` | 1 | 1.4 | pile of bones exploding, wet crack and rattling shards |
| `nec_army` | 1 | 3.0 | graves opening all around, deep rumble and hollow wind |
| `nec_giant_rise` | 1 | 2.5 | enormous skeleton rising out of the floor, stone cracking |
| `nec_upon` | 1 | 0.7 | sharp command and a rush of bones leaping |
| `nec_step` | 1 | 0.7 | cold air snapping, two bodies changing places |
| `nec_miasma` | 1 | 0.6 | breath of foul air pushed out |
| `nec_miasma_rise` | 1 | 2.0 | thick poisonous mist hissing out of the ground |
| `nec_siphon` | 1 | 0.9 | soul torn loose, thin ghostly rush |
| `drain` | 1 | 0.7 | life being drawn out, soft inward whoosh |
| `pal_radiance` | 1 | 1.6 | warm light bursting from armour, bright choir-like chime without voices |
| `pal_smite` | 1 | 0.8 | heavy blessed blow, steel with a ring of light |
| `pal_smite_land` | 1 | 1.2 | pillar of light striking the floor |
| `pal_shield` | 1 | 0.8 | heavy shield thrown spinning through the air |
| `pal_shield_hit` | 1 | 0.7 | metal shield striking and bouncing off, bright ring |
| `pal_banner_land` | 1 | 1.4 | banner pole rammed into stone, cloth snapping, warm chime |
| `pal_wings` | 1 | 1.4 | great wings of light unfolding, powerful upward rush |
| `pal_wings_land` | 1 | 1.8 | armoured knight crashing down in light, boom and bell |
| `pal_lay` | 1 | 1.5 | gentle healing light, soft high bells |
| `pal_lance` | 1 | 1.0 | charge behind a lance of light, rushing hum |
| `pal_blind` | 1 | 1.0 | blinding flash of light, sharp bright burst |
| `pal_hammer` | 1 | 0.7 | war hammer hurled, heavy whoosh |
| `pal_hammer_hit` | 1 | 1.0 | hammer of light knocking someone down, deep clang |
| `pal_sanctum` | 1 | 0.8 | holy power gathering, rising hum |
| `pal_sanctum_rise` | 1 | 2.5 | great dome of light closing, cathedral bell shimmer |
| `shk_dusk` | 1 | 1.6 | darkness pouring out and swallowing the light, low reversed swell |
| `shk_reap` | 1 | 0.9 | huge blade sweeping wide, hungry low howl |
| `shk_step` | 1 | 0.7 | melting into shadow, muffled rush |
| `shk_spikes` | 1 | 1.0 | shadow gathering under the floor, low growl of stone |
| `shk_spikes_land` | 1 | 1.0 | black spikes bursting out of the ground, sharp stabs |
| `shk_eclipse` | 1 | 3.0 | sun going out, all sound sucked in, then a huge dark boom |
| `shk_price` | 1 | 0.9 | blade drawn across a palm, blood bursting outwards |
| `shk_lance` | 1 | 0.8 | dark lance thrown, tearing whisper |
| `shk_chains` | 1 | 1.2 | black iron chains whipping out of the floor and snapping tight |
| `shk_terror` | 1 | 1.4 | monstrous shadow rearing up, dreadful low roar, no words |
| `shk_blade` | 1 | 1.8 | sword drinking in darkness, ringing low steel |
| `boss_cast` | 1 | 1.5 | huge creature drawing breath, power gathering |
| `boss_blast` | 2 | 1.2 | magical circle on a stone floor bursting upwards, deep crack |
| `boss_puff` | 1 | 0.9 | body turning to smoke, thick rush of air |
| `ability` | 1 | 0.6 | short magical activation, neutral |
| `ability_loud` | 1 | 0.8 | forceful activation, low thump |
| `ability_ultimate` | 1 | 1.5 | great power released |
| `missile_hit` | 1 | 0.7 | magical missile striking |

## 4. Places

| Cue | Takes | Seconds | Prompt |
|---|---|---|---|
| `amb_town` | 1 | 22, loop | quiet village afternoon, birds, light wind, distant smithy |
| `amb_mansion` | 1 | 22, loop | old cursed mansion at night, wind in the walls, floorboards settling |
| `amb_dungeon` | 1 | 22, loop | damp stone dungeon, water drips, far-off drums |
| `amb_depths` | 1 | 22, loop | deep volcanic cavern, low rumble, faint crystal hum |
| `door_open` | 2 | 1.0 | heavy wooden door creaking open, iron latch |
| `door_close` | 2 | 0.9 | heavy wooden door shutting |
| `door_lock` | 1 | 0.8 | iron bolt sliding into place |
| `lift_bell` | 1 | 5 | large iron bell tolling twice |
| `lift_arrive` | 1 | 6 | chain-driven platform clanking to a stop |
| `lamp_out` | 1 | 0.5 | flame snuffed out |
| `lamp_light` | 1 | 0.7 | torch catching fire |
| `chest_open` | 2 | 0.9 | old wooden chest opening |
| `trap_click` | 1 | 0.8 | hidden trap triggered, sharp click and a spring twang |
| `trap_darts` | 1 | 1.0 | small darts shot out of a wall trap, airy thwips |
| `trap_fire` | 1 | 1.6 | sudden jet of flame bursting out with a roar |
| `trap_alarm` | 1 | 1.05 | small iron alarm bell rung fast and frantically |
| `trap_disarm` | 1 | 1.0 | small gears clicking and a satisfying metal unlock |
| `mimic_reveal` | 1 | 1.4 | chest lid slamming open, wooden crack and a wet snarl |
| `shrine_pray` | 1 | 1.9 | ancient shrine waking, resonant drone and airy whispers without words |
| `shrine_bless` | 1 | 2.0 | warm stone hum blooming into soft golden chimes |
| `soul_return` | 1 | 2.7 | ghostly rush drawn in, then a hopeful bell and a warm glow |
| `dark_toll` | 1 | 5.0 | deep distant bell tolling once, low rumble |
| `boss_bell` | 1 | 4.0 | massive low bell with a deep drum and a menacing swell |
| `fire_crackle` | 1 | 8, loop | small torch fire crackling steadily |

## 5. Menus and news

| Cue | Takes | Seconds | Prompt |
|---|---|---|---|
| `ui_click` | 1 | 0.5 | soft wooden tap |
| `bag_open` | 1 | 0.6 | leather bag unbuckled |
| `bag_close` | 1 | 0.5 | leather bag closed |
| `coins` | 2 | 0.7 | handful of gold coins |
| `floor_arrive` | 1 | 3.0 | low ominous orchestral hit, dark fantasy |
| `you_died` | 1 | 3.0 | sad low bell and fading strings |
| `back_in_town` | 1 | 3.0 | warm short horn phrase, safe at home |

## Later
Potions and bandages, ropes, stairs, the smith and crafter, footsteps for clawed and stone feet, a volume setting, music.
