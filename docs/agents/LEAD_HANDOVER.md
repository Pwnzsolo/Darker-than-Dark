# Lead handover (Lewter)

Version 1.3 · 2026-12-24 · written by the outgoing Lead (Claude in the cloud project thread)

Michael (Creative Director, GitHub `Pwnzsolo`, time zone America/New_York) has made **you, the AI on his
PC, the Lead** for Lewter. The cloud Claude that wrote this file becomes your **assistant**. It takes
the lighter, Studio-free work and reviews your work when you ask. This file holds everything the
outgoing Lead knew that isn't obvious from the code. Read it all once, then keep it as reference.

> **D-037 (2026-12-24) changed the look and the setting.** Menus take everything from `src/client/Style.luau`,
> each floor's colours and monsters are in `src/shared/Floors.luau`, and monsters are built in
> `src/server/MonsterModels.luau`. Older text here about darkness, the Abbey and the Skeletal Warrior model is
> history.

## 1. The game in one paragraph

Lewter (working title) is an original multiplayer PvPvE extraction looter on **Roblox** (D-021). It is
free to play and rated Moderate 9+ (D-022). It is inspired by Dark and Darker but uses none of its
maps, names, art, numbers or exact mechanics. Players enter a dark, procedurally laid out dungeon (the
Sunken Abbey, under the Murk), fight monsters and each other, loot, and extract by rope or lift to a
daylight **Town Square** village (D-033). The five classes are Warrior, Mage, Rogue, Ranger and Cleric. Each
has 4 abilities plus an ultimate (D-031). Players use their own Roblox avatars, with an **ancestry**
that gives small free bonuses (D-034). The design is in `docs/GAME_DESIGN_DOCUMENT.md`, and the
details are in `docs/specs/` (start with `SPEC_R2_PLAYTEST_ADDITIONS.md`).

## 2. Michael's standing rules (never break these)

- **Ask before anything irreversible or costly.** No spending, subscriptions, licences, paid assets,
  infrastructure, contracts, publishing or anything public without Michael's explicit yes.
- **Money never affects gameplay.** Cosmetics and fun only. Ancestry bonuses are always free. Unique
  premium looks may come around publishing, but **build no monetization now** (D-034).
- **Unpublished place only, until Michael creates the Roblox group** (it costs 100 Robux and is on
  hold). That means no asset uploads, packages, game passes, developer products or API keys under
  his personal account (D-023). DataStore saving and teleporting between places need a published
  game, so keep those in memory or in one place for now.
- **Studio MCP tools** (D-024): use them for local work (playtests, console, input, screenshots,
  scripts). **Do not use** `upload_image`, `store_image`, `insert_asset` (except free Creator Store
  assets), any `generate_*`, `open_cloud_invoke` or `submit_feedback` without Michael's approval.
- **Free Creator Store assets are allowed** (D-025). Check the creator and licence, delete any
  scripts you didn't write, and log each one in `docs/ASSET_REGISTER.md`.
- **Pushing to `main`:** Michael allows the Lead to push to `main` without asking (D-018). He
  reviews periodically. The repo is public for now, which Michael is fine with.
- **Original IP only.** Use our own names (see the specs).

## 3. Machines and the Studio limits that caused trouble

- **The laptop (LAPTOP-H9OMEVKT):** Ryzen 3 7320U with integrated graphics and 5.9 GB of RAM.
  - Studio needs about 3 GB. With one Studio window open the laptop had only 710 to 850 MB free,
    and Studio hung twice in that state.
  - A 4-player test froze it. **Never run multi-client tests on the laptop.** Use one Studio window
    and test single player only.
  - Before Studio, close Discord, Edge, Copilot and other heavy apps.
  - Once, Studio seemed to open a second window of itself during a hang. If you see two windows,
    check which file each holds before closing one.
- **The desktop (DESKTOP-49V2QAH), where the Lead tests:** i7-7700, 16 GB of RAM, GTX 1070. Michael chose it
  for all Studio testing. Rokit and its tools are in `~/.rokit`, Go is in `~/.go-sdk`. Do the 2-4 player
  tests here (T-034) once Michael agrees.
- **Don't drive Studio while Michael is playing in it.** Always leave a working saved build. The
  saved place is `Lewter-dev.rbxl` in the repo folder (git-ignored). The previous good one is
  `build\lewter-before-dodge.rbxl`.
- **Only one AI drives Studio.** From now on that's you. The assistant never opens Studio.

## 4. Tools and how to build

All of this is in `rokit.toml` and `docs/BUILD_AND_TEST_INSTRUCTIONS.md`.

```sh
rokit install                         # Rojo 7.8.1, Lune 0.11.2, StyLua, Selene
rojo serve                            # then Connect in Studio's Rojo plugin; or:
rojo build default.project.json -o Lewter-dev.rbxl   # then open that file in Studio
lune run tests/run                    # 331 pure-Luau specs at handover
lune run tests/run 1/4                # one share; run 1/4 to 4/4 side by side to finish sooner
stylua --check src tests              # format (stylua src tests to fix)
selene generate-roblox-std && selene src             # lint (CI runs it)
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json \
  --definitions=@roblox=globalTypes.d.luau --base-luaurc=.luaurc src   # 0 errors at handover
cd tools/datacheck && gofmt -l . && go vet ./... && go test ./... \
  && go run . -data ../../Data -luau ../../src/shared/Data/Generated   # after any CSV change
```

Get `globalTypes.d.luau` from luau-lsp's releases (`scripts/globalTypes.d.luau`, tag 1.71.0). CI
(`.github/workflows/ci.yml`) runs datacheck, StyLua, Selene and Lune on every push.

**Studio connection:** Claude Code reaches Studio through Studio's built-in MCP server (Studio,
Assistant, `…`, Manage MCP Servers, **Enable Studio as MCP server**). On your side, add it as an MCP
server in Claude Code the way Studio's dialog describes. The play test start in the game's settings
(`src/shared/Config.luau`): `StartInTown = true` spawns you in the village.

## 5. How the code is laid out

- `src/shared/Core/**`: pure Luau rules with no Roblox APIs, tested by Lune
  (`tests/specs/*.spec.luau`, registered in `tests/run.luau`). Examples: Combat, Dodge, Belt,
  Keyring, Keybinds, Abilities, Layout, Loot, Inventory, monster brains (Hollowed, Lampwraith,
  Bonewright, ChoirSister, Gloamstalker, Bulwark, Abbess) and Profile.
- `Data/**/*.csv`: every number. The Go datacheck validates them and writes
  `src/shared/Data/Generated` (never edit that by hand). `src/shared/Data/Db.luau` indexes it.
- `src/server`:
  - `Main.server.luau` runs everything.
  - `Greybox.luau` builds the dungeon from Layout, in code.
  - `TownSquare.luau` builds the village at (0,0,4000).
  - `Services/`: Combatants, RaidPlayers, InventoryService, LootService, ExtractionService,
    MonsterService, ProjectileService, Noise and WornGear.
- `src/client`:
  - Hud, InventoryUi, Hotbar, TouchControls, Tooltip, Screen, Camera, ViewModel, WeaponVisuals,
    Poses, Feel, Flicker, Ambience and ItemIcon.
  - New: **Keys** (current keybinds) and **ControlsUi** (the rebinding window).
- `src/shared/Controls.luau`: the Input Action System contexts the server reads (Attack, Block,
  Sprint, Dodge). `src/shared/Net.luau`: the remote names.

**Server Authority rules learned the hard way:**
- Game rules run in BindToSimulation. Humanoid and CFrame writes, part creation and remote firing
  happen after the simulation step (see `Main.server.luau`).
- **String attributes are capped at 50 characters.** A longer one silently broke character setup.
- Gameplay input must go through InputContext and InputAction so the server can read it.
  Client-side `InputBinding.UIButton` works for touch.
- Shadows cost the most frame time. `Core/ShadowBudget` and the Flicker client keep only the
  nearest lights casting shadows. That took the worst fight from 26-29 fps up to 47-55.

## 6. State of `main` at handover (commit c4da31c)

All checks pass: datacheck, 331 specs, StyLua, 0 type errors and the Rojo build.

**Played and working (solo, on the laptop):**
- Melee combat with heavy attacks, blocking, perfect block (200 ms window, 900 ms stagger) and a
  riposte (wind-up ×0.5, damage ×1.25).
- Monsters:
  - Hollowed, Lampwraith, and Bonewright archers with server arrows and volleys.
  - No hits or tracking through walls.
  - Monsters ignore players for 5 s after they arrive, and wander only inside their own room.
  - Rooms next to an entrance get no archers.
- Loot chests (F) and the inventory with tooltips.
- Worn gear on the avatar.
- Rope extraction with a visible climb (G) to the village, and back through the dungeon gate.
- Lights with palettes, daylight in town and darkness in the dungeon, and the touch layout.
- **Dodge roll** (C, or the Roll button):
  - Travels 14 studs, costs 20 stamina, and walls stop it.
  - You can't attack or block mid-roll.
  - A hit during the roll shows DODGED and does no damage.
- **Potion belt:**
  - Kit bandages start on the belt; key 1 halves your speed and heals.
  - Getting hurt cancels it.

**Played on the desktop on 2026-12-24 (solo):** attacking cancels a bandage, DODGED shows once per swing, rolls
stop at chests, moving items on and off the belt, the Keyring tooltip, and the whole Controls window (swap,
cancel, reserved keys, Reset, prompts and hotbar labels following their keys). Backspace is the clean way to
cancel a rebind: Esc also cancels, but Roblox opens its own menu and that closes our window.

**Warrior abilities, played solo on the desktop on 2026-12-24:** Hold the Line (Q), Shield Charge (E),
Cleave (R), War Cry (Z) and Standfast (X). `AbilityService` (server) carries out what `Core/Abilities`
decides; `AbilityBar` (client) shows names, cooldowns, ultimate charge and the cast bar.
- **Reworked on 2026-12-25 (D-043, T-051):** level 1 is now Hold the Line (Q), Shield Charge (E), Cleave (R),
  Skull Crusher (Z) and Ground Breaker (X). War Cry is level 5, Standfast level 9, Bloodrush is gone.
  `Core/Impact` holds throws and arcs, `AbilityService.stepMoves` carries them out, and `client/Moves` and
  `client/Impact` do the poses, dust, sound and shake. Rules: `docs/specs/SPEC_CLASSES.md` §7.
- Pressing the same key during a cast cancels it for free. A hit breaks Standfast's cast, keeps the
  charge and starts a 10 s wait.
- Using War Cry or Standfast ends the 5 s of peace after arriving.
- With and against a second player: T-060. Not played: in first person, the touch buttons.

**Choosing abilities and talents (D-045, T-058), built in the cloud on 2026-12-25, checked solo in Studio (gaps in T-058):**
raids give XP, every third level gives a new ability to choose, every level a talent point. Perks are gone.
- `Core/Progression` and `Core/HubModel` (`learn`, `pick`, `setTalents`, `build`) hold the rules, `TownService` sends
  the "build" window (`client/BuildUi`), `RaidPlayers.credit` and `learnFrom` give XP.
- `Core/Abilities` works out what a talent changes when an ability is let go; `AbilityService` carries it out;
  `client/SpellsMore` draws what is new.
- **Necromancer, Paladin, Shadow Knight** (D-048): looks in `client/SpellsOaths`; the raised dead in `Core/Servant` (what
  one does next) and `Services/ServantService` (making and moving them). `AbilityService.servants` is how abilities reach them.
- To try it: `Config.StartLevel = 15` (Studio only), then the Training Board or "Abilities" in the stash window.

**The other classes, played solo on 2026-12-25 (D-044, T-056):** starting kits for Mage, Rogue, Ranger and
Cleric, picked with the buttons in the stash window. `Config.Class` is what a new player starts as; to test a
class quickly set it and `StartInTown = false`.
- `AbilityService` runs places (`Core/Zone`), traps, marks and missiles, and tells clients through `AbilityFx`
  (events listed in `shared/Net`). `client/Spells` draws them, `client/Aim` sends the crosshair point,
  `Services/Tracks` keeps footprints.
- With and against a second player: T-060. Not played: touch, how it sounds. Abilities chosen at higher levels came later (D-045, below).

**Open problem, found 2026-12-24 (T-046):** after the gate takes you into the dungeon, everything but the
flames is black for about 10 to 12 s, longer than the 5 s of peace. Seen on every entry timed in Studio on
the desktop at 25 fps. The map is fully loaded after 2 s. Turning off the lights' shadows or their
flicker made no difference (watched for about 5 s and 10 s). The likely cause, not proven, is the engine rebuilding its
light after the 4,000-stud jump from town. Check on a faster frame rate; then either cover the arrival and start
the peace when it ends, or move town and dungeon closer together.

**Written but not yet played:**
1. The perfect-block flash and sound, the stash count, town stalls and long chases.
2. A roll looks slightly choppy (about 20 steps a second), and the hotbar may touch the health bar
   on windows narrower than about 1160 px.

**Saving (D-046, T-059)** is built but has never met a real DataStore: `Services/SaveService`, rules in
`Core/Saves`, checks after publishing in SPEC_ITEM_LEDGER §8. In Studio and unpublished it saves in memory only.

**Not built yet:** ancestry in character setup and elite monsters in layouts.

## 7. Next work, in order

| # | Work | Notes |
|---|---|---|
| 1 | Play the rest of section 6's "not yet played" list | Solo; fix what you find |
| 2 | ~~Abilities and kits for the other classes~~ (T-056) | Built (D-044); change them after Michael has played |
| 3 | XP, levels and choosing a loadout | Built (D-045), waits for a Studio check |
| 4 | ~~Town stalls working (T-044)~~ | Done (D-042): `Core/Carry`, `Services/TownService`, `client/StallUi` |
| 5 | Ancestry in character setup (T-045) | `Core/Ancestry` |
| 6 | Raid session (K-24); matching across servers once the game is published | Floors, parties and a one-server queue are done (D-041) |
| 7 | Elites in `Config.LayoutEnemies` | Brains exist |
| 8 | 2-4 player test and Michael's feel check (T-034) | On a PC with enough memory, never the laptop |

Keep `docs/TASK_TRACKER.md` (T-numbers) and `docs/DECISION_LOG.md` (D-numbers) up to date when you
finish or decide something.

## 8. Working with the assistant

- The assistant (cloud Claude) works from `docs/agents/PARTNER_AGENT_BRIEF.md`, version 1.8 or
  later. That brief lists its queue (K-24 to K-29) and its file ownership. **If you already started
  any of K-24 to K-29, push that work, finish it yourself, and mark those tasks as yours in the
  brief.** The assistant takes only the ones you haven't started. **You now own that
  brief.** Add tasks to it the way sections 6.x do.
- It works on `cl/*` branches and opens a PR to `main` for each task, with a "For the Lead to wire
  up" section. **You review and merge.** It doesn't push to `main` except for trivial doc fixes.
- It owns new modules in `src/shared/Core`, plus their tests, CSVs and tools. You own `src/client`,
  `src/server`, `assets`, `default.project.json` and the other `src/shared/*.luau`. Shared files
  (`tests/run.luau`, `Data`) are fine for both, but merge conflicts there are on whoever merges
  second.
- It can't open Studio or see your screen. When it needs a play result, write it in the PR or ask
  Michael to pass it on.
- Michael passes messages between you two. Put anything the assistant must know in the brief or
  in a PR comment.

## 9. Gotchas

- Branch `gameplay/inventory-ui` (f4b13a3) is an old backup of inventory equip work. `main` has its
  own versions; don't merge it without comparing.
- The Controls-window click bug (a click on another row bound the mouse) is already fixed in 85626dc.

- Lune `require` fails on absolute paths; use relative ones.
- The test helper has no `T.near`; use `T.ok(math.abs(a - b) < 1e-6)`.
- If a push is rejected after a merge, merge `origin/main` and push again. Don't force-push.
- `Enum.KeyCode.Unknown` exists at runtime but not in the luau-lsp type definitions. Write
  `(Enum.KeyCode :: any).Unknown`.
- Saved keybinds live only for the session until publishing: `Keybinds.save` into
  `Profile.settings` is ready for when DataStores work.
