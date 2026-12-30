# Spec: Raid Timeline, Rising Murk and Extraction

Version 0.1 · 2026-12-20 · Owner: Lead
Data: `Data/Raid/raid_timeline.csv`, `extractions.csv`, `raid_rules.csv` (validated in CI).
Depends on: GDD §5 (D-015), SPEC_ITEM_LEDGER (commit on extraction)

> **Replaced by D-049 (2026-12-29):** the timeline in §1 and the order in §2. The floors now close from the top down, each on its own ways out; the times are in `Data/Raid/darkness.csv`. What the dark does to people (§2, `raid_rules.csv`) still holds. Last Light and Sealed Gates are not built.

## 1. The shape of a raid (28 minutes)
```
min  0      6        10      14            18   20      22   24   26     28
     |------|--------|-------|-------------|----|-------|----|----|------|
     start  ropes    L3 warn L3 swallowed       L2 warn L2 gone  LL warn  END
            open     (descents into L3 seal)                     beacon lights at 26
```
| Phase | What players feel | Design intent |
|---|---|---|
| 0–6 min **Descent** | Spread out, loot, race to go deep | Low PvP; reward fast, confident teams who dive |
| 6–10 min **Choice** | Rope climbs open; first teams leave with early loot | Extract early with safe gains, or stay |
| 10–14 min **L3 falling** | Bells toll; deep teams sprint upward with their best loot | First convergence on layer 2 |
| 14–22 min **Middle** | Layer 2 contested, Lifts called, ambushes at stairs | Peak PvPvE |
| 18–22 min **L2 falling** | Everyone left climbs to layer 1 | Second convergence |
| 22–26 min **Endgame** | Layer 1 crowded, extraction points camped | High risk, high information (sound) |
| 26–28 min **Last Light** | One beacon, everyone left fights for it | Climax; optional, never forced |

## 2. Rising Murk
- Each layer gets a **240 s warning** (bells, a fog wall creeping from the Wellspring, HUD timer). Descents into the doomed layer seal at the warning; ways *up* never seal.
- Inside the Murk: 5 HP/s, +1 HP/s every 10 s; light sources shrink to half radius; monsters deal 30% more damage.
- Bodies and loot left in a swallowed layer are lost. **Being greedy on layer 3 is a real bet.**
- Murk tuning goal: a team that starts moving at the warning from anywhere on layer 3 reaches layer 2 comfortably (see map timing check). A team that ignores the warning for 2+ minutes should be in serious trouble.

## 3. Extraction types
| Type | How | Trade-off | Counter-play |
|---|---|---|---|
| **Lift** | Call (30 s arrival, loud on every layer above), 10 s to board, carries 4 with full packs. 3 min cooldown after use. | Safest for heavy loot, but announces you | Third parties hear the chains and come to contest |
| **Rope Climb** | 12 s climb, one player at a time, damage interrupts, cannot climb carrying > 30 kg. Leads out of the raid from every layer (D-041). Opens at 6 min. | Quiet and fast for light packs | Teams split up; the last climber is exposed. Weight forces "what do I leave behind?" |
| **Sealed Gate** | Consumes a Sealed Gate Key (rare loot, also worth 250 gold); silent; gate open 10 s for the team | Instant and safe | Keys are the decision: use it or sell it? |
| **Last Light** | At 26:00 one of three beacons on layer 1 lights. Everyone within 8 m when the 20 s channel completes extracts. Channel pauses when nobody is inside. | The last way out, shared by everyone | Fight for the circle or wait for others to thin out |

**Ranger Rope Arrow:** fired into an extraction shaft, it creates a private Rope Climb for 90 s. This gives Rangers a niche as escape artists.

## 4. Death, downed state and bodies
- **Decided (D-020):** in duos and trios, a player reaching 0 HP is **downed** for 60 s (crawl, no actions); a teammate revives with an 8 s channel. Finishing a downed player takes one heavy attack. Solo queue: no downed state.
- **After that (D-050):** a dead player's soul can be carried to a Shrine of Return (SPEC_SHRINES_AND_CHESTS §2). The downed state above is not built yet.
- Bodies keep all gear, lootable by anyone, until the layer is swallowed or the raid ends.
- Extraction commit happens at the moment of extraction (SPEC_ITEM_LEDGER §3); a player who extracts can't be affected by anything later in the raid.

## 5. Information the game gives (and doesn't)
- Players **see** the timeline (timer + bells) and the extraction types on their map once discovered.
- Players **hear** Lifts being called (map-wide on that layer and above), Last Light lighting (whole map), doors, footsteps.
- Players **do not** see other teams' positions, kill feeds, or remaining-team counts. Uncertainty creates tension.

## 6. Acceptance tests (M2)
| # | Test | Pass |
|---|---|---|
| R1 | Timeline events fire at data-driven times on the server; clients can't skip | Server log matches `raid_timeline.csv` ±1 s |
| R2 | Player in Murk takes ramping damage; dies in < 30 s if they stay | Matches `raid_rules.csv` |
| R3 | Rope Climb refuses players over 30 kg and is interrupted by damage | Functional test |
| R4 | Sealed Gate consumes exactly one key from the user's raid inventory | Ledger shows key destroyed at close |
| R5 | Last Light extracts everyone inside the circle at completion and nobody outside | Functional test, 4 clients |
| R6 | Disconnecting during a Lift ride does not extract the player | Player's gear stays in raid |

## 7. To try in Studio (D-049)
Set `Config.DarknessSpeed = 10` to see a whole floor close in about a minute, and `Config.Layer` to start on floor 2 or 3. Put both back to 1 afterwards.

**The darkness**
| # | Try | Pass |
|---|---|---|
| C1 | Stand in the light and watch the edge come | A wall of shadow with a violet line on the floor, moving smoothly; the clock at the top counts down |
| C2 | Let it pass over you | The view dims, health falls slowly and then faster, and the arrow and distance lead back to the light |
| C3 | Look at the lamps behind the edge | They go out a few at a time; crystals and lava keep glowing |
| C4 | Climb a rope in the dark | You lose health but stay on the rope; a monster's hit still knocks you off |
| C5 | Take the stairs at the last moment on floors 1 and 2 | You arrive on the next floor in full light |
| C6 | Stay on a floor until it is gone | You die within about half a minute |
| C7 | Start a second raid | It begins in full light with a fresh clock |
| C8 | Frame rate near the edge, on a phone-sized screen too | No visible drop; the clock doesn't cover the health bars |

**The bosses** (once on each floor)
| # | Try | Pass |
|---|---|---|
| B1 | Open the hall door, then step in | It sleeps until you are inside; then the bell, the message and the health bar |
| B2 | Every special move in turn | The circle fills and strikes when it is full; walking out in time always works; a guard and a roll work |
| B3 | Look at the body: size, crown, feet, attack animation | Stands on the floor, fits under the ceiling, the crown sits on the head |
| B4 | Shoot and cast from the doorway | It takes no damage |
| B5 | Leave for 15 s and come back | Full health, its helpers are gone, and it wakes again |
| B6 | Try the hoard before and after | Sealed before; opens with a golden glow after, and the body has 3 or 4 good items |
| B7 | Fight it alone and as a party | About 1, 2 and 3 minutes alone on floors 1, 2 and 3 with good gear; hard but fair |
| B8 | Two parties at once | Circles, shards and claws hurt both; either can take the loot |
| B9 | The new bodies (D-070) from every side, walking, striking and asleep | No holes or loose pieces; feet on the floor; under the ceiling; Velmora's wings beat, Mossback's club stays in his hand, Ashmaw's belly opens |
| B10 | Velmora: Bat Swoop | Three lanes, one after the other; she flies down the one that was shown; a side step is enough |
| B11 | Velmora: The Masquerade, below 80% health | Four of her stand alike, only one with glowing jewels; hitting her makes her glow gold for 5 s; a false one bursts after a circle; after 9 s they all burst |
| B12 | Mossback: Royal Charge, once hit and once missed | Missed: he hits the wall and is dazed for 4.5 s. Hit: he goes on fighting |
| B13 | Mossback: Earthbreaker | The ring looks as high as you have to jump; a jump and a roll both clear it; two rings below the rage line |
| B14 | Mossback: Goblin Toss | Goblins land in the circles, get up and fight, and give no loot |
| B15 | Ashmaw: Furnace Breath | The thin line shows where it starts and which way it turns; pillars and crystals stop it, on screen and for damage |
| B16 | Ashmaw: Crystal Shell, below 75% health | Beams of light lead to the crystals (two when alone); breaking them all opens him for 6 s; otherwise it fades after 22 s |
| B17 | Ashmaw: Eruption | The lava hurts for as long as it is seen |
| B18 | Leave the hall in the middle of the Masquerade, the shell and a charge; also let the boss die then | Copies, crystals, lava and beams are all gone; nothing is left standing |
