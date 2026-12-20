package online

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/Pwnzsolo/Lewter/backend/ledger"
)

func testService(t *testing.T, alloc Allocator) *Service {
	t.Helper()
	dsn := os.Getenv("LEDGER_TEST_DSN")
	if dsn == "" {
		t.Skip("LEDGER_TEST_DSN not set")
	}
	ctx := context.Background()
	schema := "o_" + uuid.NewString()[:8]
	c, err := pgx.Connect(ctx, dsn)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := c.Exec(ctx, "CREATE SCHEMA "+schema); err != nil {
		t.Fatal(err)
	}
	c.Close(ctx)
	st, err := ledger.Open(ctx, dsn+"&search_path="+schema)
	if err != nil {
		t.Fatal(err)
	}
	if err := st.Migrate(ctx); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		st.Close()
		if c, err := pgx.Connect(ctx, dsn); err == nil {
			_, _ = c.Exec(ctx, "DROP SCHEMA "+schema+" CASCADE")
			c.Close(ctx)
		}
	})
	return &Service{Ledger: st, Secret: []byte("test-secret"), Alloc: alloc}
}

type failingAlloc struct{}

func (failingAlloc) Allocate(context.Context, uuid.UUID, string, int) (string, error) {
	return "", errors.New("no capacity")
}

type recordingAlloc struct{ token string }

func (r *recordingAlloc) Allocate(_ context.Context, _ uuid.UUID, tok string, _ int) (string, error) {
	r.token = tok
	return "127.0.0.1:7777", nil
}

func ids(items []ledger.ItemView) []uuid.UUID {
	out := make([]uuid.UUID, len(items))
	for i, it := range items {
		out[i] = it.ItemID
	}
	return out
}

func TestFullRaidFlow(t *testing.T) {
	alloc := &recordingAlloc{}
	s := testService(t, alloc)
	ctx := context.Background()
	a, b, c := uuid.New(), uuid.New(), uuid.New()

	for _, p := range []uuid.UUID{a, b, c} {
		for i := 0; i < 2; i++ { // second call must be a no-op
			if err := s.EnsureStarterKit(ctx, p); err != nil {
				t.Fatal(err)
			}
		}
	}
	stashA, _ := s.Stash(ctx, a)
	if len(stashA) != len(StarterKit) {
		t.Fatalf("starter kit granted %d items, want %d", len(stashA), len(StarterKit))
	}
	stashB, _ := s.Stash(ctx, b)
	stashC, _ := s.Stash(ctx, c)

	if err := s.ValidateLoadout(ctx, a, []uuid.UUID{stashB[0].ItemID}); !errors.Is(err, ledger.ErrNotOwned) {
		t.Fatalf("loadout with someone else's item: %v", err)
	}

	// C picks a loadout, then (simulating a race) the item is no longer in their stash: C enters with nothing.
	bogus := []uuid.UUID{uuid.New()}
	asg, err := s.MatchFound(ctx, []Entrant{
		{PlayerID: a, Loadout: ids(stashA[:5])},
		{PlayerID: b, Loadout: ids(stashB[:5])},
		{PlayerID: c, Loadout: bogus},
	})
	if err != nil {
		t.Fatal(err)
	}
	if !asg[0].LoadoutOK || !asg[1].LoadoutOK || asg[2].LoadoutOK {
		t.Fatalf("loadout flags wrong: %+v", asg)
	}
	raidToken := alloc.token

	// Raid server verifies join tickets.
	if p, err := s.VerifyJoin(raidToken, asg[0].JoinTicket); err != nil || p != a {
		t.Fatalf("valid ticket rejected: %v", err)
	}
	other := ledger.SignPlayerTicket(s.Secret, uuid.New(), a, time.Now().Add(time.Hour))
	if _, err := s.VerifyJoin(raidToken, other); !errors.Is(err, ledger.ErrBadToken) {
		t.Fatal("ticket for another raid accepted")
	}

	lo, err := s.FetchLoadouts(ctx, raidToken)
	if err != nil {
		t.Fatal(err)
	}
	if len(lo[a]) != 5 || len(lo[b]) != 5 || len(lo[c]) != 0 {
		t.Fatalf("loadouts: a=%d b=%d c=%d", len(lo[a]), len(lo[b]), len(lo[c]))
	}

	// A kills B, takes two of B's items and a found relic, and extracts. B's other gear is lost at close.
	carried := append(ids(lo[a]), lo[b][0].ItemID, lo[b][1].ItemID)
	found := ledger.NewItem{ItemID: uuid.Must(uuid.NewV7()), TemplateID: "jwl_signet", Rarity: 4, Quantity: 1}
	res, err := s.CommitExtraction(ctx, raidToken, a, carried, []ledger.NewItem{found}, "x:"+a.String())
	if err != nil || res.Stashed != 7 || res.Minted != 1 {
		t.Fatalf("commit: %+v %v", res, err)
	}
	if _, err := s.CommitExtraction(ctx, "forged.123.sig", a, nil, nil, "x2"); !errors.Is(err, ledger.ErrBadToken) {
		t.Fatal("forged raid token accepted")
	}
	destroyed, err := s.EndRaid(ctx, raidToken, false)
	if err != nil || destroyed != 3 {
		t.Fatalf("close destroyed %d (want 3): %v", destroyed, err)
	}
	stashA, _ = s.Stash(ctx, a)
	stashB, _ = s.Stash(ctx, b)
	if len(stashA) != len(StarterKit)+3 || len(stashB) != len(StarterKit)-5 {
		t.Fatalf("after raid: a=%d b=%d", len(stashA), len(stashB))
	}
	if s2, _ := s.Stash(ctx, c); len(s2) != len(stashC) {
		t.Fatal("C's stash changed though C brought nothing")
	}
}

func TestNoServerReturnsGear(t *testing.T) {
	s := testService(t, failingAlloc{})
	ctx := context.Background()
	p := uuid.New()
	_ = s.EnsureStarterKit(ctx, p)
	st, _ := s.Stash(ctx, p)
	if _, err := s.MatchFound(ctx, []Entrant{{PlayerID: p, Loadout: ids(st[:3])}}); err == nil {
		t.Fatal("expected allocation error")
	}
	if after, _ := s.Stash(ctx, p); len(after) != len(st) {
		t.Fatalf("gear not returned after failed allocation: %d vs %d", len(after), len(st))
	}
}
