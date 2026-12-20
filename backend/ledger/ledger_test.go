package ledger

// Integration tests against a real PostgreSQL. Set LEDGER_TEST_DSN, e.g.
//   LEDGER_TEST_DSN=postgres://postgres@localhost:5433/postgres?sslmode=disable go test ./...
// Each test gets a fresh schema. LEDGER_FUZZ_RAIDS sets the fuzz size (default 500; acceptance run: 10000).

import (
	"context"
	"errors"
	"fmt"
	"math/rand"
	"os"
	"strconv"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

func testStore(t *testing.T) *Store {
	t.Helper()
	dsn := os.Getenv("LEDGER_TEST_DSN")
	if dsn == "" {
		t.Skip("LEDGER_TEST_DSN not set")
	}
	ctx := context.Background()
	schema := "t_" + uuid.NewString()[:8]
	admin, err := pgx.Connect(ctx, dsn)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := admin.Exec(ctx, "CREATE SCHEMA "+schema); err != nil {
		t.Fatal(err)
	}
	admin.Close(ctx)
	sep := "?"
	for _, c := range dsn {
		if c == '?' {
			sep = "&"
		}
	}
	s, err := Open(ctx, dsn+sep+"search_path="+schema+"&pool_max_conns=32")
	if err != nil {
		t.Fatal(err)
	}
	if err := s.Migrate(ctx); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		s.Close()
		if c, err := pgx.Connect(ctx, dsn); err == nil {
			_, _ = c.Exec(ctx, "DROP SCHEMA "+schema+" CASCADE")
			c.Close(ctx)
		}
	})
	return s
}

func newItem(rarity int) NewItem {
	return NewItem{ItemID: uuid.Must(uuid.NewV7()), TemplateID: "wpn_test", Rarity: rarity, Quantity: 1}
}

func key() string { return uuid.NewString() }

// setupRaid creates a raid with n players, each with k stash items escrowed.
func setupRaid(t *testing.T, s *Store, n, k int, budget map[int]int) (uuid.UUID, []uuid.UUID, map[uuid.UUID][]uuid.UUID) {
	t.Helper()
	ctx := context.Background()
	raid := uuid.Must(uuid.NewV7())
	players := make([]uuid.UUID, n)
	loadouts := map[uuid.UUID][]uuid.UUID{}
	for i := range players {
		players[i] = uuid.New()
		var items []NewItem
		for j := 0; j < k; j++ {
			it := newItem(j % 3)
			items = append(items, it)
			loadouts[players[i]] = append(loadouts[players[i]], it.ItemID)
		}
		if k > 0 {
			if err := s.MintToStash(ctx, players[i], items, "system", key()); err != nil {
				t.Fatal(err)
			}
		}
	}
	if err := s.CreateRaid(ctx, raid, players, budget); err != nil {
		t.Fatal(err)
	}
	for _, p := range players {
		if err := s.EscrowLoadout(ctx, raid, p, loadouts[p], key()); err != nil {
			t.Fatal(err)
		}
	}
	return raid, players, loadouts
}

func mustAuditClean(t *testing.T, s *Store) AuditReport {
	t.Helper()
	rep, err := s.Audit(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if rep.MintEventsNot1 != 0 || rep.ReplayMismatches != 0 {
		t.Fatalf("audit failed: %+v", rep)
	}
	return rep
}

// L1: the same commit replayed 100x concurrently applies exactly once.
func TestL1_IdempotentCommitUnderConcurrency(t *testing.T) {
	s := testStore(t)
	ctx := context.Background()
	raid, players, loadouts := setupRaid(t, s, 1, 3, map[int]int{0: 10, 1: 10, 2: 10})
	p := players[0]
	minted := []NewItem{newItem(1), newItem(2)}
	k := key()

	var wg sync.WaitGroup
	results := make([]CommitResult, 100)
	errs := make([]error, 100)
	for i := 0; i < 100; i++ {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			results[i], errs[i] = s.CommitExtraction(ctx, raid, p, loadouts[p], minted, k)
		}(i)
	}
	wg.Wait()
	for i := range errs {
		if errs[i] != nil {
			t.Fatalf("call %d: %v", i, errs[i])
		}
		if results[i] != (CommitResult{Stashed: 3, Minted: 2}) {
			t.Fatalf("call %d result %+v", i, results[i])
		}
	}
	rep := mustAuditClean(t, s)
	if rep.ByLocation[LocStash] != 5 || rep.Items != 5 {
		t.Fatalf("expected exactly 5 items in stash, got %+v", rep)
	}
	// A different key for the same player is a second extraction: rejected.
	if _, err := s.CommitExtraction(ctx, raid, p, nil, nil, key()); !errors.Is(err, ErrAlreadyExtracted) {
		t.Fatalf("second extraction: %v", err)
	}
}

// L2: an item can only leave via one commit; a second raid or player claiming it is rejected and flagged.
func TestL2_SameItemCommittedTwice(t *testing.T) {
	s := testStore(t)
	ctx := context.Background()
	raid, players, loadouts := setupRaid(t, s, 2, 2, map[int]int{0: 10})
	a, b := players[0], players[1]
	stolen := loadouts[b][0]

	// A loots B's item and extracts with it.
	if _, err := s.CommitExtraction(ctx, raid, a, append(loadouts[a], stolen), nil, key()); err != nil {
		t.Fatal(err)
	}
	if it, _ := s.GetItem(ctx, stolen); it.Owner != a || it.Location != LocStash {
		t.Fatalf("ownership not transferred: %+v", it)
	}
	// B (or a cheating server) tries to extract with the same item.
	if _, err := s.CommitExtraction(ctx, raid, b, loadouts[b], nil, key()); !errors.Is(err, ErrItemNotInRaid) {
		t.Fatalf("expected ErrItemNotInRaid, got %v", err)
	}
	// Another raid re-minting an existing ID.
	raid2, p2, _ := setupRaid(t, s, 1, 0, map[int]int{0: 10})
	dup := NewItem{ItemID: stolen, TemplateID: "wpn_test", Rarity: 0, Quantity: 1}
	if _, err := s.CommitExtraction(ctx, raid2, p2[0], nil, []NewItem{dup}, key()); !errors.Is(err, ErrDuplicateItem) {
		t.Fatalf("expected ErrDuplicateItem, got %v", err)
	}
	// Duplicate IDs inside one commit.
	if _, err := s.CommitExtraction(ctx, raid2, p2[0], []uuid.UUID{stolen, stolen}, nil, key()); !errors.Is(err, ErrDuplicateItem) {
		t.Fatalf("expected ErrDuplicateItem for in-commit dup, got %v", err)
	}
	for _, reason := range []string{"carried_item_not_in_raid_escrow", "minted_id_already_exists", "duplicate_ids_in_commit"} {
		if n, _ := s.CountFlags(ctx, reason); n == 0 {
			t.Errorf("expected security flag %q", reason)
		}
	}
	mustAuditClean(t, s)
}

// L3: a crashed raid returns loadouts and grants nothing new.
func TestL3_RaidCrashReturnsLoadouts(t *testing.T) {
	s := testStore(t)
	ctx := context.Background()
	raid, players, loadouts := setupRaid(t, s, 3, 4, map[int]int{0: 10})
	// Player 0 extracted before the crash, carrying one of player 1's items.
	taken := loadouts[players[1]][0]
	if _, err := s.CommitExtraction(ctx, raid, players[0], append(loadouts[players[0]], taken), []NewItem{newItem(0)}, key()); err != nil {
		t.Fatal(err)
	}
	k := key()
	n, err := s.FailRaid(ctx, raid, k)
	if err != nil {
		t.Fatal(err)
	}
	if n != 7 { // player1: 3 left, player2: 4
		t.Fatalf("returned %d items, want 7", n)
	}
	if n2, err := s.FailRaid(ctx, raid, k); err != nil || n2 != 7 {
		t.Fatalf("replay FailRaid: %d %v", n2, err)
	}
	for _, id := range loadouts[players[2]] {
		if it, _ := s.GetItem(ctx, id); it.Location != LocStash || it.Owner != players[2] {
			t.Fatalf("item not returned: %+v", it)
		}
	}
	if _, err := s.CommitExtraction(ctx, raid, players[1], nil, []NewItem{newItem(0)}, key()); !errors.Is(err, ErrRaidNotRunning) {
		t.Fatalf("commit after crash: %v", err)
	}
	mustAuditClean(t, s)
}

// L4: minting beyond the raid's budget is quarantined, not granted.
func TestL4_MintOverBudgetQuarantined(t *testing.T) {
	s := testStore(t)
	ctx := context.Background()
	raid, players, _ := setupRaid(t, s, 1, 0, map[int]int{4: 1}) // one Relic allowed
	res, err := s.CommitExtraction(ctx, raid, players[0], nil, []NewItem{newItem(4), newItem(4), newItem(4), newItem(5)}, key())
	if err != nil {
		t.Fatal(err)
	}
	if res.Minted != 1 || res.Quarantined != 3 {
		t.Fatalf("got %+v", res)
	}
	if n, _ := s.CountFlags(ctx, "mint_over_budget"); n != 1 {
		t.Fatalf("expected one mint_over_budget flag, got %d", n)
	}
	mustAuditClean(t, s)
}

// L6: raid tokens.
func TestL6_RaidTokens(t *testing.T) {
	secret := []byte("test-secret")
	raid := uuid.New()
	now := time.Unix(1_800_000_000, 0)
	tok := SignRaidToken(secret, raid, now.Add(time.Hour))
	if got, err := VerifyRaidToken(secret, tok, now); err != nil || got != raid {
		t.Fatalf("valid token rejected: %v", err)
	}
	if _, err := VerifyRaidToken(secret, tok, now.Add(2*time.Hour)); !errors.Is(err, ErrBadToken) {
		t.Fatal("expired token accepted")
	}
	if _, err := VerifyRaidToken([]byte("other"), tok, now); !errors.Is(err, ErrBadToken) {
		t.Fatal("token with wrong secret accepted")
	}
	forged := uuid.New().String() + tok[36:]
	if _, err := VerifyRaidToken(secret, forged, now); !errors.Is(err, ErrBadToken) {
		t.Fatal("token for another raid accepted")
	}
}

// L5: fuzz many raids with random loot moves, deaths, crashes, retries and concurrency,
// then check conservation: no duplicates, every item in exactly one place, ledger replay == state.
func TestL5_FuzzConservation(t *testing.T) {
	s := testStore(t)
	ctx := context.Background()
	raids := 500
	if v, err := strconv.Atoi(os.Getenv("LEDGER_FUZZ_RAIDS")); err == nil && v > 0 {
		raids = v
	}
	workers := 8
	jobs := make(chan int)
	var mu sync.Mutex
	var expectMinted, expectQuarantined int
	var firstErr error

	runRaid := func(seed int) error {
		rng := rand.New(rand.NewSource(int64(seed)))
		nPlayers := 2 + rng.Intn(5)
		raid := uuid.Must(uuid.NewV7())
		players := make([]uuid.UUID, nPlayers)
		pool := []uuid.UUID{} // escrowed items in this raid
		for i := range players {
			players[i] = uuid.New()
			var items []NewItem
			for j := 0; j < rng.Intn(5); j++ {
				items = append(items, newItem(rng.Intn(4)))
			}
			if len(items) > 0 {
				if err := s.MintToStash(ctx, players[i], items, "system", key()); err != nil {
					return err
				}
			}
			for _, it := range items {
				pool = append(pool, it.ItemID)
			}
		}
		budget := map[int]int{0: 6, 1: 4, 2: 2, 3: 1, 4: 1}
		if err := s.CreateRaid(ctx, raid, players, budget); err != nil {
			return err
		}
		// escrow everything each player owns (loadouts)
		offset := 0
		_ = offset
		owned := map[uuid.UUID][]uuid.UUID{}
		for _, id := range pool {
			it, err := s.GetItem(ctx, id)
			if err != nil {
				return err
			}
			owned[it.Owner] = append(owned[it.Owner], id)
		}
		for _, p := range players {
			if err := s.EscrowLoadout(ctx, raid, p, owned[p], key()); err != nil {
				return err
			}
		}
		rng.Shuffle(len(pool), func(i, j int) { pool[i], pool[j] = pool[j], pool[i] })

		crash := rng.Intn(20) == 0
		for _, p := range players {
			if rng.Intn(3) == 0 {
				continue // died
			}
			// Take a random slice of the raid's escrow pool (looting bodies/teammates).
			take := rng.Intn(len(pool) + 1)
			carried := append([]uuid.UUID{}, pool[:take]...)
			pool = pool[take:]
			var minted []NewItem
			for j := 0; j < rng.Intn(6); j++ {
				minted = append(minted, newItem(rng.Intn(6)))
			}
			// Sometimes a cheating/buggy server smuggles an item that is not in escrow.
			cheat := rng.Intn(15) == 0 && len(carried) > 0
			if cheat {
				carried = append(carried, uuid.New())
			}
			k := key()
			res, err := s.CommitExtraction(ctx, raid, p, carried, minted, k)
			if cheat {
				if !errors.Is(err, ErrItemNotInRaid) {
					return fmt.Errorf("cheat commit not rejected: %v", err)
				}
				// Items stay in escrow and will be destroyed at close: put them back in the pool.
				pool = append(pool, carried[:len(carried)-1]...)
				continue
			}
			if err != nil {
				return err
			}
			// Network retry with the same key must be a no-op returning the same result.
			if rng.Intn(4) == 0 {
				res2, err := s.CommitExtraction(ctx, raid, p, carried, minted, k)
				if err != nil || res2 != res {
					return fmt.Errorf("retry mismatch %+v vs %+v: %v", res, res2, err)
				}
			}
			mu.Lock()
			expectMinted += res.Minted
			expectQuarantined += res.Quarantined
			mu.Unlock()
		}
		if crash {
			_, err := s.FailRaid(ctx, raid, key())
			return err
		}
		_, err := s.CloseRaid(ctx, raid, key())
		return err
	}

	var wg sync.WaitGroup
	for w := 0; w < workers; w++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for seed := range jobs {
				if err := runRaid(seed); err != nil {
					mu.Lock()
					if firstErr == nil {
						firstErr = fmt.Errorf("raid seed %d: %w", seed, err)
					}
					mu.Unlock()
				}
			}
		}()
	}
	start := time.Now()
	for i := 0; i < raids; i++ {
		jobs <- i
	}
	close(jobs)
	wg.Wait()
	if firstErr != nil {
		t.Fatal(firstErr)
	}

	rep := mustAuditClean(t, s)
	var escrowLeft, dupIDs int
	if err := s.pool.QueryRow(ctx, `SELECT count(*) FROM items WHERE location = 'escrow'`).Scan(&escrowLeft); err != nil {
		t.Fatal(err)
	}
	if err := s.pool.QueryRow(ctx, `SELECT count(*) - count(DISTINCT item_id) FROM items`).Scan(&dupIDs); err != nil {
		t.Fatal(err)
	}
	if escrowLeft != 0 || dupIDs != 0 {
		t.Fatalf("escrow left %d, duplicate ids %d", escrowLeft, dupIDs)
	}
	var mintedInRaids, quarantined int
	_ = s.pool.QueryRow(ctx, `SELECT count(*) FROM items WHERE minted_by LIKE 'raid:%' AND location <> 'quarantine'`).Scan(&mintedInRaids)
	_ = s.pool.QueryRow(ctx, `SELECT count(*) FROM items WHERE location = 'quarantine'`).Scan(&quarantined)
	// Raid-minted items can later be destroyed? No: they go straight to stash, so counts must match.
	if mintedInRaids != expectMinted || quarantined != expectQuarantined {
		t.Fatalf("minted %d (want %d), quarantined %d (want %d)", mintedInRaids, expectMinted, quarantined, expectQuarantined)
	}
	t.Logf("fuzz: %d raids in %s; items=%d by location=%v; minted=%d quarantined=%d",
		raids, time.Since(start).Round(time.Millisecond), rep.Items, rep.ByLocation, expectMinted, expectQuarantined)
}
