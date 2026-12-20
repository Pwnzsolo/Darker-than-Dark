// Package ledger is the authoritative store for every persistent item in Lewter.
//
// Rules (see docs/specs/SPEC_ITEM_LEDGER.md):
//   - every item is a row with a unique ID and is in exactly one location;
//   - every change writes an append-only item_events row;
//   - every state-changing request carries an idempotency key and is applied at most once;
//   - only raid servers commit raid outcomes, once per player per raid.
package ledger

import (
	"context"
	"embed"
	"encoding/json"
	"errors"
	"fmt"
	"math/rand"
	"sort"
	"strconv"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

//go:embed migrations/*.sql
var migrations embed.FS

var (
	ErrNotOwned         = errors.New("ledger: item not owned by player or not in stash")
	ErrRaidNotRunning   = errors.New("ledger: raid is not running")
	ErrNotInRaid        = errors.New("ledger: player is not part of this raid")
	ErrAlreadyExtracted = errors.New("ledger: player already extracted from this raid")
	ErrItemNotInRaid    = errors.New("ledger: carried item is not escrowed in this raid")
	ErrDuplicateItem    = errors.New("ledger: duplicate item id")
	ErrBadRequest       = errors.New("ledger: invalid request")

	// errRace means a concurrent request with the same idempotency key won; retrying replays its result.
	errRace = errors.New("ledger: concurrent duplicate request")
)

// Locations.
const (
	LocStash      = "stash"
	LocEscrow     = "escrow"
	LocDestroyed  = "destroyed"
	LocQuarantine = "quarantine"
)

// NewItem describes an item being minted.
type NewItem struct {
	ItemID     uuid.UUID      `json:"item_id"`
	TemplateID string         `json:"template_id"`
	Rarity     int            `json:"rarity"`
	Affixes    map[string]any `json:"affixes,omitempty"`
	Quantity   int            `json:"quantity"`
}

// CommitResult is the outcome of an extraction commit. It is stored and replayed for retries.
type CommitResult struct {
	Stashed     int `json:"stashed"`
	Minted      int `json:"minted"`
	Quarantined int `json:"quarantined"`
}

// Store wraps the PostgreSQL pool.
type Store struct {
	pool *pgxpool.Pool
}

// Open connects to PostgreSQL.
func Open(ctx context.Context, dsn string) (*Store, error) {
	pool, err := pgxpool.New(ctx, dsn)
	if err != nil {
		return nil, err
	}
	if err := pool.Ping(ctx); err != nil {
		pool.Close()
		return nil, err
	}
	return &Store{pool: pool}, nil
}

// Close releases the pool.
func (s *Store) Close() { s.pool.Close() }

// Migrate applies the embedded schema. Statements are idempotent.
func (s *Store) Migrate(ctx context.Context) error {
	entries, err := migrations.ReadDir("migrations")
	if err != nil {
		return err
	}
	sort.Slice(entries, func(i, j int) bool { return entries[i].Name() < entries[j].Name() })
	for _, e := range entries {
		sql, err := migrations.ReadFile("migrations/" + e.Name())
		if err != nil {
			return err
		}
		if _, err := s.pool.Exec(ctx, string(sql)); err != nil {
			return fmt.Errorf("migration %s: %w", e.Name(), err)
		}
	}
	return nil
}

// ---------------------------------------------------------------------------
// transaction helpers

func isRetryable(err error) bool {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) {
		return pgErr.Code == "40001" || pgErr.Code == "40P01" // serialization failure, deadlock
	}
	return false
}

func isUniqueViolation(err error, constraint string) bool {
	var pgErr *pgconn.PgError
	return errors.As(err, &pgErr) && pgErr.Code == "23505" && (constraint == "" || pgErr.ConstraintName == constraint)
}

// withTx runs fn in a SERIALIZABLE transaction, retrying on serialization conflicts.
func (s *Store) withTx(ctx context.Context, fn func(pgx.Tx) error) error {
	var err error
	backoff := 2 * time.Millisecond
	for attempt := 0; attempt < 50; attempt++ {
		err = pgx.BeginTxFunc(ctx, s.pool, pgx.TxOptions{IsoLevel: pgx.Serializable}, fn)
		if err == nil || !(isRetryable(err) || errors.Is(err, errRace)) {
			return err
		}
		// Exponential backoff with full jitter, capped, so contending transactions spread out.
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(time.Duration(rand.Int63n(int64(backoff)) + 1)):
		}
		if backoff < 200*time.Millisecond {
			backoff *= 2
		}
	}
	return err
}

// replay returns a stored result for an idempotency key, if any.
func replay(ctx context.Context, tx pgx.Tx, key string, out any) (bool, error) {
	var raw []byte
	err := tx.QueryRow(ctx, `SELECT result FROM requests WHERE idempotency_key = $1`, key).Scan(&raw)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	if out != nil {
		return true, json.Unmarshal(raw, out)
	}
	return true, nil
}

func record(ctx context.Context, tx pgx.Tx, key, kind string, result any) error {
	raw, err := json.Marshal(result)
	if err != nil {
		return err
	}
	_, err = tx.Exec(ctx, `INSERT INTO requests (idempotency_key, kind, result) VALUES ($1, $2, $3)`, key, kind, raw)
	if isUniqueViolation(err, "requests_pkey") {
		return errRace
	}
	return err
}

func event(ctx context.Context, tx pgx.Tx, itemID uuid.UUID, kind, fromLoc, toLoc string, fromOwner, toOwner *uuid.UUID, actor, key string) error {
	_, err := tx.Exec(ctx, `
		INSERT INTO item_events (item_id, kind, from_location, to_location, from_owner, to_owner, actor, idempotency_key)
		VALUES ($1, $2, NULLIF($3, ''), $4, $5, $6, $7, $8)`,
		itemID, kind, fromLoc, toLoc, fromOwner, toOwner, actor, key)
	return err
}

// Flag records a security event outside any transaction so it survives a rollback.
func (s *Store) Flag(ctx context.Context, raidID *uuid.UUID, reason string, detail any) {
	raw, _ := json.Marshal(detail)
	_, _ = s.pool.Exec(ctx, `INSERT INTO security_flags (raid_id, reason, detail) VALUES ($1, $2, $3)`, raidID, reason, raw)
	if raidID != nil {
		_, _ = s.pool.Exec(ctx, `UPDATE raids SET flagged = true WHERE raid_id = $1`, *raidID)
	}
}

// ---------------------------------------------------------------------------
// stash operations

// MintToStash creates items directly in a player's stash (starter kits, merchants, crafting).
func (s *Store) MintToStash(ctx context.Context, owner uuid.UUID, items []NewItem, actor, key string) error {
	if key == "" || len(items) == 0 {
		return ErrBadRequest
	}
	return s.withTx(ctx, func(tx pgx.Tx) error {
		if done, err := replay(ctx, tx, key, nil); err != nil || done {
			return err
		}
		for _, it := range items {
			if err := insertItem(ctx, tx, it, &owner, LocStash, "", actor); err != nil {
				return err
			}
			if err := event(ctx, tx, it.ItemID, "mint", "", LocStash, nil, &owner, actor, key); err != nil {
				return err
			}
		}
		return record(ctx, tx, key, "mint_to_stash", map[string]int{"minted": len(items)})
	})
}

func insertItem(ctx context.Context, tx pgx.Tx, it NewItem, owner *uuid.UUID, loc, ref, mintedBy string) error {
	if it.ItemID == uuid.Nil || it.TemplateID == "" || it.Rarity < 0 || it.Rarity > 5 {
		return ErrBadRequest
	}
	qty := it.Quantity
	if qty <= 0 {
		qty = 1
	}
	affixes, _ := json.Marshal(it.Affixes)
	if it.Affixes == nil {
		affixes = []byte("{}")
	}
	_, err := tx.Exec(ctx, `
		INSERT INTO items (item_id, template_id, rarity, affixes, quantity, owner_id, location, location_ref, minted_by)
		VALUES ($1, $2, $3, $4, $5, $6, $7, NULLIF($8, ''), $9)`,
		it.ItemID, it.TemplateID, it.Rarity, affixes, qty, owner, loc, ref, mintedBy)
	if isUniqueViolation(err, "items_pkey") {
		return fmt.Errorf("%w: %s", ErrDuplicateItem, it.ItemID)
	}
	return err
}

// ---------------------------------------------------------------------------
// raid lifecycle

// CreateRaid registers a raid, its players and how many new items it may mint per rarity.
func (s *Store) CreateRaid(ctx context.Context, raidID uuid.UUID, players []uuid.UUID, mintBudget map[int]int) error {
	budget := map[string]int{}
	for r, n := range mintBudget {
		budget[strconv.Itoa(r)] = n
	}
	raw, _ := json.Marshal(budget)
	return s.withTx(ctx, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `INSERT INTO raids (raid_id, state, mint_budget) VALUES ($1, 'running', $2)`, raidID, raw); err != nil {
			return err
		}
		for _, p := range players {
			if _, err := tx.Exec(ctx, `INSERT INTO raid_players (raid_id, player_id) VALUES ($1, $2)`, raidID, p); err != nil {
				return err
			}
		}
		return nil
	})
}

// EscrowLoadout moves a player's chosen stash items into escrow for a raid.
func (s *Store) EscrowLoadout(ctx context.Context, raidID, player uuid.UUID, itemIDs []uuid.UUID, key string) error {
	if key == "" || hasDuplicates(itemIDs) {
		return ErrBadRequest
	}
	return s.withTx(ctx, func(tx pgx.Tx) error {
		if done, err := replay(ctx, tx, key, nil); err != nil || done {
			return err
		}
		if err := checkRaidPlayer(ctx, tx, raidID, player); err != nil {
			return err
		}
		if len(itemIDs) > 0 {
			tag, err := tx.Exec(ctx, `
				UPDATE items SET location = 'escrow', location_ref = $1, version = version + 1
				WHERE item_id = ANY($2) AND owner_id = $3 AND location = 'stash'`,
				raidID.String(), itemIDs, player)
			if err != nil {
				return err
			}
			if int(tag.RowsAffected()) != len(itemIDs) {
				return ErrNotOwned
			}
			for _, id := range itemIDs {
				if err := event(ctx, tx, id, "escrow", LocStash, LocEscrow, &player, &player, "raid:"+raidID.String(), key); err != nil {
					return err
				}
			}
		}
		return record(ctx, tx, key, "escrow", map[string]int{"escrowed": len(itemIDs)})
	})
}

func checkRaidPlayer(ctx context.Context, tx pgx.Tx, raidID, player uuid.UUID) error {
	var state string
	err := tx.QueryRow(ctx, `SELECT state FROM raids WHERE raid_id = $1`, raidID).Scan(&state)
	if errors.Is(err, pgx.ErrNoRows) || (err == nil && state != "running") {
		return ErrRaidNotRunning
	}
	if err != nil {
		return err
	}
	var one int
	err = tx.QueryRow(ctx, `SELECT 1 FROM raid_players WHERE raid_id = $1 AND player_id = $2`, raidID, player).Scan(&one)
	if errors.Is(err, pgx.ErrNoRows) {
		return ErrNotInRaid
	}
	return err
}

func hasDuplicates(ids []uuid.UUID) bool {
	seen := make(map[uuid.UUID]struct{}, len(ids))
	for _, id := range ids {
		if _, ok := seen[id]; ok {
			return true
		}
		seen[id] = struct{}{}
	}
	return false
}

// CommitExtraction is called once by the raid server when a player extracts.
//
// carried: IDs of items that were escrowed in this raid (by this player or any other player in it)
// and are leaving with the extractor. Ownership transfers to the extractor.
// minted: items created in the raid (world loot). They count against the raid's mint budget;
// anything over budget is quarantined for review instead of granted.
func (s *Store) CommitExtraction(ctx context.Context, raidID, player uuid.UUID, carried []uuid.UUID, minted []NewItem, key string) (CommitResult, error) {
	var res CommitResult
	if key == "" {
		return res, ErrBadRequest
	}
	all := append([]uuid.UUID{}, carried...)
	for _, m := range minted {
		all = append(all, m.ItemID)
	}
	if hasDuplicates(all) {
		s.Flag(ctx, &raidID, "duplicate_ids_in_commit", map[string]any{"player": player})
		return res, ErrDuplicateItem
	}
	actor := "raid:" + raidID.String()

	var flagReason string
	err := s.withTx(ctx, func(tx pgx.Tx) error {
		res = CommitResult{}
		flagReason = ""
		if done, err := replay(ctx, tx, key, &res); err != nil || done {
			return err
		}
		if err := checkRaidPlayer(ctx, tx, raidID, player); err != nil {
			return err
		}
		var prevKey string
		err := tx.QueryRow(ctx, `SELECT idempotency_key FROM extractions WHERE raid_id = $1 AND player_id = $2`, raidID, player).Scan(&prevKey)
		if err == nil {
			return ErrAlreadyExtracted // a different request already extracted this player
		} else if !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO extractions (raid_id, player_id, idempotency_key) VALUES ($1, $2, $3)`, raidID, player, key); err != nil {
			if isUniqueViolation(err, "extractions_pkey") {
				return errRace
			}
			return err
		}

		// Carried items must all be in escrow for this raid right now.
		if len(carried) > 0 {
			rows, err := tx.Query(ctx, `
				SELECT item_id, owner_id FROM items
				WHERE item_id = ANY($1) AND location = 'escrow' AND location_ref = $2
				FOR UPDATE`, carried, raidID.String())
			if err != nil {
				return err
			}
			prevOwner := map[uuid.UUID]uuid.UUID{}
			for rows.Next() {
				var id, owner uuid.UUID
				if err := rows.Scan(&id, &owner); err != nil {
					rows.Close()
					return err
				}
				prevOwner[id] = owner
			}
			rows.Close()
			if err := rows.Err(); err != nil {
				return err
			}
			if len(prevOwner) != len(carried) {
				flagReason = "carried_item_not_in_raid_escrow"
				return ErrItemNotInRaid
			}
			if _, err := tx.Exec(ctx, `
				UPDATE items SET location = 'stash', location_ref = NULL, owner_id = $1, version = version + 1
				WHERE item_id = ANY($2)`, player, carried); err != nil {
				return err
			}
			for _, id := range carried {
				from := prevOwner[id]
				if err := event(ctx, tx, id, "commit", LocEscrow, LocStash, &from, &player, actor, key); err != nil {
					return err
				}
			}
			res.Stashed = len(carried)
		}

		// Minted items: enforce the raid's budget per rarity.
		if len(minted) > 0 {
			var budgetRaw, usedRaw []byte
			if err := tx.QueryRow(ctx, `SELECT mint_budget, mint_used FROM raids WHERE raid_id = $1 FOR UPDATE`, raidID).Scan(&budgetRaw, &usedRaw); err != nil {
				return err
			}
			budget, used := map[string]int{}, map[string]int{}
			_ = json.Unmarshal(budgetRaw, &budget)
			_ = json.Unmarshal(usedRaw, &used)
			for _, m := range minted {
				r := strconv.Itoa(m.Rarity)
				loc, ref := LocStash, ""
				if used[r] >= budget[r] {
					loc, ref = LocQuarantine, raidID.String()
					res.Quarantined++
				} else {
					used[r]++
					res.Minted++
				}
				if err := insertItem(ctx, tx, m, &player, loc, ref, actor); err != nil {
					if errors.Is(err, ErrDuplicateItem) {
						flagReason = "minted_id_already_exists"
					}
					return err
				}
				if err := event(ctx, tx, m.ItemID, "mint", "", loc, nil, &player, actor, key); err != nil {
					return err
				}
			}
			newUsed, _ := json.Marshal(used)
			if _, err := tx.Exec(ctx, `UPDATE raids SET mint_used = $1 WHERE raid_id = $2`, newUsed, raidID); err != nil {
				return err
			}
			if res.Quarantined > 0 {
				flagReason = "mint_over_budget"
			}
		}
		return record(ctx, tx, key, "commit_extraction", res)
	})
	if flagReason != "" {
		s.Flag(ctx, &raidID, flagReason, map[string]any{"player": player, "key": key})
	}
	return res, err
}

// CloseRaid ends a raid normally. Everything still in escrow (dead players' gear, dropped items) is destroyed.
func (s *Store) CloseRaid(ctx context.Context, raidID uuid.UUID, key string) (int, error) {
	return s.endRaid(ctx, raidID, key, "closed")
}

// FailRaid ends a crashed raid. Escrowed items go back to their owners' stashes; nothing new is gained (D-007).
func (s *Store) FailRaid(ctx context.Context, raidID uuid.UUID, key string) (int, error) {
	return s.endRaid(ctx, raidID, key, "failed")
}

func (s *Store) endRaid(ctx context.Context, raidID uuid.UUID, key, state string) (int, error) {
	var n int
	err := s.withTx(ctx, func(tx pgx.Tx) error {
		n = 0
		var prev map[string]int
		if done, err := replay(ctx, tx, key, &prev); err != nil || done {
			n = prev["items"]
			return err
		}
		tag, err := tx.Exec(ctx, `UPDATE raids SET state = $1, closed_at = now() WHERE raid_id = $2 AND state = 'running'`, state, raidID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() != 1 {
			return ErrRaidNotRunning
		}
		toLoc, kind := LocDestroyed, "destroy"
		if state == "failed" {
			toLoc, kind = LocStash, "return"
		}
		rows, err := tx.Query(ctx, `
			UPDATE items SET location = $1, location_ref = NULL, version = version + 1
			WHERE location = 'escrow' AND location_ref = $2
			RETURNING item_id, owner_id`, toLoc, raidID.String())
		if err != nil {
			return err
		}
		type pair struct{ id, owner uuid.UUID }
		var moved []pair
		for rows.Next() {
			var p pair
			if err := rows.Scan(&p.id, &p.owner); err != nil {
				rows.Close()
				return err
			}
			moved = append(moved, p)
		}
		rows.Close()
		if err := rows.Err(); err != nil {
			return err
		}
		for _, p := range moved {
			owner := p.owner
			if err := event(ctx, tx, p.id, kind, LocEscrow, toLoc, &owner, &owner, "raid:"+raidID.String(), key); err != nil {
				return err
			}
		}
		n = len(moved)
		return record(ctx, tx, key, "end_raid_"+state, map[string]int{"items": n})
	})
	return n, err
}

// ---------------------------------------------------------------------------
// audit

// AuditReport summarizes ledger consistency.
type AuditReport struct {
	Items            int
	MintEventsNot1   int // items without exactly one mint event
	ReplayMismatches int // items whose last event disagrees with current location/owner
	ByLocation       map[string]int
}

// Audit replays the event log and checks it against current item state.
func (s *Store) Audit(ctx context.Context) (AuditReport, error) {
	rep := AuditReport{ByLocation: map[string]int{}}
	if err := s.pool.QueryRow(ctx, `SELECT count(*) FROM items`).Scan(&rep.Items); err != nil {
		return rep, err
	}
	if err := s.pool.QueryRow(ctx, `
		SELECT count(*) FROM items i
		LEFT JOIN (SELECT item_id, count(*) AS c FROM item_events WHERE kind = 'mint' GROUP BY item_id) m USING (item_id)
		WHERE coalesce(m.c, 0) <> 1`).Scan(&rep.MintEventsNot1); err != nil {
		return rep, err
	}
	if err := s.pool.QueryRow(ctx, `
		SELECT count(*) FROM items i
		LEFT JOIN (SELECT DISTINCT ON (item_id) item_id, to_location, to_owner FROM item_events ORDER BY item_id, event_id DESC) last USING (item_id)
		WHERE last.to_location IS DISTINCT FROM i.location OR last.to_owner IS DISTINCT FROM i.owner_id`).Scan(&rep.ReplayMismatches); err != nil {
		return rep, err
	}
	rows, err := s.pool.Query(ctx, `SELECT location, count(*) FROM items GROUP BY location`)
	if err != nil {
		return rep, err
	}
	defer rows.Close()
	for rows.Next() {
		var loc string
		var c int
		if err := rows.Scan(&loc, &c); err != nil {
			return rep, err
		}
		rep.ByLocation[loc] = c
	}
	return rep, rows.Err()
}

// Item is a read model of one item row.
type Item struct {
	ID       uuid.UUID
	Owner    uuid.UUID
	Location string
}

// GetItem returns current state of one item.
func (s *Store) GetItem(ctx context.Context, id uuid.UUID) (Item, error) {
	var it Item
	var owner *uuid.UUID
	err := s.pool.QueryRow(ctx, `SELECT item_id, owner_id, location FROM items WHERE item_id = $1`, id).Scan(&it.ID, &owner, &it.Location)
	if owner != nil {
		it.Owner = *owner
	}
	return it, err
}

// CountFlags returns the number of security flags recorded with a reason.
func (s *Store) CountFlags(ctx context.Context, reason string) (int, error) {
	var n int
	err := s.pool.QueryRow(ctx, `SELECT count(*) FROM security_flags WHERE reason = $1`, reason).Scan(&n)
	return n, err
}

// ItemView is the client-facing view of an item.
type ItemView struct {
	ItemID     uuid.UUID      `json:"item_id"`
	TemplateID string         `json:"template_id"`
	Rarity     int            `json:"rarity"`
	Affixes    map[string]any `json:"affixes"`
	Quantity   int            `json:"quantity"`
	Owner      uuid.UUID      `json:"owner"`
}

// ListStash returns a player's stash.
func (s *Store) ListStash(ctx context.Context, owner uuid.UUID) ([]ItemView, error) {
	return s.listItems(ctx, `owner_id = $1 AND location = 'stash'`, owner)
}

// ListRaidEscrow returns every item escrowed in a raid (what the raid server spawns players with).
func (s *Store) ListRaidEscrow(ctx context.Context, raidID uuid.UUID) ([]ItemView, error) {
	return s.listItems(ctx, `location = 'escrow' AND location_ref = $1`, raidID.String())
}

func (s *Store) listItems(ctx context.Context, where string, arg any) ([]ItemView, error) {
	rows, err := s.pool.Query(ctx, `SELECT item_id, template_id, rarity, affixes, quantity, owner_id FROM items WHERE `+where+` ORDER BY created_at, item_id`, arg)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := []ItemView{}
	for rows.Next() {
		var v ItemView
		var raw []byte
		if err := rows.Scan(&v.ItemID, &v.TemplateID, &v.Rarity, &raw, &v.Quantity, &v.Owner); err != nil {
			return nil, err
		}
		_ = json.Unmarshal(raw, &v.Affixes)
		out = append(out, v)
	}
	return out, rows.Err()
}
