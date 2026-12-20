# Task Tracker

Status: `todo` · `doing` · `review` · `done` · `blocked`

## M0 · Foundation

| ID | Task | Owner | Status | Depends on | Acceptance criteria |
|---|---|---|---|---|---|
| T-001 | Assess environment and agents | Lead | done | | AGENT_DIRECTORY.md v0.1 |
| T-002 | Engine/stack research and recommendation | Lead | done | | TECHNICAL_ARCHITECTURE.md v0.1 |
| T-003 | Core document set v0.1 | Lead | done | | 10 docs + executive report in project files |
| T-004 | Creative Director approvals D-001…D-010 (camera, title, setting, business model, identity done) | Michael | done | T-003 | Decisions marked Accepted |
| T-005 | Inspect PC: OS, GPU, RAM, disk, UE install (laptop done: not viable; desktop pending) | Lead via PC | doing | PC online | Specs recorded in BUILD_AND_TEST_INSTRUCTIONS.md |
| T-006 | Create private GitHub repo with LFS + `.gitattributes` for UE (using existing Pwnzsolo/Darker-than-Dark) | Lead | review | T-004 (D-003) | Repo exists, docs moved to `/docs` |
| T-007 | Install toolchain on PC (UE 5.9, Visual Studio, Claude Code, Unreal MCP) | Michael + PC session | todo | T-005 | Editor opens; MCP responds locally |
| T-008 | Empty C++ project with module layout | PC session | todo | T-006, T-007 | Builds editor, Win64 client, Linux server |
| T-009 | Backend skeleton: Nakama + Postgres in Docker, Go module, CI (ledger, online service, Nakama module with end-to-end matchmaking test, all in CI; Docker compose pending for the desktop) | Lead | done | T-006 | `docker compose up` + tests green in CI |
| T-010 | Melee combat design spec (M1) → specs/SPEC_M1_MELEE_COMBAT.md | Lead | review | T-004 (D-006) | Spec reviewed by Michael |
| T-011 | Item instance + ledger design spec → specs/SPEC_ITEM_LEDGER.md; implemented in backend/ledger, tests L1–L6 pass (L5 at 10,000 raids: 0 dupes) | Lead | review | | Spec with anti-dupe test plan |
| T-012 | Copy docs to C:\Users\Pwnso\OneDrive\Desktop\KnightShyft Studios\Darker than Dark | Lead | blocked | PC online | All docs present in folder |
| T-013 | Game data v0.1: items, rarities, affixes, loot tables, enemies, attacks (`/Data`) + validator, loot-curve tests and balance report (`docs/balance/LOOT_REPORT.md`) | Lead | done | | CI validates data; curve targets pass |
| T-014 | Class kits v0.1: 4 classes, 24 abilities, 32 perks (`Data/Classes`) + equip rules, validator and spec (`docs/specs/SPEC_CLASSES.md`) | Lead | done | | CI validates budgets, signatures, equip rules, starter kits |
| T-015 | Raid timeline, Murk and extraction rules (`Data/Raid`, `SPEC_RAID_AND_EXTRACTION.md`) + validator | Lead | done | | CI validates warnings and ordering |
| T-016 | Sunken Abbey map layout spec (`SPEC_MAP_SUNKEN_ABBEY.md`) | Lead | review | | Michael review; greybox in M2 |
| T-017 | Abbey enemy behaviour spec (`SPEC_ENEMIES_ABBEY.md`) | Lead | review | | Michael review |
