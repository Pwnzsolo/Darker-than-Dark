# Assistant agent brief

Version 2.0 · 2026-12-24

> **Roles changed in v1.8 (Michael, 2026-12-24).** The AI on Michael's PC (the KnightShyft Studios
> agent that used to follow this brief) is now the **Lead**. It works from
> `docs/agents/LEAD_HANDOVER.md`, drives Roblox Studio, owns this file and reviews and merges PRs.
> The cloud Claude that wrote versions 1.0 to 1.7 is now the **assistant**, and "you" below means
> the assistant. Sections 6.1 to 6.7 are history written by the old Lead; their task lists still
> describe the work.

You are the assistant on **Lewter** (WIP title), an original multiplayer PvPvE extraction looter on
**Roblox**. Michael (Creative Director) wants you to take work that does **not need Roblox Studio**.
The Lead drives Studio on Michael's machine. Everything you need is in this file or in the repo.

## 1. Hard rules

1. **Do not drive Roblox Studio** (only the Lead does), and stay away from Michael's laptop while he or
   the Lead is using Studio.
2. **Don't push code to `main` directly.** Work on a branch named `cl/<topic>` and open a pull
   request to `main`, one per task. The Lead reviews and merges it. If the Lead asks for changes,
   push them to the same branch. Small fixes to the docs you own may go straight to `main`.
3. No spending, no sign-ups, no publishing, no uploads to Roblox, no API keys, no new paid tools.
   Free open-source dev tools from GitHub releases or package registries are fine.
4. Original IP only. The game is *inspired by* Dark and Darker but must not copy its maps, names,
   art, numbers or exact mechanics. Use our own names (see `docs/specs/`).
5. Money never affects gameplay (cosmetics only). Don't design anything pay-to-win.
6. Every PR must pass CI (`.github/workflows/ci.yml`): `stylua --check`, `selene`, `lune run
   tests/run`, and the Go datacheck (gofmt, vet, tests, generated-data check).

## 2. Who owns what (so we don't collide)

| Path | Owner | You may |
|---|---|---|
| `src/shared/Core/**` (pure Luau game rules) | **You**, for new modules listed below | Add new modules and their specs. Edit existing Core modules only when a task says so |
| `tests/**` | Shared | Add spec files and register them in `tests/run.luau` |
| `Data/**` CSVs | Shared | Add rows and new CSVs for your tasks. Never change existing numbers without saying why in the PR |
| `src/shared/Data/Generated/**` | Generated | Only by running datacheck (below). Never edit by hand |
| `tools/datacheck/**` | Shared | Add loaders and validation for your new CSVs |
| `docs/specs/**`, `docs/balance/**` | Shared | Update specs your work implements |
| `src/client/**`, `src/server/**`, `assets/**`, `default.project.json`, other `src/shared/*.luau` | **Lead** | Read. Edit only when the Lead asks for it in a task, in a PR. The Lead wires Core modules into the game |
| `docs/TASK_TRACKER.md`, `DECISION_LOG.md`, this brief, `LEAD_HANDOVER.md` | Lead | Propose changes in your PR description |

**Core modules must be pure Luau**: no `game`, `workspace`, `Instance`, `Vector3`, `CFrame` or other
Roblox types or services. Use plain tables (for example `{x = 1, y = 2, z = 3}`) so Lune can run
them. Look at `src/shared/Core/Hollowed.luau`, `Combat.luau` and `LagComp.luau` for the house style:
`--!strict`, exported types, data rows passed in as tables, and deterministic randomness through
`Core/Rng.luau` with a seed.

## 3. How to check your work without Studio

```sh
# toolchain: lune 0.11.2, stylua 2.7.0, selene 0.33.0 (see rokit.toml), Go (see tools/datacheck/go.mod)
lune run tests/run                    # all pure-Luau specs
stylua --check src tests             # formatting (run `stylua src tests` to fix)
selene generate-roblox-std && selene src
cd tools/datacheck && gofmt -l . && go vet ./... && go test ./... \
  && go run . -data ../../Data -luau ../../src/shared/Data/Generated   # regenerate data modules
```

A task is done when its spec tests cover the behaviour described below and CI is green.

## 4. Your tasks, in priority order

K-1 to K-23 are done and merged. **Your queue is section 6.7: K-24 to K-29**, then whatever the Lead adds as section 6.8 onwards. Open one PR per task on a `cl/*`
branch, and say in the PR what the Lead needs to wire up in game.

**New direction (v2.0, D-037, read it in DECISION_LOG first):** the game now has a clean, bright fantasy look
for a younger audience, and three floors: a cursed mansion, a goblin dungeon, and demons with crystal
creatures. What changes for you:
- **Floor 2 models are in the repo:** `assets/models/monsters/en_goblin`, `en_ooze_cube`, `en_gnoll`, `en_troll`. Use
  those ids. The ooze cube has one part (`Head`) and no limbs. The floor goes live when K-30 lands, so push K-30
  floor 2 as its own PR before floor 3.
- **Floor 3 models are in the repo too:** `en_imp`, `en_demon_brute`, `en_stone_golem`, `en_geode` (the crystal
  creature: a walking geode whose mouth is full of crystals). Use those ids.
- **Changed 2026-12-25: the Lead has taken K-30 and K-27**, because no `cl/*` branch had arrived and Michael is
  waiting for the stairs. If you have started either, push what you have to a draft PR at once and stop.
- **Your order now: K-26, K-24, K-29, K-28.** (Was: K-30, K-27 first.)
- **K-25 is on hold.** Michael will rework how abilities feel; don't start it until this file says so. If you
  already have a branch, push it as a draft and stop.
- K-27: exactly three layers, one per row of `src/shared/Floors.luau`; each layer uses its own enemy list.
- Item and enemy text you write is for a younger audience: short words, spooky but friendly, no gore.

**From the Lead (v1.9, 2026-12-24):** none of K-24 to K-29 was started on the Lead's side, so all six are
yours. For K-25, read `src/server/Services/AbilityService.luau` first: the Warrior's abilities already work
in play there (dash, knockback, stagger, taunt, ally effects, noise), driven by `Core/Abilities`. Shape
the runner's commands so that file can carry them out, include the Warrior's, and keep the public
functions of `Core/Abilities` as they are.

**The Lead may already have started some of these** (it was given section 6.7 before the swap). It
finishes any it started and marks them "Lead" here. Before you start each task, check the remote
branches (`ks/*` too), open pull requests and this file, and leave alone any task the Lead has begun.

### K-1 · Procedural raid layout generator (`src/shared/Core/Layout.luau`)

The game currently builds a fixed 3x3 grid of rooms (`src/server/Greybox.luau`, read it for sizes:
40-stud rooms, 14-stud walls, 9-stud doorways). Write a pure generator that returns a **layout
description**, which the Lead will turn into parts:

- `Layout.generate(seed, params) -> Layout`. Params: grid width/height (start with 4x4 to 6x6),
  room-type weights, player count (up to 4 spawns at least two rooms apart).
- Output: a list of rooms (grid cell, size in cells for 1x1, 2x1 and 2x2 halls, `kind` such as
  `spawn | combat | loot | shrine | corridor | lift | rope`, `theme` from
  `Data/World/light_palettes.csv` ids), a list of doors (between two rooms, with a position along the
  shared wall), and the monster spawn points and chest slots per room (in room-local coordinates).
- Guarantees, each with a test over 1,000 seeds: every room is reachable; every spawn has a path
  to at least one exit (lift or rope); spawns are at least 2 rooms apart; the same seed gives the
  same layout; no overlapping rooms.
- Follow `docs/specs/SPEC_MAP_SUNKEN_ABBEY.md` for room kinds and pacing where it fits. If you put
  tunable numbers in a CSV (`Data/World/layout_rules.csv`), add it to datacheck.

### K-2 · Brains for two more monsters (`Core/Bonewright.luau`, `Core/Lampwraith.luau`)

Rows for both already exist in `Data/Enemies/enemies.csv`, and they're described in
`docs/specs/SPEC_ENEMIES_ABBEY.md`. Write their decision logic in the same shape as
`Core/Hollowed.luau` (`new`, `step(brain, rules, now, pos, noises, players) -> Intent`):

- **Bonewright Archer:** keeps 10–20 m from its target, shoots on an interval, backs off when a
  player closes in, and needs line of sight. Take sight as an input flag per player; the Lead does
  the raycast.
- **Lampwraith:** drawn to light sources (players carrying a lit torch, and fixtures given as
  inputs), snuffs them, and ignores players in darkness.
- Add attack rows to `Data/Combat/attacks.csv` and any AI parameters to `Data/Enemies/ai_rules.csv`.
- Tests: the behaviour above, including edge cases (no target, target lost, cornered).

### K-3 · Class abilities rules (`Core/Abilities.luau`)

`Data/Classes/abilities.csv` and `perks.csv` hold data for Warrior, Mage, Rogue and Ranger (see
`docs/specs/SPEC_CLASSES.md`). Write the pure rules: cooldowns, costs, casting and channel
timing, interrupts (taking a hit interrupts a cast where the spec says so), and the effect
descriptions the server will apply (damage, heal, buff, debuff with a duration). Integrate with the
`Combat.Fighter` state rather than duplicating it; if `Combat.luau` needs a small hook, keep it
minimal and explain it in the PR. Write tests for each class's kit.

### K-4 · Type checking in CI

Add a CI job that type-checks `src/` with `luau-lsp analyze`, using Roblox type definitions and a
sourcemap generated by `rojo sourcemap default.project.json` (Rojo 7.x, free). Fix only the type
errors in `src/shared/Core/**`, and list any others in the PR for the Lead. The job may start as
non-blocking (`continue-on-error: true`) if there are many errors outside Core.

## 5. Handing work back

- Open a PR from `cl/<topic>` to `main`, titled `K-<n>: <what>`.
- In the description, cover: what it does, how it's tested, any data you added or changed, and
  **"For the Lead to wire up:"**, meaning which server or client code should call it.
- If you're blocked or a spec is ambiguous, make the most reasonable choice, write it down in
  the PR under **"Assumptions"**, and keep going. Don't wait.
- Before you start a task, check open PRs and this file's latest version on `main`, because the
  Lead may update this brief. If this file adds a section 6 "Notes from the Lead", read it first.

## 6. Notes from the Lead

### 6.1 Review of K-1 to K-4 (2026-12-24)

All four are approved: merge them in the order **#4, #3, #2, #1**. Good work. The specs, the
"For the Lead" sections and the assumptions made review fast. Decisions on your open questions:

- Keep each class's resource in `Fighter.stamina` for now (Focus, Resonance and so on). Revisit when
  the Mage is wired in.
- Meditation stays without numbers until then.
- All stated assumptions are accepted.

The Lead is now wiring K-1 (layout) and K-2 (brains) into the game in Studio and fixing the
report-only type findings in `src/client` and `src/server`. Don't edit those files.

### K-5 · Projectiles (`src/shared/Core/Projectile.luau`)

Both the Bonewright Archer (K-2) and the Ranger (K-3) need arrows, and later Mage bolts will too.
Write the pure rules:

- Flight: launch speed, gravity drop and maximum range per projectile type, from a new
  `Data/Combat/projectiles.csv` (arrow, volley arrow, bolt), validated by datacheck.
- `Projectile.step(p, dt) -> segment`: the segment flown this step, as from and to points. The
  server raycasts that segment. Keep it pure: no raycasts in Core.
- Hit resolution: zone multipliers (head, torso, limb, reusing combat rules), shield and block
  interaction (frontal block stops arrows and costs stamina but can't parry them), and friendly fire.
  Reuse `Combat.resolveHit` where you can, and add a minimal `projectile = true` path if needed.
- Lag compensation for player-fired projectiles: the server should spawn the projectile where
  the shooter was when they fired, using the existing `Core/LagComp.luau`. Describe it and test the
  maths, for example "launch point rewound by rewind ms".
- Tests: drop over range, maximum range, a head shot multiplier, a blocked arrow, and stamina cost.

### K-6 · Player profile and stash schema (`src/shared/Core/Profile.luau`)

R2 adds a hub and a saved stash. Prepare the pure data model so the Lead only writes the DataStore
glue:

- A versioned profile: stash grid (reuse `Core/Inventory.luau` grid rules), gold, per-class level and
  XP, cosmetics owned (cosmetics only; no gameplay purchases), and settings.
- `Profile.new()`, `Profile.migrate(raw) -> profile` (from any older version, with a test per
  version step; start at v1), `Profile.validate(profile) -> ok, err` (rejects impossible states:
  duplicate item ids, negative gold, items outside the grid), and pure
  `Profile.applyRaidResult(profile, ledgerResult)` tied to `Core/RaidLedger.luau` (extracted items
  go to the stash, lost items are removed, no duplication through a crash in the middle).
- A size budget test: a full stash serialises (JSON via Lune `@lune/serde`) under 100 KB, well within
  the DataStore limit.
- Read `docs/specs/SPEC_ITEM_LEDGER.md` first; it describes how items must never be duplicated.

### 6.2 Review of K-5 and K-6, and next tasks (2026-12-24)

Both are approved: merge **#5, then #6**. The CI type check now covers all of `src/` and is
**blocking**. Keep it green: no `continue-on-error`.

### K-7 · Ledger hardening (`Core/RaidLedger.luau`)

You found in K-6 that `RaidLedger.escrow` accepts an item still marked for an earlier raid. Make
`escrow` (and `join`, if it has the same gap) refuse it with a clear error, and add specs for it:
the left-behind item being queued into a second raid while it's looted in the first. Keep the
10,000-raid fuzz passing, and extend it with that case. Read `docs/specs/SPEC_ITEM_LEDGER.md` first;
if the spec needs a line about this, add it in the same PR.

### K-8 · Class progression (`Core/Progression.luau`)

`docs/specs/SPEC_CLASSES.md` §6: level 1 gives the signature, 2 abilities and 2 perks, plus one more
ability or perk every 2 levels up to 15. **All unlocks are sidegrades: more options, never more
power.**

- An XP curve in `Data/Classes/xp_curve.csv` (levels 1 to 15), validated by datacheck. Target about
  3 to 4 successful extractions per level early on and about 8 near the cap. Put the assumptions in
  the CSV notes.
- XP sources from a raid result: extraction, monster kills (enemy `xp` column), and a small amount
  for a death after a long raid so losing still progresses. Make the numbers data, not code.
- `Progression.gain(profile, classId, raidSummary) -> profile, events` (level-ups) on the K-6 profile,
  `Progression.unlocked(classId, level)`, and a loadout check `Progression.validLoadout(classId, level,
  abilities, perks)` that the hub and raid server will both use.
- Tests: the curve is monotonic and reaches 15; the unlock counts match the spec at every level;
  a level-15 loadout has the same number of equipped slots as level 1 (sidegrades only); an invalid
  loadout is rejected.

### 6.3 Review of K-7 and K-8, and the next task (2026-12-24)

- **Merge order: #5, #6, #7, then #8.** #5 and #6 were approved earlier but haven't been merged yet.
- **#8 needs one change first:** level 1 gets the signature, 2 abilities and **4 perks**. Then the
  7 remaining unlocks fall one each on levels 3 to 15 and nothing stays locked. Update `unlocks.csv`,
  the specs and SPEC_CLASSES §6, then merge without another review once CI is green.

### K-9 · Hub and stash UI model (`src/shared/Core/HubModel.luau`)

R2 adds a hub where players manage their stash, pick a class and loadout, and queue for a raid. The
Lead will build the Roblox UI; you write the **pure view-model** behind it, so the UI only draws state
and sends actions.

- State from a K-6 profile: stash grid cells with items, the equipped loadout (from the K-3 and K-8
  loadout rules), class list with levels and XP progress to the next level, gold, and the overflow
  list.
- Actions as pure functions returning a new state or an error: move an item in the stash
  (`Profile.move`), equip from stash to loadout and back, pick a class, pick abilities and perks
  (`Progression.validLoadout`), and "ready to queue" (`Profile.canQueue`, and the K-7 rule that items
  still in a raid can't be used).
- Display data: per item its name, rarity colour (`rarities.csv`), size in cells, and short stats
  text. A selector for tooltip text, so the UI and tooltips match.
- Tests: every action's success and refusal paths, plus a random-action fuzz showing the state never
  breaks `Profile.validate`.

### 6.4 Review of K-9, and next tasks (2026-12-24)

K-9 (#9) is approved: merge it. Answers: affixes are keyed by affix id; equipping in place is right;
leave two-handed weapons with an off-hand as they are for now (the Lead will fix hub and raid together).

### K-10 · Saved loadouts (profile v2)

Loadouts should persist between sessions. Add profile **version 2** with the last loadout per class
(equipment by slot as stash item uids, and ability and perk picks), with a `migrate` step from v1 and
its spec. `HubModel.open` restores a saved loadout, dropping items that no longer exist or are in a
raid, and picks that the class's level no longer allows. Keep the size budget test (110 KB since D-045).

### K-11 · Elite monster brains (`Core/ChoirSister.luau`, `Core/Gloamstalker.luau`, `Core/Bulwark.luau`)

Rows exist in `Data/Enemies/enemies.csv` and are described in `docs/specs/SPEC_ENEMIES_ABBEY.md`.
Write them like K-2 (`new`, `step(...) -> Intent`, data in `ai_rules.csv` and `attacks.csv`):

- **Choir Sister** (caster support): stays behind other undead, buffs nearby allies (the intent
  lists buff targets and the effect id; use K-3 effect shapes in `effects.csv`), flees light, and
  can be interrupted. Inputs: ally positions, players with light.
- **Gloamstalker** (stealth): invisible in darkness (intent says `hidden = true/false`), revealed
  and slowed in light, and ambushes players who are alone. Inputs: whether its own position is lit,
  and players' positions and lights.
- **Ossuary Bulwark** (defensive): its frontal shield blocks all hits (the intent exposes a facing
  for the server to apply). It turns slowly towards its target, so flanking works, and a stagger
  drops the guard. Add a minimal `Combat.luau` hook if blocking all frontal hits needs one, and explain
  it in the PR.
- Add `layout_packs.csv` rows so the layout can place elites in larger halls (weights low).
- Tests: each behaviour, including edge cases. Note that the Lead wires these into the game
  afterwards, so state clearly what the server must supply each think.

### 6.5 New work from Michael's first playtest (2026-12-24)

Michael played the build and asked for a lot of new systems. The design is in
**`docs/specs/SPEC_R2_PLAYTEST_ADDITIONS.md`** (read it first) and decisions D-028 to D-034. You build
the rules and data; the Lead fixes the played problems and wires everything into Studio.
**New order: K-12, K-13, K-14, K-15, K-16, K-17, then K-10 (now also covering the new profile
fields) and K-11.** One PR per task, as before. Don't edit `Core/Combat.luau` for these unless a
task says so; the Lead is changing parry in it now.

### K-12 · Abilities v2: four plus an ultimate (`Core/Abilities.luau`, `abilities.csv`, `effects.csv`)

- Each class gets 4 ability slots and 1 ultimate (spec §4). Design **4 starting abilities and 1
  ultimate per class** (keep the signature and the best existing ones; existing extras become
  unlockable alternatives), plus at least one alternative ultimate per class for later levels.
  Original names and effects; class-appropriate; no pure damage-multiplier ultimates.
- Add an `ultimate` flag (or `slot` column) to `abilities.csv`, and ultimate charge rules: charge
  from damage dealt and taken and slowly over time, reset on death, not carried between raids
  (`class_rules.csv`). Pure functions in `Abilities` for gaining, reading and spending charge.
- Update `Core/Progression.luau` and `Core/HubModel.luau` picks for 4 + 1 slots at level 1 and
  unlocks of alternatives; update `unlocks.csv` and SPEC_CLASSES §6. Tests for all of it.

### K-13 · Dodge roll rules (`Core/Dodge.luau`, numbers in `combat_rules.csv`)

`Dodge.try(state, fighter, rules, dir, armorWeightClass, now)` -> ok/why, with stamina cost,
cooldown, invulnerability window (`Dodge.invulnerable(state, now)`), roll distance and duration
scaled by armour weight class, and refusals while attacking, casting, staggered or out of stamina.
Return the roll path as plain data (start, direction, distance, duration) for the server to move
the character. The Lead adds the hook in Combat. Tests for every rule and edge.

### K-14 · Potion belt, keyring and bags (`Core/Belt.luau`, `Core/Keyring.luau`, data)

- Belt: 5 slots, one item kind per slot, stacks up to a per-item `belt_stack` (new column in
  `item_templates.csv`, only for belt-flagged items); add, remove, move between bag and belt, use
  from slot n (returns the item to consume). Belt and keyring contents must go through the item
  ledger like everything else (`Core/RaidLedger.luau`, `Core/Inventory.luau`): they count for
  weight, drop with the body, extract with the player. Extend those modules as needed, with tests
  that the ledger stays exact.
- Keyring: holds key items with no grid space; `Keyring.find(ring, lockId)` and consuming keys
  that are single-use. Add key templates (chest key, door key, lower-level key) and a `lock`
  concept in data that chests and doors refer to.
- Bags: add more bags to `bags.csv` (at least a belt pouch-sized bag and a large frame pack), loot
  table rows to find them, and mark which can be crafted or bought (used by K-17).
- A few potion templates if missing (health, stamina, antidote), with belt stack sizes.

### K-15 · Keybinds (`Core/Keybinds.luau`)

Pure model of spec §2: action list with PC and gamepad defaults, `bind(map, action, key)` that
refuses reserved keys and reports a conflict to swap, `reset`, and `encode`/`decode` for saving
in the profile (keys as strings, since Core can't use Enum). Tests.

### K-16 · Ancestry (`Core/Ancestry.luau`, `Data/Classes/ancestries.csv`)

Spec §7. Up to 3 lineages with shares that sum to 100 (in steps of 25); bonuses scale by share;
validate and compute the combined bonus table; list the appearance options a lineage unlocks
(ids only, tagged `free` or `premium`; premium options are cosmetic only and nothing sells
anything yet). Balance so no lineage is a clear best pick; explain the numbers in
`docs/balance/`. Tests.

### K-17 · Town economy and parties (`Core/Merchant`, `Core/Crafting`, `Core/Upgrade`, `Core/Party`)

- Merchant: buy and sell prices from item value and rarity, a sell-price cut, vendor stock lists
  per merchant in data, refreshing on a timer. Crafting: recipes in data (bags, potions, belt
  items), checking and consuming materials and gold. Upgrade: repair costs and the smith's
  upgrades, which must stay within the item's affix budget (no power beyond found gear).
- Party: create, invite, accept, leave, kick, leader hand-off, max 4, ready check for the raid gate.
- Everything goes through the ledger so gold and items are never created or lost by mistake. Tests.

### K-10 (updated) · Profile v2

Do this after K-17, as **one** profile version bump covering: saved loadouts (as before),
ancestry, keybinds, ultimate/ability picks, and belt/keyring contents in the stash.

### 6.6 Batch mode and more work (2026-12-24, v1.6)

Michael wants you to get through more at once. From now on:

1. **Merge #9 now** (approved earlier) if it is still open.
2. **Don't wait for a review between tasks.** Start each task on its own `cl/<topic>` (was `ks/` before v1.8) branch from the
   latest `main`, open its PR as soon as CI is green, and go straight on to the next one. Keep going
   down the queue until it is empty or you are told to stop. The Lead reviews PRs as they come in.
3. **Keep PRs independent** so they can merge in any order: one task per branch, branched from
   `main`, not from each other. Where two tasks must touch the same file (for example K-12 and K-14
   both touch data, K-14 and K-17 both touch the ledger), keep the shared edits small and say in the
   PR which other PR it overlaps. If one merges first, rebase the other on `main` and push again.
4. **Merge only on "approved, please merge"**, as before, in the order the comments give. If a PR
   gets "changes requested", fix it on the same branch before starting anything new.
5. Still no Studio, no spending, no publishing. Core stays pure Luau.

Queue after K-12 to K-17:

### K-18 · Loot balance pass (`Data/Loot/*.csv`, `docs/balance/LOOT.md`)

Playtests found monster bodies are often empty and the loot feels flat. Write a Lune script under
`tools/` that rolls `Core/Loot` many times per container and monster, and reports the chance of an
empty roll, items per roll, rarity mix and gold value per source. Then tune the tables so a body
is empty at most about 1 time in 4, chests always give something, deeper and rarer sources pay
better, and a full clear of a 4x4 raid (use `Core/Layout` to count sources) is worth a sensible
amount next to K-17 merchant prices. Put the before and after numbers in `docs/balance/LOOT.md`.

### K-19 · Boss brain: The Abbess Below (`Core/Abbess.luau`)

The boss in `docs/specs/SPEC_ENEMIES_ABBEY.md` and the GDD: multi-phase (thresholds by health),
plunges the arena into darkness (intent asks the server to snuff and later relight the arena's
lights), summons a few Hollowed, has telegraphed attacks with clear wind-ups, and rewards light
management and teamwork. Same shape as the other brains (`new`, `step(...) -> Intent`), data in
`enemies.csv`, `attacks.csv` and `ai_rules.csv`, tests for each phase and transition. List exactly
what the server must supply each think.

### K-20 · Raid timeline and the Murk (`Core/RaidTimeline.luau`)

Pure rules for `Data/Raid/raid_timeline.csv` and `raid_rules.csv`: given the raid clock, which
events have fired, which layers are sealed or swallowed, when Rope Climbs open, when the Last Light
lights and where (seeded choice among sites), and the Murk's damage to anyone left in a swallowed
layer. Return events once each, so the server can announce them. Tests over a full raid timeline.

### K-21 · Contracts and guild reputation (`Core/Contracts.luau`, `Data/Town/contracts.csv`)

Pre-raid objectives from the GDD (for example "extract with 3 lantern oils", "kill 5 Hollowed",
"open a Sealed Gate"): offering a few contracts per day, accepting up to 2, tracking progress from
plain events (`kill`, `loot`, `extract`, `open`), completing on extraction, rewards in gold and
reputation with three guilds (names and flavour in the spec). Rewards must stay sidegrades: gold,
cosmetic titles and recipe unlocks, never stat power. Tests.

### K-22 · Status effects runtime (`Core/Effects.luau`)

One place for timed effects on a fighter: apply, refresh, stack by the strongest-wins rule in
SPEC_CLASSES §7, expire, and read the combined modifiers (speed, damage taken, healing over time,
damage over time, hidden, revealed). Abilities (K-12), potions (K-14), ancestry (K-16), the Choir
Sister (K-11) and the Lampwraith chill should all use it. If `Core/Abilities.luau` already does part
of this, move that part here and keep Abilities using it. Tests.

### K-23 · Town windows view-model (`Core/TownModel.luau`)

After K-17: like K-9's HubModel, the pure state behind the Town Square windows the Lead will draw.
Merchant (buy list, sell list from the player's stash with prices, confirm), crafter (recipes with
"can make" and missing materials), smith (repair and upgrade options with costs), party board
(open parties, invite, ready check). Every action returns the new state or a reason it was refused,
and goes through K-17's rules. Tests.

### 6.7 Next batch (2026-12-24, v1.7)

All 14 PRs of the last batch are in `main`; together they pass every check (331 specs). Thank you:
the PR descriptions and wire-up notes were excellent. Same **batch mode** as section 6.6 (one branch
and PR per task, from `main`, don't wait between tasks, merge on "approved, please merge" in the
order given). The Lead is now wiring the dodge roll, abilities and ultimates, the belt and keyring,
and the Controls menu into the game, so **avoid changing the public functions of `Dodge`,
`Abilities`, `Belt`, `Keyring`, `Keybinds` and `Inventory`** without saying so in the PR. The aim
of this batch is to make wiring the game easier and to fill content gaps.

### K-24 · Raid session (`Core/RaidSession.luau`)

One pure object per player per raid that ties the pieces together, so the server makes a few calls
instead of many: `start(profile, loadout, db, now)` builds the raid inventory from the saved
loadout (equipment, belt, keyring) through the ledger hooks K-14 described, the ability caster with
its ultimate (K-12), the dodge state (K-13), the effects (K-22) and the accepted contracts (K-21);
then plain calls for events (`onKill`, `onLoot`, `onDamage`, `onExtract`, `onDeath`) that update
charge, contracts and the ledger; and `finish(...)` returns the profile result and XP for
`Profile.raidResult` and `Progression.gain`. Include ancestry bonuses (K-16) in the stats it
reports. Tests that run whole raids (extract, die, crash) and keep the ledger exact.

### K-25 · Ability effects as commands (`Core/AbilityRunner.luau`)

For every ability and ultimate in `abilities.csv`/`effects.csv`: turn "this ability went off" into a
list of plain commands for the server, for example `{kind = "apply_effect", target = id, effect =
...}`, `{kind = "spawn_light", pos, radius, seconds}`, `{kind = "snuff_lights", pos, radius,
seconds}`, `{kind = "projectile", row, from, dir}`, `{kind = "dash", to}`, `{kind = "zone", shape,
seconds, effect}`, `{kind = "decoy", count}`, `{kind = "noise", radius}`. The server supplies what
it knows (caster position and facing, targets in range with team and position, lights in range) and
runs the commands. Cover every ability; say which commands each one emits in a table in
SPEC_CLASSES. Tests for each.

### K-26 · Weapons for every class (`attacks.csv`, `projectiles.csv`, `Data/Classes/kits.csv`)

Only swords, axes, maces, daggers and the shield bash have attack rows. Add light and heavy attacks
for every family classes can use: `staff`, `focus` (a short-range magic bolt using a projectile
row), `tome` (off-hand), `bow` and `bow_heavy` (draw, hold, release: the heavy attack is a full
draw; uses arrows from the bag), `crossbow` (slow reload, flat bolt), `shield_light`. Add rows to
`projectiles.csv` where needed. Then a free starting kit per class in `kits.csv` (the "Delver's
Kit": a weapon, light armour, a torch, bandages, and arrows for Rangers), replacing the single kit
in `Config.Kit` (the Lead will switch to it). Make sure every class can fight from level 1. Tests
that every class's kit is valid for that class and every family it can wield has attacks.

### K-27 · (Lead) More than one layer (`Core/Layout.luau`)

> **Status 2026-12-25:** floors, stairs and ropes are done by the Lead (D-040; since D-041 every rope leaves the raid). Sealed Gates and keys are left, also with the Lead.

Raids have layers (SPEC_RAID_AND_EXTRACTION): extend the layout generator to make 2 or 3 layers in
one call, linked by descents (stairs down) and by Rope Climbs going up, with the Lift on layer 1
only, Sealed Gates (locked with `locks.csv` keys, K-14) placed behind side rooms, and keys for them
placed in chests or on elites on the same or a higher layer. Keep each layer's existing guarantees
(every room reachable, exits reachable). Return what the server needs to build each layer and link
the descents. Tests over many seeds.

### K-28 · Economy check (`tools/economy_report.luau`, `docs/balance/ECONOMY.md`)

Using `Core/Loot`, `Core/Layout`, `Core/Merchant`, `Core/Crafting`, `Core/Upgrade` and the contracts,
simulate many raids for a cautious player and a greedy one: gold and items earned per raid, what
repairs, crafting and upgrades cost, how many raids until a full Fine set, and where gold piles up
or runs dry. Tune prices and rewards so a new player can afford a bag upgrade within a few
successful raids and nobody needs to grind more than about ten raids for a sidegrade. Report the
numbers before and after.

### K-29 · Checking what clients send (`Core/Validate.luau`)

Pure checks the server can run on every client request, so a cheating client can't do much: move
speed and teleport distance against what the character could do, attack, block and dodge rates
against the rules, interaction distance to chests, bodies and prompts, inventory moves that are
legal for the grid, and requests on objects the player can't see. Return accept or a reason, and a
running suspicion score per player that the Lead can log. Keep false positives very low under
lag (use generous margins and the LagComp numbers). Tests including laggy but honest players.

### 6.8 New direction (2026-12-24, v2.0)

### K-30 · (Lead) Monsters for floors 2 and 3 (`enemies.csv`, `attacks.csv`, `layout_packs.csv`, `Core/` brains)

> **Status 2026-12-25:** done by the Lead (`Core/Creature`, `MonsterService`).

Floor 1 is done and is the example: see `en_thrall`, `en_werewolf` and `en_vampire` in the three CSVs. The Lead
builds the models and wires the brains; you do rules, numbers and tests.
- **Floor 2:** goblin (quick, runs when hurt, comes in groups), goblin archer (reuse the Bonewright brain),
  ooze cube (slow; splits into two small cubes once when beaten), gnoll (hunts in pairs, one circles behind)
  and troll (elite: big, slow, heals when left alone for a few seconds).
- **Floor 3:** imp (small, throws fire), demon brute (elite: charges in a straight line and is stunned by a
  wall), stone golem (heavy front armour, weak from behind; the Bulwark brain may fit) and geode (the
  crystal creature: a short burst of shards around it when hit hard).
- Reuse the brains in `Core` where they fit, and write a new pure one only where the behaviour needs it,
  with tests in the style of `Gloamstalker` and `Bulwark`.
- Damage: gentler than before. A new Warrior standing still should last at least 12 s against any single
  basic monster.
- Loot tables of their own, within the loot-curve checks in `tools/datacheck`.
