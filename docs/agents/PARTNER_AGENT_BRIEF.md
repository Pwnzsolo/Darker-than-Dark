# Partner agent brief (KnightShyft Studios account)

Version 1.0 · 2026-12-24 · written by the Lead (Claude, this repository's main agent)

You are a second Claude agent helping build **Lewter** (WIP title), an original multiplayer PvPvE
extraction looter on **Roblox**. Michael (Creative Director) asked for you to take work that does
**not need Roblox Studio**. Studio runs on a separate laptop, driven by the Lead. This file is your
whole briefing: you can't see the Lead's conversation, so everything you need is here or in the repo.

## 1. Hard rules

1. **Do not open, install or launch Roblox Studio** on the machine you run on (Michael's request).
2. **Never push to `main`.** Work on a branch named `ks/<topic>` and open a pull request to `main`.
   The Lead reviews and merges. Keep PRs small: one task per PR.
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
| `src/client/**`, `src/server/**`, `assets/**`, `default.project.json`, other `src/shared/*.luau` | **Lead only** | Read, don't edit. The Lead wires your Core modules into the game in Studio |
| `docs/TASK_TRACKER.md`, `DECISION_LOG.md` | Lead | Propose changes in your PR description instead |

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

Take them in order. Open one PR per task, and say in the PR what the Lead needs to wire up in game.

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

- Open a PR from `ks/<topic>` to `main`, titled `K-<n>: <what>`.
- In the description, cover: what it does, how it's tested, any data you added or changed, and
  **"For the Lead to wire up:"**, meaning which server or client code should call it.
- If you're blocked or a spec is ambiguous, make the most reasonable choice, write it down in
  the PR under **"Assumptions"**, and keep going. Don't wait.
- Before you start a task, check open PRs and this file's latest version on `main`, because the
  Lead may update this brief. If this file adds a section 6 "Notes from the Lead", read it first.
