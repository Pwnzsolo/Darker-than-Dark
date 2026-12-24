# Research spike: hiding unseen players from cheaters (anti-ESP)

Version 0.1 · 2026-12-24 · Task: R1 research spike · Risk: R-08

## Problem
In a game about darkness and sound, an ESP/wallhack cheat (seeing players through walls) is the most damaging cheat. Roblox sends every character's position to every client that has that area streamed in. There is **no API to stop one specific player's client from receiving another player's character** (only a feature request). Server authority stops speed, teleport and damage cheats, but it does not stop a client from *knowing* where others are.

## What Roblox offers today
| Tool | What it does | Useful? |
|---|---|---|
| `StreamingTargetRadius` + `StreamOutBehavior = Opportunistic` | Content beyond the target radius may be removed from the client even without memory pressure | **Partly.** Limits ESP range, but stream-out is not guaranteed: the engine may keep instances it already loaded. Set in Studio, not scriptable, so clients can't change it |
| `StreamingMinRadius` | Area always kept on the client | Keep it small (the default is 64 studs, about 18 m) |
| `Model.ModelStreamingMode = PersistentPerPlayer` + `AddPersistentPlayer` | Forces a model to stay on chosen clients | Not useful: it can only *add* visibility, never remove it |
| `Player.ReplicationFocus` | Moves where streaming is centred | Not useful against ESP |

Sources: [Instance streaming docs](https://create.roblox.com/docs/workspace/streaming), [Server authority docs](https://create.roblox.com/docs/projects/server-authority).

## Options considered
1. **Short streaming radius (do now).** In the Raid place set StreamingTargetRadius to about 160 studs (≈ 45 m) and StreamOutBehavior to Opportunistic. In twisting Abbey corridors that's roughly one or two rooms, so ESP loses its long-range advantage most of the time. Cost: distant scenery must use low-detail stand-ins, which the darkness hides anyway.
2. **Server-gated sound (do now).** Don't put footstep or voice `Sound` objects on characters, because those replicate to everyone. The server already computes who can hear what (`Noise` service). Send audio cues only to players inside the hearing radius through a RemoteEvent, and play them on the client at that position. Then a cheat can't "hear" across the map.
3. **No information in shared state.** Never write hidden information (Unlit invisibility, enemy health, loot contents, the Gloamstalker's position while stealthed) into replicated attributes. Loot is already server-only and shown only to the player who opens a chest.
4. **Decoy or proxy characters (rejected for now).** Keep real characters away from clients and show server-moved stand-ins only to players with line of sight. This needs per-player replication, which Roblox doesn't have. Every workaround we found either still replicates the real data or breaks Server Authority prediction.
5. **Detection (R5).** Server-side "impossible knowledge" signals, such as repeatedly tracking a hidden player through walls, pre-aiming around corners, or always taking the path toward enemies in the dark. Flag accounts for review rather than auto-banning. Add player reports with a short server-side position replay.

## Recommendation
Do options 1, 2 and 3 in R1–R2. They're cheap and remove most of the advantage. Plan option 5 for launch prep. Track the Roblox feature request for per-player replication and revisit option 4 if it ships. **Residual risk stays High** until then; that's documented in RISK_REGISTER R-08.

## Follow-up tasks
- Set the streaming properties in the Raid place, and measure how far other characters stay visible in a 4-player playtest.
- Move footstep audio to server-gated cues (Noise service → per-player RemoteEvent).
- Add a lint rule or review checklist item: no hidden information in replicated attributes.
