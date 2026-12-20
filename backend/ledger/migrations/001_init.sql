-- Lewter item ledger schema v1. See docs/specs/SPEC_ITEM_LEDGER.md

CREATE TABLE IF NOT EXISTS raids (
    raid_id     uuid PRIMARY KEY,
    state       text NOT NULL CHECK (state IN ('running', 'closed', 'failed')),
    -- max number of new items this raid may mint, per rarity: {"0":40,"1":20,...}
    mint_budget jsonb NOT NULL,
    mint_used   jsonb NOT NULL DEFAULT '{}'::jsonb,
    flagged     boolean NOT NULL DEFAULT false,
    started_at  timestamptz NOT NULL DEFAULT now(),
    closed_at   timestamptz
);

CREATE TABLE IF NOT EXISTS raid_players (
    raid_id   uuid NOT NULL REFERENCES raids(raid_id),
    player_id uuid NOT NULL,
    PRIMARY KEY (raid_id, player_id)
);

CREATE TABLE IF NOT EXISTS items (
    item_id      uuid PRIMARY KEY,
    template_id  text NOT NULL,
    rarity       smallint NOT NULL CHECK (rarity BETWEEN 0 AND 5),
    affixes      jsonb NOT NULL DEFAULT '{}'::jsonb,
    quantity     int NOT NULL DEFAULT 1 CHECK (quantity > 0),
    owner_id     uuid,
    location     text NOT NULL CHECK (location IN ('stash', 'escrow', 'destroyed', 'quarantine')),
    location_ref text,
    version      bigint NOT NULL DEFAULT 1,
    minted_by    text NOT NULL,
    created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS items_owner_loc ON items (owner_id, location);
CREATE INDEX IF NOT EXISTS items_loc_ref ON items (location, location_ref);

CREATE TABLE IF NOT EXISTS item_events (
    event_id        bigserial PRIMARY KEY,
    item_id         uuid NOT NULL,
    kind            text NOT NULL,
    from_location   text,
    to_location     text,
    from_owner      uuid,
    to_owner        uuid,
    actor           text NOT NULL,
    idempotency_key text NOT NULL,
    at              timestamptz NOT NULL DEFAULT now(),
    UNIQUE (idempotency_key, item_id)
);
CREATE INDEX IF NOT EXISTS item_events_item ON item_events (item_id, event_id);

-- Stores the outcome of every state-changing request so retries are exactly-once.
CREATE TABLE IF NOT EXISTS requests (
    idempotency_key text PRIMARY KEY,
    kind            text NOT NULL,
    result          jsonb NOT NULL,
    at              timestamptz NOT NULL DEFAULT now()
);

-- One extraction per player per raid.
CREATE TABLE IF NOT EXISTS extractions (
    raid_id         uuid NOT NULL REFERENCES raids(raid_id),
    player_id       uuid NOT NULL,
    idempotency_key text NOT NULL,
    PRIMARY KEY (raid_id, player_id)
);

CREATE TABLE IF NOT EXISTS security_flags (
    flag_id  bigserial PRIMARY KEY,
    raid_id  uuid,
    reason   text NOT NULL,
    detail   jsonb,
    at       timestamptz NOT NULL DEFAULT now()
);
