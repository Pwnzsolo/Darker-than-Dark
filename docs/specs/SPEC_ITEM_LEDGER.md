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
- **Contents:** items, stash places, overflow, gold, level and XP per class, the last class and one loadout per class, lineage and looks, today's purchases and contracts, owned cosmetics, and settings with their keybinds. Limits are in `Data/Profile/rules.csv`.
- **Stash:** a grid with the same rules as the raid bag. Items in a raid keep their place, so they always fit when a crashed raid gives them back. Loot that doesn't fit goes to the overflow, which must be empty before the next raid.
- **After a raid:** the server turns each ledger call into one result per player with `Profile.raidResult`, and applies it to the saved profile with `Profile.applyRaidResult`. Save givers first and stop at the first refusal.
- **No duplication:** items are gained only while the profile is still in that raid, and lost only while still marked for it. A repeated or late result is refused or changes nothing.
- **One raid at a time:** an item left behind stays marked for its raid until that raid closes or crashes. `RaidLedger.escrow` refuses it for another raid (`item_in_raid`) and marks nothing, because someone may still loot it. The rest of the player's gear can be queued.
- **Stacks:** splitting a stack (part of it onto the belt) gives the new part its own id and the same owner. When units go from one player's stack to another's, that player is saved first, as with whole items, so a crash can lose units but never copy them.
- **Loadouts** (version 3) point at stash items by id: what is worn, on the belt and on the keyring, plus abilities, talents and the ultimate. Belt and keyring contents stay in the stash. `HubModel.save` writes them and `HubModel.open` restores them, leaving out items that are gone or in a raid and picks the level doesn't allow. Since a loadout only points at items, a stale one can never copy or bring back anything.
- **Versions:** when the shape changes, raise `Profile.VERSION`, add a migration step, and add a saved example of the old version to the tests.

## 7. Open questions
- Trading between players at the Lanternhold: direct trade with both-confirm window is planned; it uses the same move + idempotency path.
- Item ID minting inside raids vs requesting ranges from backend: pre-registration chosen for M2; revisit if allocation latency hurts.
