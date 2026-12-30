# Task Tracker

Status: `todo` · `doing` · `review` · `done` · `blocked`

## M0 · Foundation

| ID | Task | Owner | Status | Depends on | Acceptance criteria |
|---|---|---|---|---|---|
| T-001 | Assess environment and agents | Lead | done | | AGENT_DIRECTORY.md v0.1 |
| T-002 | Engine/stack research and recommendation | Lead | done | | TECHNICAL_ARCHITECTURE.md v0.1 |
| T-003 | Core document set v0.1 | Lead | done | | 10 docs + executive report in project files |
| T-004 | Creative Director approvals D-001…D-010 (camera, title, setting, business model, identity done) | Michael | done | T-003 | Decisions marked Accepted |
| T-005 | Inspect PC: OS, GPU, RAM, disk, UE install (laptop done: not viable; desktop pending) | Lead via PC | done | PC online | Specs recorded in BUILD_AND_TEST_INSTRUCTIONS.md |
| T-006 | Create private GitHub repo with LFS + `.gitattributes` for UE (using existing Pwnzsolo/Darker-than-Dark) | Lead | review | T-004 (D-003) | Repo exists, docs moved to `/docs` |
| T-007 | Install toolchain on PC (UE 5.9, Visual Studio, Claude Code, Unreal MCP) | Michael + PC session | superseded | T-005 | Editor opens; MCP responds locally |
| T-008 | Empty C++ project with module layout | PC session | superseded | T-006, T-007 | Builds editor, Win64 client, Linux server |
| T-009 | Backend skeleton: Nakama + Postgres in Docker, Go module, CI (ledger, online service, Nakama module with end-to-end matchmaking test, all in CI; Docker compose pending for the desktop) | Lead | done | T-006 | `docker compose up` + tests green in CI |
| T-010 | Melee combat design spec (M1) → specs/SPEC_M1_MELEE_COMBAT.md | Lead | review | T-004 (D-006) | Spec reviewed by Michael |
| T-011 | Item instance + ledger design spec → specs/SPEC_ITEM_LEDGER.md; implemented in backend/ledger, tests L1–L6 pass (L5 at 10,000 raids: 0 dupes) | Lead | review | | Spec with anti-dupe test plan |
| T-012 | Copy docs to C:\Users\Pwnso\OneDrive\Desktop\KnightShyft Studios\Darker than Dark | Lead | blocked | PC online | All docs present in folder |
| T-013 | Game data v0.1: items, rarities, affixes, loot tables, enemies, attacks (`/Data`) + validator, loot-curve tests and balance report (`docs/balance/LOOT_REPORT.md`) | Lead | done | | CI validates data; curve targets pass |
| T-014 | Class kits v0.1: 4 classes, 24 abilities, 32 perks (`Data/Classes`) + equip rules, validator and spec (`docs/specs/SPEC_CLASSES.md`) | Lead | done | | CI validates budgets, signatures, equip rules, starter kits |
| T-015 | Raid timeline, Murk and extraction rules (`Data/Raid`, `SPEC_RAID_AND_EXTRACTION.md`) + validator | Lead | done | | CI validates warnings and ordering |
| T-016 | Sunken Abbey map layout spec (`SPEC_MAP_SUNKEN_ABBEY.md`) | Lead | review | | Michael review; greybox in M2 |
| T-017 | Abbey enemy behaviour spec (`SPEC_ENEMIES_ABBEY.md`) | Lead | review | | Michael review |

M0 tasks T-005, T-007, T-008, T-009 and T-012 were Unreal-specific and are closed as superseded by D-021 (Roblox). The Unreal backend is archived in `archive/unreal-backend`.

## R0 · Roblox setup

| ID | Task | Owner | Status | Depends on | Acceptance criteria |
|---|---|---|---|---|---|
| T-018 | Restructure repo: archive Unreal backend/docs, move validator to `tools/datacheck` | Lead | done | D-021 | Go tests pass from new location |
| T-019 | Rojo project, `rokit.toml`, StyLua/Selene/strict config | Lead | done | | Files in repo; CI format + lint green |
| T-020 | CSV → Luau generator (`-luau`, `-luau-check`) | Lead | done | T-018 | 14 modules generated; CI fails if stale |
| T-021 | Pure Luau core: Rng, Loot, RaidLedger + Lune tests | Lead | done | T-020 | 12 tests pass incl. 10,000-raid fuzz with 0 duplicates |
| T-022 | CI workflow `ci.yml` replacing backend CI | Lead | done | T-018 | Green on main |
| T-023 | Rewrite architecture, roadmap, build, risk docs for Roblox | Lead | done | | Docs v2.0 |
| T-024 | Connect Studio on laptop: Rokit, Rojo, Studio MCP; 2-client boot playtest (done; Studio MCP toggle pending, Michael) | Lead + Michael | done | T-019 | Boot messages print on server and clients |
| T-025 | KnightShyft Studios Roblox group | Michael | blocked | 100 Robux | Group exists; needed before R2 |

## R1 · First Blood

| ID | Task | Owner | Status | Depends on | Acceptance criteria |
|---|---|---|---|---|---|
| T-026 | Combat core (`Core/Combat`) + `combat_rules.csv` | Lead | done | | 13 tests incl. C3 parry window, C5 stamina |
| T-027 | Raid inventory (`Core/Inventory`) + `carry_rules.csv`, `bags.csv` | Lead | done | | 9 tests: class rules, grid, stacks, bag swaps, weight, bodies |
| T-028 | Extraction state machines (`Core/Extraction`) | Lead | done | | 4 tests: Lift timings/capacity, Rope weight/interrupt |
| T-029 | Hollowed brain (`Core/Hollowed`) + `ai_rules.csv` | Lead | done | | 5 tests: hearing range, sneaking, chase, give up |
| T-030 | Server services: Combatants, RaidPlayers, Loot, Extraction, Monsters, Noise; client HUD, camera, telegraphs; code-built greybox | Lead | review | T-026..29 | Runs in a 2-player Studio playtest without script errors |
| T-031 | Anti-ESP research spike | Lead | done | | `docs/research/ANTI_ESP_SPIKE.md` |
| T-032 | Streaming radius + server-gated footstep audio (from T-031) | Lead | in review | T-030 | Other characters disappear beyond ~45 m in playtest |
| T-033 | Lag compensation (rewind) for player-vs-player hits | Lead | in review | T-030 | C1 swing matrix at 150 ms |
| T-034 | 4-player playtest + Michael feel check (C6) | Michael + Lead | todo | T-030 | Sign-off or change list |
| T-035 | Parry feel under latency: measured ~100 ms input-to-guard delay locally; revisit window/rewind with T-033 | Lead | in review | T-033 | Parry succeeds reliably at 150 ms simulated latency |
| T-036 | Light fixtures with colour palettes: 8 kinds (wall torch, iron sconce, lantern, candles, candelabra, brazier, chandelier, crystal), palettes in Data/World/light_palettes.csv, code fallbacks plus Studio-built models in assets/lights | Lead + laptop | done | | Every room lit by fixtures; palette swap changes flame, glass, particles and light |
| T-037 | First-person view model: arm and weapon drawn in camera space with swing, block and stagger poses | Lead | done | | Swings read clearly in first person; Michael feel check |
| T-038 | Bonewright Archer in play: server arrows, sight, rattle, volleys | Lead + laptop | done | K-2, K-5 | Archer fights as specced in solo test |
| T-039 | Playtest fixes: no hits or tracking through walls, visible rope climb to town, windows close with menu, tooltip at cursor | Lead | in review | | Michael replays and confirms |
| T-040 | Perfect block: clear feedback, stagger for a counter, faster riposte | Lead | in review | T-035 | Michael feels it |
| T-041 | Dodge roll wiring (rules K-13) | Lead | done | K-13 | Roll avoids a swing in play |
| T-042 | Visible worn gear (armour and weapons on the avatar) | Lead + laptop | done | | Equipped gear shows in first and third person |
| T-043 | Ability hotbar Q E R Z X, belt 1-5, mobile buttons, Controls menu | Lead | doing: every class, belt and Controls played on PC (T-056); touch buttons unplayed | K-12, K-14, K-15, K-25 | All usable on PC and mobile |
| T-044 | Town Square greybox: arrival, stash, merchants, crafter, smith, party board, raid gate | Lead + laptop | done, waits for Michael's look: party board and queue (T-055); stash, merchant, smith and crafter with gear that carries over (D-042). Played solo in Studio on 2026-12-25: buy, sell, repair, craft, extract, die. Not tested: two players looting each other's gear in play (rules are tested), a real touch screen | K-17 | Extract, trade, form a party, queue again |
| T-045 | Ancestry in character setup and appearance | Lead | todo | K-16 | Lineage shows on the avatar and applies bonuses |
| T-046 | Dungeon is black for about 10 s after arriving | Lead | review: rooms are visible at once since D-037, lamps still take about 10 s | | You can see within a second or two of arriving, or a covered arrival lasts until you can |
| T-047 | New look (D-037): menus and HUD | Lead | review | | Michael likes the menus |
| T-048 | Floor 1, the cursed mansion: rooms, light, thralls, werewolves, vampires | Lead | original monsters and rooms are in the game (D-038), waiting for Michael to play it | | Michael likes the floor and its monsters |
| T-049 | Floor 2, the goblin dungeon: look and models | Lead | look, props and four monster models done; waits for K-30 (monster rules) and K-27 (linked layers). See it with Config.Layer = 2 | K-27, K-30, T-048 | Playable floor |
| T-050 | Floor 3, demons and crystal creatures: look and models | Lead | look, props and four monster models done; waits for K-30 (monster rules) and K-27 (linked layers). See it with Config.Layer = 3 | K-27, K-30, T-049 | Playable floor |
| T-051 | Rework the Warrior's abilities | Lead | built (D-043), waits for Michael's feel check: every level 1 ability now moves, floors or stops enemies. Tried on monsters in Studio on 2026-12-25. Not tested: against a second player, in first person, how the sounds sound, touch | T-048 | Michael likes how they feel |
| T-052 | Rebuild the Town Square in the same original style | Lead | done: Michael likes it (2026-12-25) | T-048 | Michael likes the town |
| T-053 | Playtest notes: the thrall's extra legs, 7x5 inventory, bag sizes and rarities as loot, stairs to the next floor | Lead | done, waits for Michael's look. The extra legs were two faults in `tools/models/export.py`: pinned layers ignored left and right (each foot carried both shoes), and the split coat tails rode on the thighs. `tools/models/walk.py` now pictures every monster in mid-step before an upload | | Michael finds a bag, sees no extra legs and walks down the stairs |
| T-054 | Floors 2 and 3 live (K-30, K-27 first half): nine monsters with their own habits (`Core/Creature`), three floors in one raid, stairwells down, ropes up one floor (`FloorService`, `Greybox`) | Lead | done and played through on 2026-12-25; numbers need Michael's feel. Sealed Gates and keys are still to do | K-27, K-30 | Michael plays all three floors |
| T-055 | Doors with locks, lamps to put out, escape ropes on every floor, corner starts, parties of 4 and the dungeon queue (D-041) | Lead | built and played solo on 2026-12-25: queue, corner start, doors and locks, lamps, both stairs, the rope out of floor 1, a closed door keeping a thrall out. With two players the same day: invitation, ready check, a party sharing a corner, teammate names, two rivals in different corners, rival hits (130 to 68 in four) and hits on a teammate (half, 130 to 99), and a door used by the message a tap sends. Not tested: three or more players, all four corners at once, a real touch screen | T-054 | Michael plays a raid against another party |
| T-056 | Rogue, Ranger, Mage and Cleric: starting kits, looks, class choice in the village (D-044) | Lead | built, waits for Michael's feel check. Tried on monsters in Studio on 2026-12-25, every starting ability seen working, plus picking the Rogue in the village and entering the dungeon. With a second player: T-060. Not tested: touch, how it sounds | T-051 | Michael likes how they feel |
| T-057 | Sound pass: named cues, our own sounds, monster voices, echo and background for each floor | Lead | in progress. Built: the cue system (SPEC_SOUND), hooks for every moment on the list, echo for each floor. The first 66 sounds (fights, footsteps) are uploaded and in the game as placeholders. Checked in Studio on 2026-12-25 with the volume turned down: every file loads, monsters sound like bone, stone, slime or spirit when hit, footsteps follow village, wood and rugs. Nobody has listened to it yet. Waiting: Michael's ears, and sounds from row 23 of SOUND_LIST on | T-056 | Michael likes how a raid sounds; every sound shipped has a commercial licence |
| T-058 | Choosing abilities and talents: XP from raids, the build window in the village, 25 abilities and ultimates playable for the first time, 130 talents (D-045) | Lead | built. Checked solo in Studio on 2026-12-25: the window both ways, learning, swapping, taking and refunding a talent, no changes in a raid, all 25 abilities, about 23 talents, XP and the level-up after extracting. Used on a teammate, shared kill XP and XP after dying: T-060. Not tested: touch, about 100 of the 130 talents in the game (rules only, in `Abilities.spec`), balance (tests used 900 health and fast ultimate charge). Open for Michael's view: Ward's dome now rises around the Mage, not where they look, so the Repelling Dome talent never throws an enemy towards them (our pick on 2026-12-25; one line in `AbilityService.release` puts it back) | T-056 | Michael likes building a class |
| T-059 | Saving progress: levels, abilities, talents, gear, gold, stash and keys (D-046) | Lead | built and tested on a stand-in, in CI. Tried in Studio with two players on 2026-12-25 (memory only): changed key and class, dropping a weapon and the other extracting with it, dying, leaving partway, stopping the server, no errors. Not tried on real DataStores, which need a published game: the list is in SPEC_ITEM_LEDGER §8 | T-044, T-058 | Every check in SPEC_ITEM_LEDGER §8 passes |
| T-060 | Party and PvP pass: every class with and against a second player (D-047) | Lead | done in Studio on 2026-12-25 with two players on one PC: the abilities of all five classes on a rival (not Bar the Door), all of them beside a teammate (none hurts or moves one, except the mace at half damage), shields, healing, Lifeline, Last Light, Intercede, guard, shared kill XP, XP after dying, looting a dead player, full fights. Not tested: Ambush from behind, War Cry's stamina for a teammate, Kindle's heavy form, talents between players, three or more players, real network delay, touch, how it feels | T-055, T-056, T-058 | Michael plays a raid with and against someone |
| T-061 | Necromancer, Paladin and Shadow Knight: 30 abilities, 78 talents, servants, starting gear, looks (D-048) | Lead | built, checks pass; not played yet. To try in Studio: every ability on monsters, servants following through doors and stairs, the two rows of class buttons in the stash. Then against and beside a second player. Their 43 sounds are stand-ins (SPEC_SOUND) | T-058, T-060 | Michael plays each class |
| T-056 | Rogue, Ranger, Mage and Cleric: starting kits, looks, class choice in the village (D-044) | Lead | built, waits for Michael's feel check. Tried on monsters in Studio on 2026-12-25, every starting ability seen working, plus picking the Rogue in the village and entering the dungeon. Not tested: a second player (Lifeline on a teammate, hiding from and hitting other players, Last Light saving someone), touch, how it sounds. Not built: abilities from level 5 up | T-051 | Michael likes how they feel |
| T-058 | Choosing abilities and talents: XP from raids, the build window in the village, 25 abilities and ultimates playable for the first time, 130 talents (D-045) | Lead | built. Checked solo in Studio on 2026-12-25: the window both ways, learning, swapping, taking and refunding a talent, no changes in a raid, all 25 abilities, about 23 talents, XP and the level-up after extracting. Not tested: anything used on a teammate, shared kill XP, touch, about 100 of the 130 talents in the game (rules only, in `Abilities.spec`), XP after dying, balance (tests used 900 health and fast ultimate charge). Open for Michael's view: Ward's dome now rises around the Mage, not where they look, so the Repelling Dome talent never throws an enemy towards them (our pick on 2026-12-25; one line in `AbilityService.release` puts it back) | T-056 | Michael likes building a class |
| T-059 | Saving progress: levels, abilities, talents, gear, gold, stash and keys (D-046) | Lead | built and tested on a stand-in, in CI. Not tried in Studio, nor on real DataStores, which need a published game: the list is in SPEC_ITEM_LEDGER §8 | T-044, T-058 | Every check in SPEC_ITEM_LEDGER §8 passes |
| T-062 | The closing darkness and a boss on each floor (D-049) | Lead | built, cloud checks pass; not run in Studio yet. What to try is in SPEC_RAID_AND_EXTRACTION §7. The bosses are enlarged, crowned versions of our vampire, troll and demon until they get models of their own | T-054, T-055 | Every check in SPEC_RAID_AND_EXTRACTION §7 passes and Michael likes how it feels |
| T-063 | Shrines, fallen teammates' souls, trapped and mimic chests (D-050) | Lead | built, rules tested in CI. Not tried in Studio: the list is in specs/SPEC_SHRINES_AND_CHESTS.md §4. Missing: sounds of their own | T-054, T-055 | Every check in §4 passes and Michael likes the gamble |
