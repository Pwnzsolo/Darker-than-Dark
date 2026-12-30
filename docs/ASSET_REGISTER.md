# Asset Register

Every external or generated asset must be listed here **before** it enters the repo. No entry = asset is removed.

Columns: ID · Asset / pack · Type (mesh, texture, anim, audio, font, code) · Source (URL / tool) · Licence · Commercial use OK? · Attribution needed? · Cost · Approved by · Date

| ID | Asset | Type | Source | Licence | Commercial OK | Attribution | Cost | Approved | Date |
|---|---|---|---|---|---|---|---|---|---|
| (none yet) | | | | | | | | | |

## Rules
- AI-generated assets: record the tool, its terms version, and the prompt. Confirm the tool grants commercial rights on our plan tier.
- No assets ripped or traced from other games, ever.
- Engine-bundled content (e.g. UE sample content) is fine within the UE EULA; record it anyway.
- Paid assets need Creative Director approval before purchase.

## Candidate sources (not yet approved)
| Source | Use | Cost | Notes |
|---|---|---|---|
| Fab (Epic marketplace) | Environment kits, props, VFX | Free and paid | Check per-listing licence |
| UE Game Animation Sample | Locomotion, motion matching | Free | UE EULA |
| Mixamo | Prototype animations | Free | Adobe terms; fine for prototyping |
| Sonniss GDC audio bundles | SFX | Free | Royalty-free licence |
| AI 3D generators (Meshy, Tripo, Hunyuan3D, etc.) | Props, concepts | Varies | Quality and licence vary; props only |

## Creator Store assets in use (D-025) · 2026-12-24
Full details, ids, creators and script checks: `assets/ASSETS.md`.
| Asset | Id | Creator | Used for | Licence note |
|---|---|---|---|---|
| Steel Sword | 774495736 | glurbman | Arming Sword (held + icon) | Free Creator Store model; replace before launch if licence unclear |
| heater shield | 17748540202 | pizzarolls11210 | Heater Shield | Free Creator Store model |
| Medieval Shield | 97615965139101 | Ilves1555 | Buckler | Free Creator Store model |
| Skeletal Warrior | 116600304253914 | cube3D | Not in the game since D-037 (file kept) | Likely AI-generated; free |
| R15 Sword Slash, Zombie idle/walk | 522635514, 616158929, 616168032 | Roblox | Animations | Roblox-owned |
| Sounds (swings, hit, block, parry, footsteps, fire, lift) | see assets/ASSETS.md | Roblox, ProSoundEffects, YuvoNet, DistrokidOfficial, DailySoundsFX | SFX | Stand-ins for cues without our own sound; not yet listened to |

## Original models (D-038) · 2026-12-24
Made by us in Blender from the scripts in `tools/models`; no outside art used. Approved by Michael, cost 0.
| Asset | Used for | Roblox ids |
|---|---|---|
| Werewolf, vampire, thrall, skeleton, skeleton archer, candle ghost | Mansion monsters | `assets/models/ids.json` |
| Fireplace, portrait, window, clock, bookcase, armchair, side table, chandelier, panelling, cornice, doorcase, pillar | Mansion rooms | `assets/models/ids.json` |
| Wallpaper, parquet, rug | Mansion walls and floors | `assets/models/ids.json` |
| Goblin, ooze cube, gnoll, troll | Dungeon monsters | `assets/models/ids.json` |
| Countess Velmora, Mossback, Ashmaw | Floor bosses (D-070) | `assets/models/ids.json` (velmora, mossback, ashmaw) |
| Arch, pillar, footing stones, ceiling beams, barrel, crates, cauldron, cage, weapon rack, goblin flag, barred grate, rubble | Dungeon rooms (`tools/models/dungeon.py`) | `assets/models/ids.json` |
| Masonry, flagstones | Dungeon walls and floors | `assets/models/ids.json` |
| Imp, demon brute, stone golem, walking geode | Depths monsters | `assets/models/ids.json` |
| Basalt footing, ceiling edge, arch and columns, blue and violet crystals, lava well, lava fall, carved demon face, giant skull, smith's anvil | Crystal depths rooms (`tools/models/depths.py`) | `assets/models/ids.json` |
| Basalt, lava crust | Depths walls and floors | `assets/models/ids.json` |
| Village houses and inn (ground floors, upper floors, roofs) | Town Square (`tools/models/town.py`) | `assets/models/ids.json` |
| Market stalls, awnings and goods, party board, frog wizard fountain, trees, bush, lamp, bench, well, hay cart, fence, the Cursed Mansion's front and tower | Town Square (`tools/models/market.py`) | `assets/models/ids.json` |
| Cobbles, meadow, lane | Town ground | `assets/models/ids.json` |
| Class Book on its pedestal | Town Square (`tools/models/book.py`) | made 2026-12-29 |
| Jack-o'-lantern, gravestone, cobweb with spider, cellar hatch | Halloween floor and Town Square (`tools/models/halloween.py`) | uploaded 2026-12-29 (ids in `assets/models/ids.json`); picture in `docs/screens/originals/halloween-props.jpg` |

The first upload of 12 of these was inside out; those ids are in `assets/models/replaced_ids.json`. Nothing uses them, and only the account owner can delete them.

## Our own sounds (T-057) · 2026-12-29
How each was made: `docs/sound/SOUND_LOG.md`. Ids: `assets/sounds/ids.json`. Uploading: `tools/sound/upload.luau`, under Michael's
approval of 2026-12-25 ("you can upload anything you need to while working on this game including the sound").
| Asset | Used for | Made with | Licence |
|---|---|---|---|
| All 322 files in `assets/sounds` | Every cue in `src/shared/Cues.luau` | ElevenLabs, Starter plan (paid) | Commercial use allowed on paid plans, no credit needed. Uploaded 2026-12-29, first used in build 1.4 |
| 66 placeholders of 2026-12-25 (`old` in `ids.json`) | None since build 1.4; builds 1.1 to 1.3 still play them | 4 `hit_flesh`: ElevenLabs, free plan. The rest: our own code | `hit_flesh`: **not for commercial use**, no longer in the game |
