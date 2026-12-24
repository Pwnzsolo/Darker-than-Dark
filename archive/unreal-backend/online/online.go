// Package online holds the game-backend logic that sits between players, raid servers and the item
// ledger: starter kits, stash, loadouts, raid creation when the matchmaker forms a match, and the
// server-to-server calls raid servers make. It has no Nakama dependency so it can be unit-tested;
// backend/nakama wraps it as Nakama runtime hooks and RPCs.
package online

import (
	"context"
	"errors"
	"fmt"
	"sync"
	"time"

	"github.com/google/uuid"

	"github.com/Pwnzsolo/Lewter/backend/ledger"
)

// Allocator finds a dedicated raid server for a new raid.
type Allocator interface {
	// Allocate starts (or reserves) a server for raidID. raidToken must be passed to the server so it can
	// call the backend. Returns the address clients connect to.
	Allocate(ctx context.Context, raidID uuid.UUID, raidToken string, players int) (address string, err error)
}

// LocalAllocator points every raid at one fixed server address (local development and tests).
// It remembers each raid's token so a locally run dedicated server can fetch it (dev only).
type LocalAllocator struct {
	Address string
	tokens  sync.Map // raid id -> token
}

func (a *LocalAllocator) Allocate(_ context.Context, raidID uuid.UUID, token string, _ int) (string, error) {
	if a.Address == "" {
		return "", errors.New("online: no local raid server address configured")
	}
	a.tokens.Store(raidID, token)
	return a.Address, nil
}

// Token returns the raid token issued for a raid (development use only).
func (a *LocalAllocator) Token(raidID uuid.UUID) (string, bool) {
	v, ok := a.tokens.Load(raidID)
	if !ok {
		return "", false
	}
	return v.(string), true
}

// Service is the backend game logic.
type Service struct {
	Ledger *ledger.Store
	Secret []byte
	Alloc  Allocator
	Now    func() time.Time

	// RaidTTL bounds how long raid tokens and join tickets stay valid.
	RaidTTL time.Duration
}

// MaxLoadoutItems caps how many items a player may bring into a raid.
const MaxLoadoutItems = 40

// DefaultMintBudget caps new items per rarity a single 18-player raid may create.
// Derived from docs/balance/LOOT_REPORT.md (a full clear of all three layers by six teams, with ~50% headroom).
var DefaultMintBudget = map[int]int{0: 400, 1: 700, 2: 500, 3: 350, 4: 180, 5: 50}

// StarterKit is granted once per account so nobody starts with an empty stash.
// One weapon per class so any class can be played immediately.
var StarterKit = []struct {
	Template string
	Qty      int
}{
	{"wpn_arming_sword", 1}, {"wpn_ash_staff", 1}, {"wpn_dirk", 1}, {"wpn_short_bow", 1},
	{"use_arrows", 30}, {"off_buckler", 1},
	{"arm_cloth_hood", 1}, {"arm_gambeson", 1}, {"arm_wraps", 1}, {"arm_trousers", 1}, {"arm_soft_boots", 1},
	{"use_torch", 2}, {"use_bandage", 3}, {"bag_satchel", 1},
}

func (s *Service) now() time.Time {
	if s.Now != nil {
		return s.Now()
	}
	return time.Now()
}

func (s *Service) ttl() time.Duration {
	if s.RaidTTL > 0 {
		return s.RaidTTL
	}
	return 2 * time.Hour
}

// EnsureStarterKit grants the starter kit exactly once per player (safe to call on every login).
func (s *Service) EnsureStarterKit(ctx context.Context, player uuid.UUID) error {
	items := make([]ledger.NewItem, 0, len(StarterKit))
	for _, k := range StarterKit {
		items = append(items, ledger.NewItem{ItemID: uuid.Must(uuid.NewV7()), TemplateID: k.Template, Rarity: 1, Quantity: k.Qty})
	}
	return s.Ledger.MintToStash(ctx, player, items, "system:starter_kit", "starter_kit:"+player.String())
}

// Stash lists a player's stash.
func (s *Service) Stash(ctx context.Context, player uuid.UUID) ([]ledger.ItemView, error) {
	return s.Ledger.ListStash(ctx, player)
}

// ValidateLoadout checks that every requested item is in the player's stash.
func (s *Service) ValidateLoadout(ctx context.Context, player uuid.UUID, items []uuid.UUID) error {
	if len(items) > MaxLoadoutItems {
		return fmt.Errorf("%w: loadout has %d items, max %d", ledger.ErrBadRequest, len(items), MaxLoadoutItems)
	}
	stash, err := s.Ledger.ListStash(ctx, player)
	if err != nil {
		return err
	}
	owned := map[uuid.UUID]bool{}
	for _, it := range stash {
		owned[it.ItemID] = true
	}
	seen := map[uuid.UUID]bool{}
	for _, id := range items {
		if !owned[id] || seen[id] {
			return ledger.ErrNotOwned
		}
		seen[id] = true
	}
	return nil
}

// Entrant is one matched player and the loadout they chose before queueing.
type Entrant struct {
	PlayerID uuid.UUID
	PartyID  string
	Loadout  []uuid.UUID
}

// Assignment tells one player where to go.
type Assignment struct {
	RaidID        uuid.UUID `json:"raid_id"`
	PlayerID      uuid.UUID `json:"player_id"`
	ServerAddress string    `json:"server_address"`
	JoinTicket    string    `json:"join_ticket"`
	LoadoutOK     bool      `json:"loadout_ok"` // false: chosen items were no longer in the stash, entering with nothing
}

// MatchFound creates a raid for matched players: registers it, escrows loadouts, allocates a server and
// issues join tickets. A player whose loadout is no longer valid enters with nothing rather than blocking the match.
func (s *Service) MatchFound(ctx context.Context, entrants []Entrant) ([]Assignment, error) {
	if len(entrants) == 0 {
		return nil, ledger.ErrBadRequest
	}
	raidID := uuid.Must(uuid.NewV7())
	players := make([]uuid.UUID, len(entrants))
	for i, e := range entrants {
		players[i] = e.PlayerID
	}
	if err := s.Ledger.CreateRaid(ctx, raidID, players, DefaultMintBudget); err != nil {
		return nil, err
	}
	out := make([]Assignment, len(entrants))
	for i, e := range entrants {
		ok := true
		key := fmt.Sprintf("escrow:%s:%s", raidID, e.PlayerID)
		if err := s.Ledger.EscrowLoadout(ctx, raidID, e.PlayerID, e.Loadout, key); err != nil {
			if !errors.Is(err, ledger.ErrNotOwned) && !errors.Is(err, ledger.ErrBadRequest) {
				_, _ = s.Ledger.FailRaid(ctx, raidID, "fail:"+raidID.String())
				return nil, err
			}
			ok = false
			if err := s.Ledger.EscrowLoadout(ctx, raidID, e.PlayerID, nil, key+":empty"); err != nil {
				return nil, err
			}
		}
		out[i] = Assignment{RaidID: raidID, PlayerID: e.PlayerID, LoadoutOK: ok}
	}
	exp := s.now().Add(s.ttl())
	addr, err := s.Alloc.Allocate(ctx, raidID, ledger.SignRaidToken(s.Secret, raidID, exp), len(entrants))
	if err != nil {
		// No server: return everyone's gear.
		_, _ = s.Ledger.FailRaid(ctx, raidID, "fail:"+raidID.String())
		return nil, err
	}
	for i := range out {
		out[i].ServerAddress = addr
		out[i].JoinTicket = ledger.SignPlayerTicket(s.Secret, raidID, out[i].PlayerID, exp)
	}
	return out, nil
}

// ---------------------------------------------------------------------------
// Server-to-server calls. Every call carries the raid token the allocator gave the server.

func (s *Service) raidFromToken(token string) (uuid.UUID, error) {
	return ledger.VerifyRaidToken(s.Secret, token, s.now())
}

// FetchLoadouts returns every player's escrowed items, grouped by owner, for the raid server to spawn.
func (s *Service) FetchLoadouts(ctx context.Context, raidToken string) (map[uuid.UUID][]ledger.ItemView, error) {
	raidID, err := s.raidFromToken(raidToken)
	if err != nil {
		return nil, err
	}
	items, err := s.Ledger.ListRaidEscrow(ctx, raidID)
	if err != nil {
		return nil, err
	}
	out := map[uuid.UUID][]ledger.ItemView{}
	for _, it := range items {
		out[it.Owner] = append(out[it.Owner], it)
	}
	return out, nil
}

// VerifyJoin lets the raid server check a connecting client's ticket.
func (s *Service) VerifyJoin(raidToken, ticket string) (uuid.UUID, error) {
	raidID, err := s.raidFromToken(raidToken)
	if err != nil {
		return uuid.Nil, err
	}
	r, p, err := ledger.VerifyPlayerTicket(s.Secret, ticket, s.now())
	if err != nil || r != raidID {
		return uuid.Nil, ledger.ErrBadToken
	}
	return p, nil
}

// CommitExtraction records a successful extraction.
func (s *Service) CommitExtraction(ctx context.Context, raidToken string, player uuid.UUID, carried []uuid.UUID, minted []ledger.NewItem, key string) (ledger.CommitResult, error) {
	raidID, err := s.raidFromToken(raidToken)
	if err != nil {
		return ledger.CommitResult{}, err
	}
	return s.Ledger.CommitExtraction(ctx, raidID, player, carried, minted, key)
}

// EndRaid closes a raid normally (failed=false) or after a crash (failed=true).
func (s *Service) EndRaid(ctx context.Context, raidToken string, failed bool) (int, error) {
	raidID, err := s.raidFromToken(raidToken)
	if err != nil {
		return 0, err
	}
	if failed {
		return s.Ledger.FailRaid(ctx, raidID, "fail:"+raidID.String())
	}
	return s.Ledger.CloseRaid(ctx, raidID, "close:"+raidID.String())
}
