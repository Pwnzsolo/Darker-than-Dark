# Technical Architecture (Roblox)

Version 2.0 · 2026-12-24 · Owner: Lead · Platform decision: D-021 (Roblox, free to play)
Previous Unreal architecture: `archive/unreal-docs/TECHNICAL_ARCHITECTURE.md`.

## 1. Stack
| Layer | Choice |
|---|---|
| Engine / platform | Roblox (Studio for editing, Roblox servers for hosting) |
| Language | Luau, `--!strict` everywhere except generated data |
| Source of truth | This Git repo. **Rojo** syncs `src/` into Studio; Studio is never the only copy of code |
| Tool versions | `rokit.toml`: Rojo, Lune, StyLua, Selene |
| Game data | `Data/*.csv` → `tools/datacheck` validates and generates `src/shared/Data/Generated/*.luau` (never edited by hand) |
| Player data | DataStores through our own `Core/Saves`: one server at a time holds a player's save (D-046, SPEC_ITEM_LEDGER §7) |
| Movement & physics | Server Authority (`Workspace.AuthorityMode = Server`, prediction + rollback), Input Action System, StreamingEnabled |
| Combat | Server-decided inside `RunService:BindToSimulation`; predicted state in attributes, not Luau locals |
| Matchmaking | MemoryStore queues in the Lanternhold place → `TeleportService:ReserveServer` raid servers (R2) |
| Tests | Pure modules: Lune (`lune run tests/run`) in CI. Engine behaviour: Studio playtests driven through the Studio MCP server. Later: Open Cloud Luau Execution in CI |
| AI workflow | Claude Code on Michael's laptop (Remote Control) ↔ Studio's built-in MCP server; cloud threads write code in Git branches |

## 2. Places (one experience)
```
 Lanternhold (hub place)                       Raid place: Sunken Abbey (reserved servers)
 ├ stash, merchants, crafting                  ├ 18 players (6 trios), ~40 active monsters
 ├ class & loadout selection                   ├ server-authoritative movement + combat
 ├ parties, queue (MemoryStore)   ─teleport→   ├ raid inventory in server memory (item uids)
 └ profile recovery after crashes ←teleport─   └ extraction writes profiles (RaidLedger rules)
```
R1 uses a single unpublished place containing just the raid.

## 3. Code layout
```
src/
  shared/            ReplicatedStorage.Shared (client + server)
    Core/            pure logic, no Roblox services: Rng, Loot, RaidLedger, (Damage, Stats ...)
    Data/Generated/  generated from /Data CSVs
  server/            ServerScriptService.Server: services (Raid, Combat, AI, Loot, Extraction)
  client/            StarterPlayerScripts.Client: input, camera, HUD, presentation only
tests/               Lune tests for src/shared/Core
tools/datacheck/     Go: CSV validation, loot simulation, Luau generation
```
**Rule:** anything that can be pure goes in `Core/` and gets Lune tests. Services are thin wrappers that pass Roblox objects into Core.

## 4. Authority rules (unchanged from the Unreal plan)
1. Clients send intent (input actions, "use", "loot this"), never results.
2. The server decides damage, inventory, containers, extraction and death.
3. Persistent items have unique ids; profiles are session-locked; an item that changes hands in a raid is claimed in that raid's record before the new owner is saved (lose, never duplicate). See `src/shared/Core/Saves.luau` and `RaidClaims.luau`.
4. Monetization never touches gameplay state (D-010 rule).

## 5. Known platform limits and how we handle them
| Limit | Handling |
|---|---|
| No per-player replication filter: every client receives every character it streams in, so ESP cheats can see hidden players | R1 research spike: server-managed proxy characters sent only to observers with line of sight. Fallback: streaming radius, server-gated audio, reporting |
| Server Authority: PvP contact always mispredicts; 8 animation tracks per Animator; RemoteEvents have ~40–50 ms ordering variance vs property updates | Combat decided on the server inside the simulation; hits confirmed by server state, not remote ordering |
| Shared, limited server CPU | 18 players, ~40 active AI with sleep beyond 60 studs-equivalent range, profiling in R2 |
| DataStore and MemoryStore quotas scale with players | Save on entering, leaving or dying in a raid, and once a minute; queues sharded if needed |
| Assets uploaded by a personal account may not work after moving the game to a group | No uploads until the KnightShyft Studios group exists (D-023) |

## 6. Units
1 stud ≈ 0.28 m (Roblox default character ≈ 5 studs tall). Design specs in metres convert at **1 m = 3.5 studs**; walk speed 3.0 m/s ≈ 10.5 studs/s, sprint 4.5 m/s ≈ 16 studs/s (Roblox default walk is 16 studs/s, so our pace is deliberately slower and tenser).
