# Technical Architecture

Version 0.1 · 2026-12-20 · Owner: Lead Architect (Claude)
Status: **Proposed**. The engine choice and backend approach are awaiting Creative Director approval (see DECISION_LOG D-001 to D-004).

---

## 1. Engine and stack recommendation

### Recommended: Unreal Engine 5.9, C++ first, Gameplay Ability System

| Layer | Choice | Why |
|---|---|---|
| Engine | **Unreal Engine 5.9** (latest stable, released Dec 2026) | Best-in-class lighting (Lumen, MegaLights, Lumen Lite for lower-end PCs), volumetric fog, Nanite geometry. Mature dedicated-server model with built-in replication, client prediction for movement, and server-authoritative gameplay. Most extraction games in this genre ship on Unreal. |
| Gameplay language | **C++** for all systems; Blueprints only for content wiring and tuning | C++ is plain text: AI agents can read, diff, review and test it. Blueprints are binary `.uasset` files that agents cannot reliably edit or merge. |
| Abilities, attributes, damage | **Gameplay Ability System (GAS)** | Production-proven, built-in prediction keys, attribute sets, gameplay effects and tags. Fits four classes with many abilities, buffs and status effects. |
| Movement | **CharacterMovementComponent** (stable) | Mover 2.0 and the Network Prediction plugin are still not production-ready. Revisit at Phase 6. |
| Replication | **Default replication + push model + Replication Graph** | Iris is still labeled *Experimental* in 5.9 docs. We keep our code Iris-friendly (push model, no per-tick dirty checks) so migration later is cheap. |
| Data | Data Assets + Data Tables, authored from **CSV/JSON in the repo** | Lets agents generate and balance items, loot tables and enemies as text, then import. |
| Editor automation | **Unreal MCP plugin** (experimental, in 5.9) + Python editor scripting + Commandlets | Lets a Claude Code session on your PC drive the editor: spawn actors, build levels, run automation tests. Local-only, no auth; never expose to network. |
| Tests | UE Automation framework (Functional Tests, Gauntlet for multi-client), GoogleTest for pure C++ libs, Go tests for backend | Every system ships with tests; multiplayer tests run a dedicated server + N headless clients. |
| Dedicated server | UE Linux server build, packaged as a container | Linux servers are cheapest to host; same image runs locally in Docker and in the cloud. |
| Backend (accounts, stash, matchmaking, parties) | **Nakama** (open source, Go, self-hostable) + PostgreSQL, with our own Go modules for the inventory ledger | Free to self-host, built-in auth (incl. Steam), parties, matchmaker, storage. Our ledger code runs and is tested in the cloud container without the engine. Alternative: Epic Online Services only (free but no authoritative item store). |
| Platform services | Steamworks (store, auth, Steam networking sockets optional), **EOS** for Easy Anti-Cheat and voice (both free) | Proximity voice is a core feature of the genre. |
| Server hosting | **Edgegap** (on-demand, per-minute) for playtests; reassess GameLift / bare-metal fleet before launch | Edgegap: about $0.069 per vCPU-hour on demand, free trial. No commitment. |
| Source control | **Git + Git LFS with file locking**, on a private GitHub repo | Agents work natively with Git and GitHub. Perforce (free to 5 users) is the fallback if LFS becomes painful. |
| CI | GitHub Actions for backend + docs + C++ lint; engine builds run on your PC (self-hosted runner later) | Cloud runners cannot build UE affordably. |

### Alternatives evaluated

| Option | Verdict |
|---|---|
| **Unity 6** (Netcode for GameObjects / Entities, HDRP) | Viable, but lower out-of-the-box visual fidelity for dark, foggy interiors; HDRP's future is uncertain; fewer genre references. Not recommended. |
| **Godot 4** | Excellent for small games, open source, but 3D lighting, large-level streaming and dedicated-server tooling fall short of the fidelity target. Not recommended. |
| **Custom engine** | Years of work before gameplay. Rejected. |
| **Iris replication now** | Experimental. Defer to Phase 6. |
| **PlayFab / AccelByte / Pragma backends** | Faster setup but recurring costs and vendor lock-in for the most security-critical system (items). Keep as fallback. |

### Licensing and cost of the engine
- UE is free to use; **5% royalty only on lifetime gross revenue above $1M per product** (3.5% with Epic's Launch Everywhere program).
- The UE 5.9 EULA (effective Dec 10, 2026) also lets companies under $10M revenue use the editor without seat fees.
- Sources: [UE 5.9 EULA summary](https://www.gamingonlinux.com/2026/12/epic-games-get-more-generous-with-the-new-unreal-engine-5-9-eula/page=1/), [UE royalties](https://pcgamer.com/unreal-engine-games-no-longer-owe-royalties-on-their-first-dollar1m-in-revenue).

---

## 2. Where work can physically run (the key constraint)

| Environment | What it can do | What it cannot do |
|---|---|---|
| **Cloud containers** (where Claude threads run): Linux, 4 cores, 15 GB RAM, no GPU, Docker, gcc/clang, Python, Node | Docs, design data, backend services (Nakama + Go ledger) with full tests in Docker, pure C++ libraries with unit tests, code review, research | Run or build the Unreal Editor, render, playtest |
| **Your PC** (via Remote Control session or folder access) | Build UE project, run editor and Unreal MCP, run dedicated server + several clients locally, automation tests, packaging | Run while your PC is off |

**Consequence:** All engine work is serialized through one Claude Code session on your PC at a time. Cloud threads write C++ and data in Git branches; the PC session builds, tests and merges. This is the single biggest throughput limiter, and it is why the project must be text-first (C++, CSV, JSON) rather than Blueprint-first.

---

## 3. Game architecture (runtime)

```
 ┌──────────────── Client (UE, Windows) ────────────────┐
 │ Input → predicted movement + predicted ability start │
 │ Presentation: anims, VFX, audio, UI (no authority)   │
 └───────────────▲─────────────────────────┬────────────┘
                 │ replicated state         │ RPCs (intent only)
 ┌───────────────┴─────────────────────────▼────────────┐
 │ Raid Server (UE dedicated, Linux, 30 Hz tick)         │
 │ - GAS: all damage, effects, cooldowns authoritative  │
 │ - Hit validation w/ lag compensation (rewind ≤200ms) │
 │ - AI (StateTree + EQS), loot rolls, containers       │
 │ - Raid inventory (in-memory, authoritative)          │
 │ - Murk/extraction state machine                      │
 └───────────────▲─────────────────────────┬────────────┘
                 │ server-to-server, signed │
 ┌───────────────┴─────────────────────────▼────────────┐
 │ Backend (Nakama + Go modules + PostgreSQL)            │
 │ - Accounts (Steam auth), profiles, progression       │
 │ - Stash & ITEM LEDGER (append-only, item UIDs)       │
 │ - Parties, matchmaker, raid allocation (Edgegap API) │
 │ - Raid escrow: lock loadout → commit result          │
 └──────────────────────────────────────────────────────┘
```

### 3.1 Authority rules (non-negotiable)
1. The client sends **intent** (move, press attack, use item, request loot). It never sends results (damage, item moved, extracted).
2. The raid server owns all combat outcomes, inventories inside the raid, container contents, extraction and death.
3. The backend owns all persistent items. The raid server can only **commit a raid result** for players whose loadout it was given, once, with an idempotency key.
4. Every item instance has a globally unique ID (UUIDv7) minted only by the backend or by the raid server under a backend-issued range. Duplicate UID = rejected + flagged.

### 3.2 Raid item lifecycle (anti-duplication)
1. **Queue:** player's chosen loadout is moved from `stash` to `escrow(raid_id)` in one DB transaction.
2. **Raid start:** backend sends escrowed items to the allocated raid server, signed.
3. **In raid:** items move freely between players/containers; server logs every transfer.
4. **Extract:** raid server sends `CommitExtraction(raid_id, player_id, item_list, idempotency_key)`. Backend moves items to stash, mints new UIDs' ownership, closes escrow.
5. **Death:** items stay in the raid world (lootable body). At raid end, unclaimed items are destroyed.
6. **Server crash / disconnect:** escrow times out → policy decision (D-007, proposed: loadout returned, nothing new gained).

### 3.3 Combat networking
- Movement: CMC client prediction + server correction.
- Melee: client predicts swing start; server runs the swing trace on its own timeline, rewinding target hitboxes to the attacker's view time (capped at 200 ms). Directional melee needs this or it feels unfair.
- Projectiles: server-spawned, client-side cosmetic proxy; server validates.
- Spells: GAS abilities with prediction keys; cast bars replicated.
- Camera: shared camera rig with 1P and over-the-shoulder 3P modes; true-first-person body (one skeleton for both views). Server relevancy for enemy players uses the character's eye line of sight (anti-peek + anti-ESP).
- Target: 18 players (6 trios) + up to ~80 active AI per raid at 30 Hz on 2 vCPU. Must be measured in Phase 3.

### 3.4 Code organization (UE project)
```
Source/
  LewterCore/        types, tags, logging, item model (no engine deps where possible)
  LewterGameplay/    GAS, classes, abilities, combat, inventory, loot
  LewterAI/          enemy behaviours (StateTree), perception, encounters
  LewterWorld/       Murk, extraction, containers, doors, traps, level modules
  LewterOnline/      backend client, sessions, parties, server-to-server
  LewterUI/          CommonUI widgets (controller-ready from day 1)
  LewterTests/       automation + functional tests
```
- Input via **Enhanced Input** with abstract actions (controller support later is config, not code).
- UI via **CommonUI** (built for gamepad navigation).

### 3.5 Performance budgets (initial)
| Target | Budget |
|---|---|
| Min spec PC | 60 fps @1080p Medium (Lumen Lite / baked fallback) |
| Recommended | 60 fps @1440p High (Lumen + MegaLights) |
| Server | ≤ 2 vCPU, ≤ 4 GB RAM per 18-player raid |
| Bandwidth | ≤ 32 KB/s down per client average |

---

## 4. Development standards
- Unreal C++ coding standard; `clang-format` config in repo.
- Every gameplay system: design note → code → automation test → review by lead → merge.
- Gameplay values never hard-coded: Data Tables / curve tables from `/Data/*.csv`.
- Branch per task, PR per task, lead review before merge. `.uasset` files require an LFS lock before edit.
- No experimental engine feature in shipping code paths without a Decision Log entry.
