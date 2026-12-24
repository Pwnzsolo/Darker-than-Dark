# Loot balance pass (K-18)

Playtests found that bodies were often empty and loot felt flat. These are the numbers before and after retuning `Data/Loot/loot_tables.csv`. Values are in gold at full value; merchants pay less.

To measure again after any table change: `lune run tools/loot_report`. The promises below are also tests (`tests/specs/LootBalance.spec.luau`).

## What changed

- **Bodies are empty about 1 time in 4**, down from 3 in 4, and sometimes hold two things.
- **Small chests always give something.** Before, 1 in 11 was empty. They also hold more gear, so they get better on deeper layers instead of staying the same.
- **Lampwraiths have their own table:** lamp oil, torches, lanterns and a little jewellery, which fits what they hunt.
- **Bonewrights** can now drop a few coins as well as arrows.
- **Choir Sisters** give one or two things instead of always one.
- Gloamstalkers, sealed caches and the Abbess are unchanged. Rarity odds are unchanged too.
- **Keys, bags and crafting materials** (K-14, K-17) are in the chests, bodies and Bulwarks too. They are worth less than gear, so chests and Bulwarks give a little less gold than without them.

## What a full clear is worth

A 4x4 map with four player spawns, everything opened and killed:

| | Before | After |
|---|---|---|
| Things to pick up | 25 | 39 |
| Value on layer 1 | 1,267 | 1,370 |
| Value on layer 2 | 1,689 | 1,865 |
| Value on layer 3 | 1,938 | 2,139 |

Merchants (K-17) would pay about 760 gold for all of a layer 1 clear. That buys a Common longsword (88), a Common breastplate (100), ten bandages (80) and three healing draughts (114), with about 380 left for repairs and upgrades. Few players clear everything and get out, so a normal good raid pays a part of that.

Most of the gain is in the number of small finds. Total value went up by only about a tenth, so gold shouldn't pile up faster than the smith can take it.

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
| Small chest | 0% | 1.5 | 55 | 70 | 80 |
| Large chest | 0% | 3.0 | 214 | 308 | 354 |
| Sealed cache | 0% | 2.5 | 594 | 908 | 1148 |
| Hollowed | 21% | 1.0 | 14 | 18 | 21 |
| Lampwraith | 21% | 1.0 | 14 | 19 | 23 |
| Bonewright Archer | 23% | 1.0 | 15 | 19 | 24 |
| Choir Sister | 0% | 1.5 | 115 | 143 | 169 |
| Gloamstalker | 0% | 1.0 | 154 | 189 | 239 |
| Ossuary Bulwark | 0% | 1.5 | 187 | 244 | 311 |
| The Abbess Below | 0% | 3.5 | - | - | 1908 |

Share of the gear that is each rarity, layer 1 then layer 3:

| Source | Gear pieces | Worn | Common | Fine | Rare | Relic | Legendary |
|---|---|---|---|---|---|---|---|
| Small chest | 0.41 | 35.7% / 11.9% | 50.6% / 39.4% | 11.4% / 30.1% | 2.1% / 14.4% | 0.3% / 3.7% | 0.0% / 0.5% |
| Large chest | 1.22 | 19.6% / 4.0% | 48.6% / 25.8% | 23.7% / 36.7% | 6.5% / 23.6% | 1.5% / 8.5% | 0.1% / 1.5% |
| Sealed cache | 1.63 | 0.0% / 0.0% | 15.2% / 0.0% | 40.0% / 19.5% | 33.1% / 40.6% | 10.8% / 29.6% | 0.9% / 10.3% |
| Hollowed | 0.15 | 44.2% / 20.1% | 44.6% / 42.4% | 9.6% / 24.1% | 1.4% / 9.8% | 0.2% / 3.1% | 0.0% / 0.6% |
| Lampwraith | 0.07 | 44.8% / 20.0% | 45.5% / 42.1% | 8.2% / 23.6% | 1.3% / 10.0% | 0.2% / 3.9% | 0.0% / 0.3% |
| Bonewright Archer | 0.12 | 46.3% / 19.9% | 43.0% / 39.7% | 9.2% / 26.3% | 1.3% / 10.2% | 0.3% / 3.3% | 0.0% / 0.6% |
| Choir Sister | 0.22 | 0.0% / 0.0% | 30.3% / 9.6% | 39.5% / 34.4% | 22.6% / 36.4% | 6.8% / 15.9% | 0.9% / 3.7% |
| Gloamstalker | 0.45 | 0.0% / 0.0% | 30.6% / 10.0% | 39.9% / 35.0% | 21.3% / 34.7% | 7.2% / 16.1% | 1.1% / 4.2% |
| Ossuary Bulwark | 1.04 | 0.0% / 0.0% | 29.9% / 9.9% | 40.0% / 35.2% | 22.3% / 35.0% | 7.0% / 15.8% | 0.9% / 4.0% |
| The Abbess Below | 2.62 | - / 0.0% | - / 0.0% | - / 14.9% | - / 39.9% | - / 35.3% | - / 9.8% |

Full clear of a 4x4 map, average of 300 maps:

| Source | On the map | Value, layer 1 | Layer 2 | Layer 3 |
|---|---|---|---|---|
| Small chest | 9.2 | 503 | 643 | 737 |
| Large chest | 3.0 | 648 | 935 | 1073 |
| Hollowed | 13.9 | 191 | 251 | 284 |
| Lampwraith | 1.3 | 19 | 25 | 31 |
| Bonewright Archer | 0.6 | 8 | 10 | 13 |
| **Total** | 39 items | **1370** | **1865** | **2139** |

## Watch in playtests

- **Hollowed** are most of the monsters. If coins from bodies feel like clutter, raise the amounts and lower the chance.
- **Bags fill sooner** with 39 things on the map instead of 25. That is meant to make players choose, but watch whether it only slows them down.
