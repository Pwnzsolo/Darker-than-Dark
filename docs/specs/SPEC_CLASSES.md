# Spec: Classes v0.1

Version 0.1 · 2026-12-20 · Owner: Lead
Data (source of truth): `Data/Classes/classes.csv`, `abilities.csv`, `perks.csv`. Validated in CI by `backend/gamedata/classes.go`.

## 1. Rules that keep classes distinct and fair
- **Same attribute budget** (75 points across Might, Agility, Will, Vigor, Wits). Classes differ in *how* they spend it, not how much they have.
- **Different resources** so each class plays to a different rhythm:
  - Warrior: **Stamina**, which regenerates fast and is spent constantly. Fight in bursts and manage breath.
  - Mage: **Resonance**, 6 prepared charges with no regen in combat, restored by meditating in quiet places. Every spell is a decision.
  - Rogue: **Focus**, built while hidden (Unlit) and spent on burst or escape. Rewards patience.
  - Ranger: **Stamina + physical ammo**. Rope and flare arrows are items that must be carried, crafted or looted.
- **4 abilities and 1 ultimate equipped (Q E R Z + X), D-031.** Superseded the earlier "6 abilities per class, 3 equipped". Exactly one of the 4 is the *signature* ability that ties the class to the Light & Dark system.
- **8 perks per class, 4 equipped**, all sidegrades. No perk is strictly better than another.
- **Equipment rules** come from armour and weapon families: Mage wears cloth only, Rogue cloth/leather, Ranger up to mail, Warrior up to plate. Heavier armour means more noise and slower movement.

## 2. Class identities

| | Warrior | Mage | Rogue | Ranger |
|---|---|---|---|---|
| Team job | Hold space, protect the loud moments | Reshape the fight, control light | Get in first, open locked loot | Know where everyone is, finish from range |
| Signature | **Hold the Line**: a braced shield that blocks the front and throws back whoever strikes it | **Kindle**: create or snuff light anywhere | **Unlit**: near-invisible in darkness | **Read the Signs**: see recent tracks and blood |
| Light & Dark relation | Doesn't care; brings the torch | Controls it | Needs darkness | Lights targets for others (flare) |
| Strong against | Rogues caught in the open, melee monsters | Groups, Warriors in plate (lightning), Gloamstalkers | Mages and Rangers alone in the dark | Warriors at range, anyone they've tracked |
| Weak against | Kiting Rangers, magic | Rogue ambush, rushdown | Light, Warriors who brace | Close quarters, Rogues |
| Paths | Bulwark (control) / Reaver (damage) | Pyre / Frost / Storm (pick 2 per raid) | Assassin / Infiltrator | Marksman / Trapper |

## 3. Synergies (designed combos)
1. **The Lift Defence:** Warrior's *Hold the Line* + Mage's *Ward* dome make the loud Lift extraction survivable against a third party.
2. **Light trap:** Ranger's *Flare Arrow* lights a room, revealing enemies; Mage's *Chain Lightning* punishes the plate-wearers inside; Rogue *Snuffs* the area to escape.
3. **Locked vault:** Rogue opens a Sealed Gate cache (*Light Fingers*); Warrior *Braces* the only door while the team loots.
4. **The hunt:** Ranger *Reads the Signs* to find a team; Rogue scouts Unlit; Rogue *Ambush* plus Ranger *Pinning Shot* to start the fight.
5. **Frozen crossing:** Mage *Frost Lance* freezes a flooded crypt into a shortcut; Ranger's *Rope Arrow* opens a private climb that nobody else knows about.
6. **Monster bait:** Warrior *War Cry* (level 5) holds the Bulwark's attention while the Rogue flanks it (it can only be hurt from the side or back).

## 4. Counter-play guarantees
- Every stealth tool has a light counter (torch, Kindle, Flare Arrow).
- Every control tool has a cooldown long enough that it can't be chained solo (no lock-down longer than 2 s from one player).
- Every burst tool has a tell: Ambush requires positioning, Chain Lightning has a 900 ms cast, heavy attacks have a 600 ms+ wind-up.

## 5. Balance targets (to measure in M3 playtests)
| Matchup (equal gear, Common tier) | Target time-to-kill |
|---|---|
| Any melee vs unarmoured | 4–6 light hits |
| Warrior (plate) vs Warrior (plate) | 8–12 s of trading |
| Rogue Ambush from Unlit vs Mage | Survivable (≤ 70% health) if the Mage reacts |
| Ranger headshot (War Bow) vs leather | ≤ 3 headshots |

Rule: no class should win more than 55% of even 1v1s across all matchups, and each class should beat at least one other class more than 50% of the time.

## 6. Progression (unlock order)
Level 1: 4 abilities (including the signature) + 1 ultimate + 4 perks, which fills every slot (D-031, see SPEC_R2_PLAYTEST_ADDITIONS §4). One more ability or perk every 2 levels up to level 15, when everything is unlocked. All unlocks are sidegrades, so a level-15 character has **more options**, not more power.

Rules in `Core/Progression.luau`; numbers in `Data/Classes/xp_curve.csv`, `xp_rules.csv` and `unlocks.csv`:
- **XP** comes from extracting, from kills (the enemy's `xp`, whether or not the player gets out) and, in a small amount, from dying after a long raid. A crashed raid gives none (D-007).
- **Slots never grow with level:** 4 abilities, 1 ultimate and 4 perks, always. A new class can fill them all (D-027, D-031).
- **After level 1** the unlocks are 2 abilities (levels 5 and 13), 1 ultimate (level 9) and 4 perks.
- **A loadout** holds unlocked abilities and perks of its own class, each once, and one ultimate, from at most 2 paths.

## 7. Ability rules (`Core/Abilities.luau`)
What each ability does, as numbers, is in `Data/Classes/effects.csv`. Shared rules are in `class_rules.csv`.
- **Casting:** no attacking or blocking until the cast ends. The cost is taken at the start.
- **Letting go early:** full refund, no cooldown.
- **Interrupts:** a stagger or Pinning Shot breaks any cast. Any damaging hit breaks a cast of 500 ms or more; damage fully absorbed by Ward does not. A broken cast is refunded but goes on cooldown.
- **Stances** (Hold the Line, Steady Aim, Unlit) last until pressed again, a stagger, or an empty resource. Their cooldown starts when they end.
- **Stacking:** effects on the same stat don't add up; the strongest counts, and a weaker one that is still running takes over when it ends. One place holds these rules for abilities, potions, ancestry and monsters: `Core/Effects.luau` (K-22).
- **Ultimates** cost a full charge and no other resource. Charge comes from damage dealt to enemies, health lost to them and, slowly, time (`class_rules.csv`). It starts empty each raid and is lost on death. An interrupted ultimate keeps its charge but waits 10 s.
- **Unlit:** hidden only in darkness while moving slowly. Attacking or standing in light ends it. Other abilities don't.

### Blows with weight (D-043)
The Warrior sets the pattern for every class: **an ability must visibly do something to an enemy or to the space.** Plain damage or armour bonuses belong on perks and gear. Rules in `Core/Impact.luau`, `Core/Combat.luau` and `Core/Abilities.luau`; numbers in `effects.csv` and `class_rules.csv`.

| Key | Warrior ability | What it does | Tell |
|---|---|---|---|
| Q | Hold the Line | Blocks the front for 10 stamina a second and throws back whoever strikes it | Braced stance |
| E | Shield Charge | Rams the first enemy, throws them 3 m | The run |
| R | Cleave | Wide sweep in front, throws everyone hit 3 m | 450 ms wind-up |
| Z | Skull Crusher | Overhead blow, breaks a guard, floors the target for 1.2 s | 700 ms wind-up, lit weapon |
| X | Ground Breaker | Floors everyone within 6 m for 1.5 s | 800 ms wind-up |

- **Strikes** (Cleave, Skull Crusher): ordinary hits don't break the wind-up, a stagger does.
- **Walls:** a body thrown into a wall or closed door takes 8 damage and a longer stagger. A thrown body knocks others aside.
- **Size:** elites are thrown half as far and stagger instead of falling. Bosses don't move.
- **Answers for players:** a roll dodges everything; a perfect block parries both strikes; a plain guard cuts the throw to 40% and stops the stagger, except against Skull Crusher. After an ability holds a player, others can't hold them for 2.5 s.

### Ultimates

| Class | From level 1 | From level 9 |
|---|---|---|
| Warrior | **Ground Breaker**: throws everyone around and floors them | **Standfast**: shields the team and draws monsters |
| Mage | **False Dawn**: a small sun that cannot be snuffed | **Winter's Hold**: holds, then slows everyone in a circle |
| Rogue | **Nightfall**: every light nearby dies | **Mirrorwalk**: vanish while three copies run off |
| Ranger | **The Long Hunt**: the team sees enemies who hurry | **Black Rain**: denies a circle with falling arrows |

Counter-play: stand still or walk against The Long Hunt; attack or wait out Mirrorwalk's 3 s; leave the circle for Black Rain and Winter's Hold; relight after Nightfall's 10 s. All but Mirrorwalk take 500 ms or more to cast, so a hit stops them.

## 8. Open questions
- Should Mage's Resonance be restorable from potions (convenience vs. tension)? Proposed: no.
- Friendly fire on Chain Lightning and Flame Wall: yes at 50% damage (matches melee).
