# Archived Unreal-era backend

Go item ledger, online service and Nakama module built for the Unreal plan. Superseded by Roblox (D-021); its rules now live in `src/shared/Core/RaidLedger.luau`. Kept for reference; not built in CI.

# Backend

Server-side services for Lewter. Nothing here depends on Unreal, so it is built and tested in CI and in any Linux container.

## `ledger/`: item ledger (spec: `docs/specs/SPEC_ITEM_LEDGER.md`)
The authoritative store for every persistent item. Go + PostgreSQL.

- Every item has a unique ID and is in exactly one location (`stash`, `escrow`, `destroyed`, `quarantine`).
- Every change appends to `item_events`; `Audit()` replays the log and checks it against current state.
- Every state-changing call takes an idempotency key and is applied at most once, even under concurrent retries.
- Raid flow: `CreateRaid` → `EscrowLoadout` → `CommitExtraction` (once per player) → `CloseRaid` (dead players' gear destroyed) or `FailRaid` (crash: loadouts returned, nothing gained, D-007).
- Raid servers authenticate with HMAC raid tokens (`SignRaidToken` / `VerifyRaidToken`).

### Run the tests
Needs a PostgreSQL 14+ you can create schemas in.
```
export LEDGER_TEST_DSN="postgres://postgres:postgres@localhost:5432/postgres?sslmode=disable"
go test ./... -race
LEDGER_FUZZ_RAIDS=10000 go test ./ledger -run L5 -v -timeout 20m   # acceptance run
```

| Test | Checks |
|---|---|
| L1 | Same commit sent 100× concurrently applies exactly once |
| L2 | An item can't leave a raid twice; re-minting an existing ID is rejected; security flags recorded |
| L3 | Crashed raid returns loadouts, blocks further commits |
| L4 | Minting over the raid's budget is quarantined, not granted |
| L5 | Fuzz: thousands of raids with looting, deaths, cheats, retries, crashes; zero duplicate IDs, nothing left in escrow, ledger replay matches state |
| L6 | Forged, expired or wrong-secret raid tokens are rejected |

### Not yet built
HTTP/RPC layer and Nakama integration (accounts, parties, matchmaking), stash moves/splits/trading, crafting.
