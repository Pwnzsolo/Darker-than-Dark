# Spec: Item Model, Ledger and Anti-Duplication

Version 0.1 · 2026-12-20 · Task T-011 · Owner: Lead · Implementer: Online worker
Depends on: D-002 (Nakama + PostgreSQL), TECHNICAL_ARCHITECTURE §3.1–3.2

---

## 1. Principles
1. **Every item is a row with a unique ID.** Stacks (gold, arrows, oil) are items with a quantity.
2. **Nothing is ever updated in place without a ledger entry.** The `item_events` table is append-only; current state is derivable from it.
3. **Exactly-once:** every state-changing request carries an idempotency key; a repeated key returns the original result and changes nothing.
4. **One owner at a time:** an item is in exactly one location: `stash`, `escrow`, `merchant`, `mail`, or `destroyed`.
5. The client never talks to the ledger for raid outcomes. Only signed raid servers do.
6. **Town exchanges are one step.** Merchants, the crafter and the smith change a profile only through `Profile.trade`: gold, items given up, new items and changed items all happen or none do (K-17).

## 2. Data model (PostgreSQL)
```sql
items (
  item_id        uuid primary key,        -- UUIDv7
  template_id    text not null,           -- e.g. 'wpn_arming_sword'
  rarity         smallint not null,
  affixes        jsonb not null,          -- rolled properties, immutable after mint
  quantity       int not null default 1,
  durability     int,
  owner_id       uuid,                    -- player account
  location       text not null,           -- stash|escrow|merchant|mail|destroyed
  location_ref   text,                    -- stash slot, raid_id, etc.
  version        bigint not null,         -- optimistic concurrency
  minted_by      text not null,           -- backend|raid:<raid_id>|craft|merchant
  created_at     timestamptz not null
);

item_events (
  event_id        bigserial primary key,
  item_id         uuid not null,
  kind            text not null,          -- mint|move|escrow|commit|destroy|split|merge|repair
  from_location   text, to_location text,
  actor           text not null,          -- player:<id> | raid:<id> | system
  idempotency_key text not null,
  payload         jsonb,
  at              timestamptz not null,
  unique (idempotency_key, item_id)
);

raids (
  raid_id uuid primary key, server_id text, state text,  -- allocated|running|closed|failed
  started_at timestamptz, closed_at timestamptz,
  mint_budget jsonb                                   -- max items/value this raid may mint
);
```

## 3. Raid flow
| Step | Call (server-to-server unless noted) | Transaction |
|---|---|---|
| 1 Queue | Client → `PrepareLoadout(item_ids)` | Verify ownership + not escrowed; set `location=escrow, location_ref=pending:<ticket>` |
| 2 Allocate | Matchmaker → `BindRaid(ticket, raid_id)` | Escrow now references raid_id |
| 3 Start | Raid server → `FetchLoadouts(raid_id)` | Returns signed item list per player |
| 4 In-raid | (none) | Raid server holds items in memory, logs transfers locally |
| 5 Mint | Raid server pre-generates UUIDv7 for world loot | Minted items are only *candidates* until committed |
| 6 Extract | Raid server → `CommitExtraction(raid_id, player_id, items[], key)` | Escrowed items in list → stash; new items validated against raid's `mint_budget` → inserted; escrowed items NOT in list → destroyed (lost/dropped) |
| 7 Death | Nothing persisted on death. At `CloseRaid`, all escrowed items of non-extracted players → destroyed | |
| 8 Crash | Raid heartbeat lost > 120 s → raid `failed` → escrow returned to stash, no new items (D-007) | |

Items carried out of the raid that originally belonged to **another** player (looted from a body) transfer ownership at commit: their escrow row moves to the extractor's stash. One item ID can be committed once; a second commit with the same item ID from any raid is rejected.

## 4. Anti-duplication rules
- `CommitExtraction` runs in a single serializable transaction; row versions checked.
- An item_id may appear in **at most one** commit per raid; duplicate → whole commit rejected and raid flagged.
- New items must carry IDs the raid server pre-registered and must fit the raid's mint budget (count and value by rarity). Exceeding it → items quarantined for review, not granted.
- Raid servers authenticate with short-lived signed tokens issued at allocation; a raid can only commit for its own players.
- Stash operations (move, split, merge, sell) are client requests but validated and executed on the backend with idempotency keys.

## 5. Tests (all run in the cloud container via Docker)
| # | Test | Pass condition |
|---|---|---|
| L1 | Replay the same CommitExtraction 100× concurrently | Exactly one applies; 99 return identical result |
| L2 | Two raids commit the same item_id | Second rejected, alert raised |
| L3 | Raid crashes mid-match | Loadouts return; no new items |
| L4 | Mint over budget | Excess quarantined |
| L5 | Fuzz: 10,000 simulated raids, random loot, deaths, trades, crashes, retries, network drops | Zero duplicated item IDs; conservation check: every item ever minted is in exactly one location; ledger replay equals current state |
| L6 | Forged raid token | Rejected |

## 6. Saved profile (Roblox, `Core/Profile.luau`)
- **Contents:** items, stash places, overflow, gold, level and XP per class, the last class and one loadout per class, lineage and looks, today's purchases, quests (version 4), a trade being signed (version 4), owned cosmetics, and settings with their keybinds. Limits are in `Data/Profile/rules.csv`.
- **Stash:** a grid with the same rules as the raid bag. Items in a raid keep their place, so they always fit when a crashed raid gives them back. Loot that doesn't fit goes to the overflow, which must be empty before the next raid.
- **After a raid:** `Core/Carry` works out one result per player and applies it with `Profile.applyRaidResult`. How it is saved is in §7. (`RaidLedger.extract` and its giver-first order are kept with their tests, but the game doesn't use them: D-046.)
- **No duplication:** items are gained only while the profile is still in that raid, and lost only while still marked for it. A repeated or late result is refused or changes nothing.
- **One raid at a time:** an item left behind stays marked for its raid until that raid closes or crashes. `RaidLedger.escrow` refuses it for another raid (`item_in_raid`) and marks nothing, because someone may still loot it. The rest of the player's gear can be queued.
- **Stacks:** splitting a stack (part of it onto the belt) gives the new part its own id and the same owner. When units go from one player's stack to another's, they are claimed as whole items are (§7), so a crash can lose units but never copy them.
- **Loadouts** (version 3) point at stash items by id: what is worn, on the belt and on the keyring, plus abilities, talents and the ultimate. Belt and keyring contents stay in the stash. `HubModel.save` writes them and `HubModel.open` restores them, leaving out items that are gone or in a raid and picks the level doesn't allow. Since a loadout only points at items, a stale one can never copy or bring back anything.
- **Versions:** when the shape changes, raise `Profile.VERSION`, add a migration step, and add a saved example of the old version to the tests.

## 7. Saving (D-046: `Core/Saves`, `SaveRecord`, `RaidClaims`, `Services/SaveService`)
Two DataStores. Every change is one `UpdateAsync`, and running it twice does no harm.

| Store, key | Holds |
|---|---|
| `Players`, `player_<userId>` | `format`, `profile` (§6), `aside` (what this version can't use), `lock` (which visit has it, and when it last saved), `last`, `savedAt` |
| `Raids`, `raid_<raidId>` | Only when needed. `left`: units that may still go back to the owner. `back`: given back to the owner. Removed once everyone is settled |

| Moment | What happens |
|---|---|
| Join | Take the lock, migrate, take back what a dead raid still has, `Profile.repair`. While another server has the lock: wait. Silent for `lock_stale_s` (150 s): take over |
| In the village | Saved every `autosave_s` (60 s), which also renews the lock |
| Into a raid | Save with the items marked, and wait for it. No save, no raid |
| Death, extraction | Save at once |
| Carrying out another player's item | Claim it in the raid's record first, unless the owner's save shows it gone. Four tries; without an answer it is lost |
| Leaving mid-raid | As death, after `leave_wait_s` (5 s) to see if the server itself is closing |
| Server closes | Everyone in a raid gets their own things back; all are saved and let go within 27 s (Roblox allows 30) |
| Crash | Nothing to do: the save still has the marks, so the next join gives things back |
| Lock lost | The old server can't write any more and sends the player away |

**Trades between players** (D-054: `Core/Trade`, `Saves.deal`, `Services/TradeService`). A third store, `Deals`, key `deal_<id>`, holds `how`: `done` or `off`.

| Step | What is saved | If everything breaks right after |
|---|---|---|
| 1 | Both saves get their half of the deal: what they give, get and pay. Nothing has moved | No record: the next one to join calls it off, and it can't happen any more |
| 2 | The record says `done`. This one write is the trade | Both saves find `done` when they are opened next, and carry out their half |
| 3 | Both saves without the deal, with the new things. Then the record goes | The same |

The record is decided once and never changes, so the two saves can't disagree. While a deal is in a profile, `Profile.trade`, `Profile.split` and `Carry.enter` refuse. If the store stops answering at step 2, both players are sent away with the deal in their saves. A record stays behind when a player was gone before step 3; it is a few bytes and harmless.

**Separate raid servers later:** save with the marks, let go, teleport; the raid server calls `Saves.open` with its raid id and the marks stay. A player who never arrives gets everything back in the village. Still to build: the teleport itself, and packing the inventory from a marked profile on the other side.

**Tests for trades** (`tests/specs/Trade.spec`): 800 random stories of trades with crashes, failing requests and players leaving halfway. Every item, unit and gold coin is still there exactly once.

**Tests** (`tests/specs/Saves.spec`, on `tests/FakeStore`): each row above, and 600 random stories with three players on two servers, crashes, closing servers, servers cut off, and requests that fail or arrive without an answer.

## 8. To check once the game is published
These can't be tried on an unpublished place. Use a private test with two accounts.
1. Play, leave, come back: level, talents, gold, stash, worn gear and keys are there. Look at the server log for "progress is saved".
2. Leave during a raid: the gear is gone. Do the same as the last player on the server.
3. **Shut the servers down from the dashboard during a raid:** everyone gets their own gear back. This is the one we can't be sure of: it depends on Roblox telling the server why it closes within 5 s of the players leaving.
4. One player drops a sword, the other walks out with it, then shut down: only the second has it.
5. Join from a second device while playing: the first is disconnected and the newest progress is loaded.
6. Watch the DataStore dashboard for errors and request use during a full raid.
7. Players can ask Roblox to have their data erased. Saves carry the user id so Roblox can tell us which key; the owner of the game has to act on those messages.

8. **Before switching trading on** (`Config.Trading`): trade between two accounts, both leave and come back, and each has what was agreed. Then shut the server down in the middle of a trade and check again.

## 9. Open questions
- Item ID minting inside raids vs requesting ranges from backend: pre-registration chosen for M2; revisit if allocation latency hurts.
