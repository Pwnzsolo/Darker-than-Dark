# Spec: Melee Combat (M1 "First Blood")

Version 0.1 · 2026-12-20 · Task T-010 · Owner: Lead · Implementer: Gameplay worker + PC session
Depends on: D-001 (UE 5.9 + GAS), D-006 (1P/3P camera), TECHNICAL_ARCHITECTURE §3.3

All numbers are **starting values**. The source of truth is `Data/Combat/attacks.csv` and `Data/Items/item_templates.csv` (Arming Sword: 18 base damage, heavy ×2.2 = ~40), never code.

---

## 1. Goals
1. Fights are decided by reads, spacing and timing, not by stat totals.
2. Every attack is readable by the defender (wind-up is visible in 1P and 3P).
3. Hits feel fair at up to 150 ms ping.
4. The server decides every hit.

## 2. Player verbs (Warrior in M1)
| Verb | Input (default) | Notes |
|---|---|---|
| Light attack | LMB tap | Fast, low stamina, can chain ×3 |
| Heavy attack | LMB hold (≥ 250 ms) | Slower wind-up, high damage, staggers on hit |
| Directional swing | Mouse movement during wind-up | Swing direction = left, right, overhead, thrust, from mouse delta in the first 120 ms |
| Block | RMB hold | Frontal 120° cone; drains stamina per hit absorbed |
| Parry | RMB press within 150 ms before impact | Staggers attacker 600 ms; costs no stamina |
| Shield bash | F | Short stagger, interrupts wind-ups |
| Sprint | Shift | Drains stamina; cannot attack while sprinting (sprint-attack is a later perk) |
| Kick | E (context) | Small push; knocks off ledges |

## 3. Attack anatomy
Each attack is a GAS ability driven by a data row:

| Phase | Light | Heavy | Meaning |
|---|---|---|---|
| Wind-up | 280 ms | 600 ms | Telegraph; can be cancelled into block (feint) for 15 stamina |
| Active | 150 ms | 200 ms | Weapon trace runs on server |
| Recovery | 300 ms | 500 ms | Vulnerable; light can chain during last 120 ms |
| Stamina | 10 | 25 | |
| Base damage | 18 | 40 | Before armour and hit-zone multipliers |

**Hit zones:** head ×1.5, torso ×1.0, limbs ×0.7. Head hits only count on overhead and thrust directions to reward aim.

**Stagger:** heavy hit on a non-blocking target = 400 ms stagger. Parry = 600 ms. Shield bash = 350 ms.

**Friendly fire:** on, at 50% damage (D-pending; cheap to change).

## 4. Weapon traces (server authority)
- Each weapon has 3–5 trace sockets along the blade. During the active window, the **server** sweeps capsules between the socket positions of the previous and current tick (sub-stepped at 60 Hz even though the server ticks at 30 Hz).
- A target can be hit once per swing.
- Hitting world geometry first (walls, door frames) **stops the swing** and bounces the weapon: 300 ms recovery penalty. Tight corridors therefore favour thrusts and daggers, which is a deliberate design lever.

## 5. Lag compensation
- Clients send `AttackStart(direction, client_timestamp)`. Clients predict wind-up animation, sound and stamina cost immediately.
- Server accepts it if timestamp is within 200 ms of its estimate of the client's clock.
- During the active window the server rewinds **other players'** hitboxes to `attacker_view_time = server_time − attacker_RTT/2 − interp_delay`, capped at 200 ms rewind.
- Block/parry checks use the **defender's** state at the server time (favour-the-defender for defence), so you are never hit through a block you saw yourself raise.
- AI enemies are not rewound (they live on the server).
- Hit confirmation is replicated; clients play hit VFX/sounds only on confirmation, except a local "swing whoosh" that is always predicted.

### Projectiles (`Core/Projectile.luau`, `Data/Combat/projectiles.csv`)
- Arrows and bolts fly with constant gravity up to a maximum range. The server raycasts the segment flown each step.
- A player's projectile starts where the shooter stood when they let go: their recorded position `rewindMs` ago, under the same cap as melee. It isn't moved ahead to catch up, so targets get its whole flight to react.
- Hits use the same zones, armour and friendly fire as melee. Head hits always count.
- A frontal guard stops a projectile for stamina, but can't parry it. "Frontal" is judged from the projectile's flight, not from where the shooter is now.

## 6. Stamina
- Max 100, regen 25/s after 800 ms of no spend. At 0: cannot block, sprint, or heavy attack; light attacks still possible (desperation).
- Plate armour adds +20% stamina cost on all actions (weight class matters).

## 7. Camera and readability (D-006)
- Same full-body animation used for 1P and 3P (true first-person).
- Wind-ups must be readable from the front at 10 m in both views: each direction has a distinct silhouette, plus a direction-specific audio cue.
- Hit reactions: camera kick in 1P, flinch in 3P; hit-stop 50 ms on heavy hits (client-side cosmetic only).

## 8. Out of scope for M1
Abilities beyond one class skill, two-handed weapons, ranged, magic, mounted/environment kills, finishers.

## 9. Acceptance tests
| # | Test | Pass condition |
|---|---|---|
| C1 | Scripted swing matrix: 4 directions × 3 ranges × 3 latencies (0/80/150 ms) with 2% loss | ≥ 95% of geometrically valid hits register; 0 hits register through a block raised ≥ 100 ms before impact |
| C2 | Client tampers health or damage via modified RPC | No state change on server; event logged |
| C3 | Parry window | Parry at 140 ms before impact succeeds; 160 ms fails |
| C4 | Wall bounce | Horizontal swing in 2 m corridor bounces; thrust does not |
| C5 | Stamina | Sequence of blocks drains to 0, block disabled, regen after 800 ms |
| C6 | Feel check | Michael plays 15 minutes vs another client and AI; signs off "promising" or lists changes |
