# Lewter Nakama module

Wraps `backend/online` as a [Nakama](https://heroiclabs.com/nakama/) runtime module (Go plugin). Nakama provides accounts (device, Steam, etc.), parties, the matchmaker, realtime sockets and notifications. The item ledger stays our own code.

## RPCs
| RPC | Caller | Payload → Result |
|---|---|---|
| `stash_get` | player session | `{}` → `{items:[...]}` (grants the starter kit on first call) |
| `loadout_set` | player session | `{items:[item_id...], class}` → `{ok}`; rejected if any item isn't in your stash |
| `raid_fetch_loadouts` | raid server (`http_key`) | `{raid_token}` → `{player_id: [items]}` |
| `raid_verify_join` | raid server | `{raid_token, join_ticket}` → `{player_id}` |
| `raid_commit` | raid server | `{raid_token, player_id, carried:[ids], minted:[items], idempotency_key}` → `{stashed, minted, quarantined}` |
| `raid_end` | raid server | `{raid_token, failed}` → `{items}` (destroyed, or returned if failed) |
| `dev_raid_token` | dev only (`DEV_MODE=1`) | `{raid_id}` → `{raid_token}` |

Matchmaking: clients join Nakama's matchmaker over the socket (optionally as a party). When a match forms, the module creates the raid, escrows loadouts, allocates a server and sends each player a `raid_assigned` notification (code 100) with `server_address` and `join_ticket`.

Player sessions can never call raid-server RPCs; raid tokens are HMAC-signed and bound to one raid.

## Run locally
```
PG=postgres:postgres@localhost:5432 backend/nakama/dev/run-local.sh
```
Then, in another terminal, the end-to-end test (3 players: stash → loadout → matchmaking → raid → extraction with looted gear → close):
```
cd backend/nakama
NAKAMA_URL=http://127.0.0.1:7350 NAKAMA_SERVER_KEY=dev-server-key NAKAMA_HTTP_KEY=dev-http-key go test -run Integration -v
```

## Upgrading Nakama
Go plugins must be built with the same Go toolchain and the same versions of every shared dependency as the Nakama binary. When bumping `NAKAMA_VERSION` in `dev/run-local.sh`: update `nakama-common` and the `go` line in `go.mod` to match Nakama's `go.mod`, then pin every module both use to Nakama's version (`go list -m all` in both and compare). For production, build with Heroic Labs' `nakama-pluginbuilder` image of the same version.

## Not yet built
Edgegap allocator (production servers), raid heartbeat timeout → `FailRaid`, party size limits per queue, Steam auth configuration.
