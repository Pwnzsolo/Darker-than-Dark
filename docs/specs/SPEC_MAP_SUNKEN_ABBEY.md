# Spec: Map 1, The Sunken Abbey

Version 0.1 · 2026-12-20 · Owner: Lead · Status: greybox design for M2
Depends on: SPEC_RAID_AND_EXTRACTION, `Data/Enemies/enemies.csv`, `docs/balance/LOOT_REPORT.md`

## 1. Concept
An abbey that sank with Vael. Its upper cloister still catches grey light from the pit above; below it, catacombs; at the bottom, a flooded sanctum where the Abbess kept the city's holiest relics. The Murk wells up from a crack beneath the sanctum's altar.

**Visual arc as you descend:** cold daylight and candlelight → torchlit bone and stone → near-total darkness lit by bioluminescent Murk and your own lantern.

## 2. Construction method
- Built from **12 m × 12 m modules** (1×1, 2×1, 2×2, plus corridor pieces), each a handcrafted room with its own loot spots, cover and lighting.
- Each layer has **fixed landmarks** (always in the same place, so players learn the map) and **flex slots** that pick one of 2–3 modules per raid. 3 authored layouts per layer × flex choices → roughly 50 distinct maps per layer while staying intentional.
- Loot spawns, chest tiers, monster packs and secret doors are randomized per raid within each module's authored candidate spots.

### Generated layouts (prototype)
Until the authored layouts exist, `Core/Layout.luau` builds a raid map from a seed: a 4x4 to 6x6 grid of rooms, 2x1 halls and 2x2 halls.
- **Guaranteed for every seed:** every room is reachable, spawns sit on the outer ring and never share a wall, each spawn has two ways out, and there is one Lift and at least one Rope Climb.
- **Pacing:** the Lift takes the room furthest from the spawns, rooms next to a spawn hold at most one pack, dead ends favour loot, and shrines are guarded large chests.
- **Tuning:** `Data/World/layout_rules.csv` (sizes, doors, distances), `layout_kinds.csv` (how often each room kind appears, what it holds, its light palettes) and `layout_monsters.csv` (which monsters appear).

## 3. Layers

### Layer 1: The Cloister (~120 × 120 m, 6 team spawns around the edge)
| Area | Type | Notes |
|---|---|---|
| **Cloister Garth** | Landmark, 2×2 | Open overgrown courtyard in the centre; long sightlines; most crossings happen here |
| **Bell Tower** | Landmark, 1×1, 3 storeys | Overlooks the garth; **Lift (L1)** at its base; the bells toll for Murk warnings |
| **Chapter House** | Landmark | **Sealed Gate (L1)** behind the altar screen |
| Scriptorium | Flex | Small chests, books, a hidden reading room (secret) |
| Refectory | Flex | Collapsed floor: **one-way drop to layer 2** |
| Dormitory | Flex | Narrow cells; Rope Climb anchor at the broken window |
| Kitchens | Flex | Chute to layer 2 (one-way); Rope Climb anchor in the chimney |
| Gatehouse | Fixed | Spawn ring; **Last Light site A** |
| Abbot's Garden | Flex | **Last Light site B**; overgrown hedges, ambush heavy |
| Graveyard | Flex | **Last Light site C**; Hollowed rise from graves at night |
| Crypt Stairs (×2) | Fixed | **Two-way** stairs to layer 2; the main contested chokepoints |

Monsters: Hollowed packs (3–4), Lampwraiths near lit areas, 2 Bonewright Archers on the tower and wall walks. One Choir Sister in the Chapter House.

### Layer 2: The Ossuary (~110 × 110 m, darker, tighter)
| Area | Type | Notes |
|---|---|---|
| **Bone Chapel** | Landmark | Walls of skulls; **Lift (L2)** in the bell shaft |
| **Choir Hall** | Landmark | Choir Sister + Hollowed; large chest; acoustics carry sound far |
| **Flooded Crypt** | Landmark | Waist-deep water slows movement; Mage frost makes an ice shortcut; lightning chains through water |
| Charnel Pit | Flex | **One-way drop to layer 3** |
| Reliquary Niches | Flex | Many small containers; Gloamstalker hunting ground (no light) |
| Bulwark Gate | Flex | Ossuary Bulwark guards a large chest in a narrow hall |
| Sealed Ossuary | Fixed | **Sealed Gate (L2)** |
| Stairs up (×2) | Fixed | Two-way to layer 1, separate from the drop points |
| Stair down (×1) | Fixed | Two-way to layer 3 (sealed at the L3 warning) |
Rope Climb anchors: 3 (lead to layer 1).

### Layer 3: The Drowned Sanctum (~90 × 90 m, smallest, richest)
| Area | Type | Notes |
|---|---|---|
| **The Sanctum** | Landmark, 2×2 | Flooded cathedral nave; **The Abbess Below** boss arena |
| **Reliquary Vault** | Landmark | Sealed cache (Rogue lockpick or a key); top loot |
| **Murk Wellspring** | Landmark | Where the Murk rises first; Murk Crystals (most valuable valuable) spawn near it; **brave = rich** |
| Drowned Cloister | Flex | Gloamstalkers, Bulwark |
| Catacomb Spiral | Flex | Vertical shaft; **Lift (L3)** |
| **Sealed Gate (L3)** | Fixed | Next to the Wellspring: the safest exit is in the most dangerous spot |
Rope Climb anchors: 2 (lead to layer 2).

## 4. Secrets (per layer, 2–3 chosen per raid)
- Hidden reading room (Scriptorium): bookcase lever, small chest + lore.
- Bell rope puzzle (Bell Tower): ring the bells in the order painted in the Chapter House, and a hidden chest opens at the top. Ringing is loud.
- False ossuary wall (Layer 2): breakable with heavy attacks; shortcut + chest.
- Drowned altar (Layer 3): only visible in darkness, glowing Murk runes; Rogue/Mage can read; opens a passage to the Reliquary Vault.
- Abbess's confessional (Layer 2): a key to the Layer 3 Sealed Gate lies inside 1 raid in 5.

## 5. Timing check (walk 3.0 m/s, sprint 4.5 m/s, path lengths from the greybox plan)
| From | To | Path | Walk | Sprint |
|---|---|---|---|---|
| Farthest L3 point | Stair up to L2 | ~120 m | 40 s | 27 s |
| Farthest L3 point | Nearest L3 Rope Climb | ~70 m | 23 s | 16 s |
| Farthest L2 point | Nearest stair up | ~110 m | 37 s | 25 s |
| L1 spawn | Nearest L1 exit (any) | ~60–90 m | 20–30 s | 13–20 s |
| L1 farthest point | Farthest Last Light site | ~150 m | 50 s | 33 s |

With a 240 s warning, a team can finish a fight, loot and still leave a doomed layer. The pressure comes from choices (one more room? the boss?), not from an impossible sprint. **Target:** median team leaves L3 between 60 and 150 s after the warning. Measure in M2 playtests.

## 6. Greybox deliverables (M2, engine side)
1. Module kit: 12 greybox modules per layer with collision, nav mesh, light probes, loot/monster spawn markers.
2. 3 authored layouts per layer as Level Instances; flex slot picker running on the server at raid start.
3. Extraction actors (Lift, Rope Anchor, Sealed Gate, Last Light Beacon) and Murk volume per layer, all driven by `Data/Raid`.
4. Spawn ring with 6 team spawns per layout, never within 40 m line-of-sight of each other.
