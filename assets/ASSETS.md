# Creator Store assets

Checked on 2026-12-23. All free (listed as free on the Creator Store, or built into Roblox). Nothing was bought or uploaded.

"Loads in Play" means it loaded in a Studio Play session of an unpublished local place. Sounds were checked
for loading and length only: **nobody has listened to them yet**.

## Models

Files are script-free: every script was deleted on insert, and each saved file was read back and re-checked
(0 scripts). Weapons and shields are massless, non-colliding, and welded to a `Handle` part.

| File | Asset id | Store name | Creator | For | Script check | Notes |
|---|---|---|---|---|---|---|
| `sword.rbxm` | 774495736 | Steel Sword | glurbman | Arming Sword | None found | Creator says they modelled it. 4 meshes, 4.3 studs. Pivot at the grip, blade along +Y |
| `shield_heater.rbxm` | 17748540202 | heater shield | pizzarolls11210 | Heater Shield | None found | Black with a red cross, 3.4 studs. Front faces -Z. No description on the store page |
| `shield_round.rbxm` | 97615965139101 | Medieval Shield | Ilves1555 | Buckler | None found | Banded wood, textured, 2.2 studs. Front faces -Z |
| `hollowed.rbxm` | 116600304253914 | Skeletal Warrior | cube3D (group) | Hollowed | None found | R15, 6 studs, textured, `AnimationConstraint` joints. Store text reads like an AI prompt, so it is probably AI-generated |
| `slash_keyframes.rbxm` | 13195341966 | Sword Slash Animations r15 | WroomGibblyMert | Reference only | See below | Idle and 3 slashes as raw keyframes, 0.2 s each. Cannot be played by id without uploading |

`13195341966` was flagged as containing scripts on insert. They were deleted and only the keyframes were kept.

Michael approved committing the `.rbxm` files on 2026-12-23 while this repo is still public. The plan is to make it private later.

## Animations

All owned by Roblox, so they load in any game. They were posed on a player and on `hollowed.rbxm` where marked.

| Asset id | Name | For | Length | Result |
|---|---|---|---|---|
| 522635514 | R15 Sword Slash | Light attack | 0.50 s | Works on player and skeleton |
| 522638767 | R15 Sword Lunge | Thrust | 1.50 s | Works on player and skeleton |
| 507768375 | R15Tool | Holding a weapon | 0.04 s | Loads in Play, not viewed |
| 616158929 | Zombie idle | Hollowed idle | 2.05 s | Works on player and skeleton |
| 616168032 | Zombie walk | Hollowed walk | 0.62 s | Works on player and skeleton |
| 616163682 | Zombie run | Hollowed chase | 0.62 s | Loads in Play, not viewed |
| 657595757 | Knight idle | Player idle | 4.12 s | Loads in Play, not viewed |
| 657552124 | Knight walk | Player walk | 0.67 s | Loads in Play, not viewed |
| 657564596 | Knight run | Player run | 0.67 s | Loads in Play, not viewed |

**Not found:** a heavy overhead swing and a block pose. Do these in code.

## Sounds

| Asset id | Name | Creator | For | Length |
|---|---|---|---|---|
| `rbxasset://sounds/swordslash.wav` | (built in) | Roblox | Light swing | 0.65 s |
| `rbxasset://sounds/swordlunge.wav` | (built in) | Roblox | Heavy swing | 0.78 s |
| `rbxasset://sounds/unsheath.wav` | (built in) | Roblox | Drawing or equipping | 0.73 s |
| `rbxasset://sounds/splat.wav` | (built in) | Roblox | Flesh hit | 0.50 s |
| 9125681862 | Metal Pole Grabs Big Single Smacking Thunks | ProSoundEffects | Shield block | 1.47 s |
| 9119634013 | Steel Lockers Open Close Full Length 5 | ProSoundEffects | Shield block, alternative; doors opening and closing | 1.89 s |
| 9125819216 | Robot Impact Miscellaneous Metal Clangs | ProSoundEffects | Parry | 1.13 s |
| 133325104274958 | Stone Footstep 1 | YuvoNet | Footsteps | 0.50 s |
| 93803555891980 | Stone Footstep 2 | YuvoNet | Footsteps | 0.50 s |
| 85682518019906 | Stone Footstep 3 | YuvoNet | Footsteps | 0.48 s |
| 80346333847986 | Stone Footstep 4 | YuvoNet | Footsteps | 0.41 s |
| 140594308250996 | Stone Footstep 5 | YuvoNet | Footsteps | 0.49 s |
| 82615619091463 | Stone Footstep 6 | YuvoNet | Footsteps | 0.45 s |
| 121113514638190 | Feuer Knistern (fire crackle) | DistrokidOfficial | Torch and braziers | 140 s |
| 9113755343 | Chain-Link Fence Impacts Metal Rattle 5 | ProSoundEffects | Lift chains moving | 25.9 s |
| 9113763639 | Chain Rattle Glassy Metal Rattle 4 | ProSoundEffects | Lift chains, short; door locks | 1.99 s |
| 87058958593472 | Church Bell Toll | DailySoundsFX | Lift bell | 6.28 s |
| 1835336539 | Death Toll Church Bell | APMOfficial | Lift bell, alternative | 6.14 s |

DailySoundsFX states the bell is synthesized from scratch. The origin of YuvoNet's footsteps is not stated.

## Rejected

| Asset id | Name | Why |
|---|---|---|
| 136723005910985 | Realistic Medieval Steel Sword | Inserted but never became visible |
| 85001409528482 | Heater Shield (cube3D) | A script generator that only made an error box |
| 10284047509, 14906001568, 13154785182 | Shields | Plain disc, poor quality, broken |
| 5078189267 | Broadsword | Not needed |
| Various | Sounds named after Silksong, Team Fortress 2, Limbus Company and others | Taken from other games |

## Light fixtures (`assets/lights/`) - our own work, no store assets

Built by `tools/build_lights.luau`; change the script and run `lune run tools/build_lights` rather than editing
the files by hand. Plain parts plus Roblox's built-in particle textures. No scripts, no sounds, nothing uploaded.

| File | Goes on | Parts | Light range / brightness | Shadows |
|---|---|---|---|---|
| wall_torch.rbxm | wall | 12 | 20 / 1.3 | yes |
| wall_sconce_iron.rbxm | wall | 14 | 19 / 1.2 | yes |
| hanging_lantern.rbxm | ceiling, hangs 5.1 studs | 28 | 22 / 1.3 | yes |
| chandelier.rbxm | ceiling, hangs 4.6 studs, 4.8 wide | 39 | 30 / 1.6 | yes |
| candle_cluster.rbxm | table or floor | 15 | 11 / 0.9 | no |
| candelabra.rbxm | floor, 5 studs tall | 28 | 18 / 1.1 | yes |
| brazier_bowl.rbxm | floor, the only one that blocks movement | 28 | 26 / 1.8 | yes |
| glow_crystal.rbxm | floor | 25 | 18 / 1.2 | no |
| glow_mushrooms.rbxm | floor | 13 | 13 / 0.9 | no |

- Pivot = PrimaryPart `Mount`, the point touching the surface. Wall pieces face -Z into the room.
- To recolour, tint parts named `Flame` and `Glass`, the PointLight `Light`, and the `Fire` and `Embers` emitters.
- Lights are not tagged "Flicker"; tag the fire ones in code and leave the crystal and mushrooms steady.
- Previews: `preview-gallery.jpg`, `preview-wall-torches.jpg`, `preview-colours.jpg` (six example colours).
