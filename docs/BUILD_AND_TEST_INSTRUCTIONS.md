# Build and Test Instructions (Roblox)

Version 2.0 · 2026-12-24

## One-time setup (Windows laptop or desktop)
1. Install **Roblox Studio** and sign in.
2. Studio → Assistant → `…` → Manage MCP Servers → **Enable Studio as MCP server** (lets Claude Code drive Studio).
3. Install **Rokit** (toolchain manager), then in the repo folder run `rokit install` (installs Rojo, Lune, StyLua, Selene at the versions in `rokit.toml`).
4. Install the **Rojo plugin** in Studio (`rojo plugin install`).
5. Install **Go** only if you edit `/Data` (for the validator/generator).

## Daily loop
```
rojo serve                      # then click Connect in Studio's Rojo plugin; edits in src/ sync live
lune run tests/run              # pure-logic tests (loot, ledger fuzz, rng)
stylua src tests                # format
selene src                      # lint
rojo sourcemap default.project.json -o sourcemap.json
curl -fsSLo globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=globalTypes.d.luau --base-luaurc=.luaurc src/shared/Core   # type check
```
After changing any CSV in `/Data`:
```
cd tools/datacheck
go run . -data ../../Data -luau ../../src/shared/Data/Generated -report ../../docs/balance/LOOT_REPORT.md
go test ./...
```
CI fails if the generated Luau is stale or any data check fails.

## Playtesting multiplayer in Studio
Test tab → Clients and Servers → Local Server + 2–4 players → Start. Use Studio's network emulation (incoming replication lag) to test at 150 ms. Expected boot output (R0):
- Server: `[Lewter] server boot OK: 54 item templates; sample chest: ...`
- Each client: `[Lewter] client boot OK: 6 rarity tiers`

## Machines
| Machine | Status |
|---|---|
| Laptop LAPTOP-H9OMEVKT (Ryzen 3 7320U, integrated GPU, 5.7 GB usable RAM) | Runs Studio (3 GB minimum, 8 GB recommended). Fine for greybox; heavy maps may need the desktop |
| Desktop (partner account) | Optional, faster Studio work later |

## Test policy
- Every commit: CI runs data checks, format, lint and Lune tests.
- Every engine feature: an acceptance playtest recorded in TASK_TRACKER (clients, latency, result).
- A feature is complete only when its tests pass and it's on `main`.
