# Spec: Raid Timeline, Rising Murk and Extraction

Version 0.1 · 2026-12-20 · Owner: Lead
Data: `Data/Raid/raid_timeline.csv`, `extractions.csv`, `raid_rules.csv` (validated in CI).
Depends on: GDD §5 (D-015), SPEC_ITEM_LEDGER (commit on extraction)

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
