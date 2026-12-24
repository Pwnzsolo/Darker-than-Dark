# Loot balance pass (K-18)

Playtests found that bodies were often empty and loot felt flat. These are the numbers before and after retuning `Data/Loot/loot_tables.csv`. Values are in gold at full value; merchants pay less.

To measure again after any table change: `lune run tools/loot_report`. The promises below are also tests (`tests/specs/LootBalance.spec.luau`).

## What changed

- **Bodies are empty about 1 time in 4**, down from 3 in 4, and sometimes hold two things.
- **Small chests always give something.** Before, 1 in 11 was empty. They also hold more gear, so they get better on deeper layers instead of staying the same.
- **Lampwraiths have their own table:** lamp oil, torches, lanterns and a little jewellery, which fits what they hunt.
- **Bonewrights** can now drop a few coins as well as arrows.
- **Choir Sisters** give one or two things instead of always one.
- Large chests, Gloamstalkers, Bulwarks, sealed caches and the Abbess are unchanged. Rarity odds are unchanged too.

## What a full clear is worth

A 4x4 map with four player spawns, everything opened and killed:

| | Before | After |
|---|---|---|
| Things to pick up | 25 | 38 |
| Value on layer 1 | 1,267 | 1,478 |
| Value on layer 2 | 1,689 | 2,024 |
| Value on layer 3 | 1,938 | 2,371 |

Merchants (K-17) would pay about 820 gold for all of a layer 1 clear. That buys a Common longsword (88), a Common breastplate (100), ten bandages (80) and three healing draughts (114), with about 440 left for repairs and upgrades. Few players clear everything and get out, so a normal good raid pays a part of that.

Most of the gain is in the number of small finds. Total value went up by only about a fifth, so gold shouldn't pile up faster than the smith can take it.

## Before

| Source | Empty | Items | Value, layer 1 | Layer 2 | Layer 3 |
|---|---|---|---|---|---|
| Small chest | 10% | 1.2 | 57 | 66 | 74 |
| Large chest | 0% | 3.0 | 230 | 334 | 389 |
| Sealed cache | 0% | 2.5 | 593 | 905 | 1145 |
| Hollowed | 73% | 0.3 | 3 | 4 | 5 |
| Lampwraith | 73% | 0.3 | 3 | 4 | 5 |
| Bonewright Archer | 75% | 0.3 | 5 | 7 | 8 |
| Choir Sister | 0% | 1.0 | 77 | 95 | 112 |
| Gloamstalker | 0% | 1.0 | 154 | 191 | 238 |
| Ossuary Bulwark | 0% | 1.5 | 200 | 265 | 340 |
| The Abbess Below | 0% | 3.5 | - | - | 1908 |

Full clear of a 4x4 map:

| Source | On the map | Value, layer 1 | Layer 2 | Layer 3 |
|---|---|---|---|---|
| Small chest | 9.2 | 523 | 611 | 681 |
| Large chest | 3.0 | 696 | 1014 | 1179 |
| Hollowed | 13.9 | 41 | 55 | 67 |
| Lampwraith | 1.3 | 4 | 5 | 6 |
| Bonewright Archer | 0.6 | 3 | 4 | 5 |
| **Total** | 25 items | **1267** | **1689** | **1938** |

## After

| Source | Empty | Items | Value, layer 1 | Layer 2 | Layer 3 |
|---|---|---|---|---|---|
| Small chest | 0% | 1.5 | 62 | 79 | 93 |
| Large chest | 0% | 3.0 | 230 | 334 | 389 |
| Sealed cache | 0% | 2.5 | 593 | 905 | 1145 |
| Hollowed | 24% | 1.0 | 13 | 18 | 21 |
| Lampwraith | 21% | 1.0 | 15 | 19 | 22 |
| Bonewright Archer | 23% | 1.0 | 15 | 19 | 24 |
| Choir Sister | 0% | 1.5 | 116 | 141 | 168 |
| Gloamstalker | 0% | 1.0 | 154 | 191 | 238 |
| Ossuary Bulwark | 0% | 1.5 | 200 | 265 | 340 |
| The Abbess Below | 0% | 3.5 | - | - | 1908 |

Full clear of a 4x4 map:

| Source | On the map | Value, layer 1 | Layer 2 | Layer 3 |
|---|---|---|---|---|
| Small chest | 9.2 | 570 | 731 | 854 |
| Large chest | 3.0 | 696 | 1014 | 1179 |
| Hollowed | 13.9 | 184 | 243 | 295 |
| Lampwraith | 1.3 | 20 | 25 | 30 |
| Bonewright Archer | 0.6 | 8 | 11 | 14 |
| **Total** | 38 items | **1478** | **2024** | **2371** |

Share of the gear that is each rarity, layer 1 / layer 3:

| Source | Gear pieces | Worn | Common | Fine | Rare | Relic | Legendary |
|---|---|---|---|---|---|---|---|
| Small chest | 0.50 | 35.3% / 11.6% | 50.1% / 41.1% | 12.1% / 29.5% | 2.1% / 13.8% | 0.3% / 3.6% | 0.0% / 0.4% |
| Large chest | 1.36 | 20.1% / 4.0% | 48.2% / 26.2% | 23.8% / 36.8% | 6.4% / 23.1% | 1.4% / 8.6% | 0.1% / 1.4% |
| Sealed cache | 1.63 | 0.0% / 0.0% | 15.0% / 0.0% | 40.1% / 19.8% | 33.0% / 40.4% | 11.0% / 29.6% | 1.0% / 10.2% |
| Hollowed | 0.17 | 44.5% / 19.5% | 44.7% / 43.0% | 9.6% / 23.0% | 1.1% / 10.6% | 0.2% / 3.6% | 0.0% / 0.4% |
| Lampwraith | 0.07 | 45.2% / 20.2% | 45.5% / 41.7% | 7.9% / 24.0% | 1.1% / 10.3% | 0.3% / 3.4% | 0.0% / 0.3% |
| Bonewright Archer | 0.12 | 46.7% / 19.9% | 42.7% / 40.7% | 9.0% / 24.6% | 1.4% / 10.3% | 0.2% / 3.8% | 0.0% / 0.6% |
| Choir Sister | 0.22 | 0.0% / 0.0% | 30.3% / 9.5% | 39.8% / 35.0% | 22.2% / 36.0% | 6.7% / 15.5% | 1.0% / 4.0% |
| Gloamstalker | 0.45 | 0.0% / 0.0% | 30.5% / 9.8% | 39.8% / 34.9% | 21.5% / 35.3% | 7.1% / 15.9% | 1.0% / 4.0% |
| Ossuary Bulwark | 1.20 | 0.0% / 0.0% | 29.8% / 9.8% | 40.2% / 35.0% | 22.1% / 35.3% | 6.9% / 16.0% | 1.0% / 4.0% |
| The Abbess Below | 2.62 | - / 0.0% | - / 0.0% | - / 15.0% | - / 40.0% | - / 35.1% | - / 9.9% |

## Watch in playtests

- **Hollowed** are most of the monsters. If coins from bodies feel like clutter, raise the amounts and lower the chance.
- **Bags fill sooner** with 38 things on the map instead of 25. That is meant to make players choose, but watch whether it only slows them down.
