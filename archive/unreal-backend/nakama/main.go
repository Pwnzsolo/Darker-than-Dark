// Lewter Nakama runtime module. Build as a Go plugin with the exact Go toolchain and dependency
// versions of the Nakama release it runs in (see backend/nakama/README.md).
//
// Runtime env (Nakama config runtime.env):
//
//	LEDGER_DSN          PostgreSQL DSN for the item ledger (may be Nakama's own database)
//	RAID_TOKEN_SECRET   HMAC secret shared with nothing outside the backend
//	LOCAL_RAID_SERVER   host:port of the local dedicated server (development allocator)
package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/heroiclabs/nakama-common/runtime"

	"github.com/Pwnzsolo/Lewter/backend/ledger"
	"github.com/Pwnzsolo/Lewter/backend/online"
)

const (
	loadoutCollection = "loadout"
	loadoutKey        = "current"
	// NotifyRaidAssigned is the notification code clients listen for after matchmaking.
	NotifyRaidAssigned = 100
)

type module struct{ svc *online.Service }

//nolint:deadcode // entry point looked up by Nakama
func InitModule(ctx context.Context, logger runtime.Logger, _ *sql.DB, _ runtime.NakamaModule, init runtime.Initializer) error {
	env, _ := ctx.Value(runtime.RUNTIME_CTX_ENV).(map[string]string)
	if env["LEDGER_DSN"] == "" || len(env["RAID_TOKEN_SECRET"]) < 16 {
		return errors.New("lewter: LEDGER_DSN and RAID_TOKEN_SECRET (16+ chars) must be set in runtime.env")
	}
	st, err := ledger.Open(ctx, env["LEDGER_DSN"])
	if err != nil {
		return fmt.Errorf("lewter: ledger: %w", err)
	}
	if err := st.Migrate(ctx); err != nil {
		return fmt.Errorf("lewter: migrate: %w", err)
	}
	alloc := &online.LocalAllocator{Address: env["LOCAL_RAID_SERVER"]}
	m := &module{svc: &online.Service{
		Ledger: st,
		Secret: []byte(env["RAID_TOKEN_SECRET"]),
		Alloc:  alloc,
	}}

	rpcs := map[string]func(context.Context, runtime.Logger, *sql.DB, runtime.NakamaModule, string) (string, error){
		// Player RPCs (require a session).
		"stash_get":   m.stashGet,
		"loadout_set": m.loadoutSet,
		// Raid server RPCs (server-to-server: http_key + raid token in payload).
		"raid_fetch_loadouts": m.s2s(m.raidFetchLoadouts),
		"raid_verify_join":    m.s2s(m.raidVerifyJoin),
		"raid_commit":         m.s2s(m.raidCommit),
		"raid_end":            m.s2s(m.raidEnd),
	}
	if env["DEV_MODE"] == "1" {
		// Lets a locally run dedicated server (or a test) pick up the raid token. Never enable in production.
		rpcs["dev_raid_token"] = m.s2s(func(_ context.Context, p []byte) (any, error) {
			var req struct {
				RaidID uuid.UUID `json:"raid_id"`
			}
			if err := json.Unmarshal(p, &req); err != nil {
				return nil, ledger.ErrBadRequest
			}
			tok, ok := alloc.Token(req.RaidID)
			if !ok {
				return nil, ledger.ErrRaidNotRunning
			}
			return map[string]string{"raid_token": tok}, nil
		})
		logger.Warn("DEV_MODE enabled: dev_raid_token RPC is exposed")
	}
	for id, fn := range rpcs {
		if err := init.RegisterRpc(id, fn); err != nil {
			return err
		}
	}
	if err := init.RegisterMatchmakerMatched(m.matched); err != nil {
		return err
	}
	logger.Info("lewter module loaded")
	return nil
}

func userID(ctx context.Context) (uuid.UUID, error) {
	s, _ := ctx.Value(runtime.RUNTIME_CTX_USER_ID).(string)
	id, err := uuid.Parse(s)
	if err != nil {
		return uuid.Nil, runtime.NewError("session required", 16) // UNAUTHENTICATED
	}
	return id, nil
}

func reply(v any) (string, error) {
	b, err := json.Marshal(v)
	return string(b), err
}

func toRuntimeErr(err error) error {
	switch {
	case err == nil:
		return nil
	case errors.Is(err, ledger.ErrBadToken):
		return runtime.NewError("invalid raid token", 16)
	case errors.Is(err, ledger.ErrNotOwned), errors.Is(err, ledger.ErrBadRequest):
		return runtime.NewError(err.Error(), 3) // INVALID_ARGUMENT
	case errors.Is(err, ledger.ErrAlreadyExtracted), errors.Is(err, ledger.ErrRaidNotRunning),
		errors.Is(err, ledger.ErrItemNotInRaid), errors.Is(err, ledger.ErrDuplicateItem), errors.Is(err, ledger.ErrNotInRaid):
		return runtime.NewError(err.Error(), 9) // FAILED_PRECONDITION
	}
	return runtime.NewError("internal error", 13)
}

// ---------------------------------------------------------------------------
// player RPCs

func (m *module) stashGet(ctx context.Context, logger runtime.Logger, _ *sql.DB, _ runtime.NakamaModule, _ string) (string, error) {
	uid, err := userID(ctx)
	if err != nil {
		return "", err
	}
	if err := m.svc.EnsureStarterKit(ctx, uid); err != nil {
		logger.Error("starter kit: %v", err)
		return "", toRuntimeErr(err)
	}
	items, err := m.svc.Stash(ctx, uid)
	if err != nil {
		return "", toRuntimeErr(err)
	}
	return reply(map[string]any{"items": items})
}

type loadoutReq struct {
	Items []uuid.UUID `json:"items"`
	Class string      `json:"class"`
}

func (m *module) loadoutSet(ctx context.Context, _ runtime.Logger, _ *sql.DB, nk runtime.NakamaModule, payload string) (string, error) {
	uid, err := userID(ctx)
	if err != nil {
		return "", err
	}
	var req loadoutReq
	if err := json.Unmarshal([]byte(payload), &req); err != nil {
		return "", runtime.NewError("bad payload", 3)
	}
	if err := m.svc.EnsureStarterKit(ctx, uid); err != nil {
		return "", toRuntimeErr(err)
	}
	if err := m.svc.ValidateLoadout(ctx, uid, req.Items); err != nil {
		return "", toRuntimeErr(err)
	}
	raw, _ := json.Marshal(req)
	if _, err := nk.StorageWrite(ctx, []*runtime.StorageWrite{{
		Collection: loadoutCollection, Key: loadoutKey, UserID: uid.String(), Value: string(raw),
		PermissionRead: 1, PermissionWrite: 0,
	}}); err != nil {
		return "", toRuntimeErr(err)
	}
	return reply(map[string]any{"ok": true, "items": len(req.Items)})
}

func (m *module) readLoadout(ctx context.Context, nk runtime.NakamaModule, uid uuid.UUID) []uuid.UUID {
	objs, err := nk.StorageRead(ctx, []*runtime.StorageRead{{Collection: loadoutCollection, Key: loadoutKey, UserID: uid.String()}})
	if err != nil || len(objs) == 0 {
		return nil
	}
	var req loadoutReq
	_ = json.Unmarshal([]byte(objs[0].Value), &req)
	return req.Items
}

// matched runs when Nakama's matchmaker forms a raid. Players are notified with their server and join ticket.
func (m *module) matched(ctx context.Context, logger runtime.Logger, _ *sql.DB, nk runtime.NakamaModule, entries []runtime.MatchmakerEntry) (string, error) {
	entrants := make([]online.Entrant, 0, len(entries))
	for _, e := range entries {
		uid, err := uuid.Parse(e.GetPresence().GetUserId())
		if err != nil {
			continue
		}
		entrants = append(entrants, online.Entrant{PlayerID: uid, PartyID: e.GetPartyId(), Loadout: m.readLoadout(ctx, nk, uid)})
	}
	asg, err := m.svc.MatchFound(ctx, entrants)
	if err != nil {
		logger.Error("match found: %v", err)
		return "", err
	}
	for _, a := range asg {
		content := map[string]any{
			"raid_id": a.RaidID.String(), "server_address": a.ServerAddress,
			"join_ticket": a.JoinTicket, "loadout_ok": a.LoadoutOK,
		}
		if err := nk.NotificationSend(ctx, a.PlayerID.String(), "raid_assigned", content, NotifyRaidAssigned, "", false); err != nil {
			logger.Warn("notify %s: %v", a.PlayerID, err)
		}
	}
	return "", nil
}

// ---------------------------------------------------------------------------
// server-to-server RPCs

type s2sFunc func(ctx context.Context, payload []byte) (any, error)

// s2s rejects calls made with a player session: these are only callable with the server http_key.
func (m *module) s2s(fn s2sFunc) func(context.Context, runtime.Logger, *sql.DB, runtime.NakamaModule, string) (string, error) {
	return func(ctx context.Context, logger runtime.Logger, _ *sql.DB, _ runtime.NakamaModule, payload string) (string, error) {
		if s, _ := ctx.Value(runtime.RUNTIME_CTX_USER_ID).(string); s != "" {
			return "", runtime.NewError("server-to-server only", 7) // PERMISSION_DENIED
		}
		out, err := fn(ctx, []byte(payload))
		if err != nil {
			logger.Warn("s2s: %v", err)
			return "", toRuntimeErr(err)
		}
		return reply(out)
	}
}

type tokenReq struct {
	RaidToken string `json:"raid_token"`
}

func (m *module) raidFetchLoadouts(ctx context.Context, p []byte) (any, error) {
	var req tokenReq
	if err := json.Unmarshal(p, &req); err != nil {
		return nil, ledger.ErrBadRequest
	}
	return m.svc.FetchLoadouts(ctx, req.RaidToken)
}

func (m *module) raidVerifyJoin(_ context.Context, p []byte) (any, error) {
	var req struct {
		RaidToken  string `json:"raid_token"`
		JoinTicket string `json:"join_ticket"`
	}
	if err := json.Unmarshal(p, &req); err != nil {
		return nil, ledger.ErrBadRequest
	}
	pid, err := m.svc.VerifyJoin(req.RaidToken, req.JoinTicket)
	if err != nil {
		return nil, err
	}
	return map[string]string{"player_id": pid.String()}, nil
}

func (m *module) raidCommit(ctx context.Context, p []byte) (any, error) {
	var req struct {
		RaidToken      string           `json:"raid_token"`
		PlayerID       uuid.UUID        `json:"player_id"`
		Carried        []uuid.UUID      `json:"carried"`
		Minted         []ledger.NewItem `json:"minted"`
		IdempotencyKey string           `json:"idempotency_key"`
	}
	if err := json.Unmarshal(p, &req); err != nil {
		return nil, ledger.ErrBadRequest
	}
	return m.svc.CommitExtraction(ctx, req.RaidToken, req.PlayerID, req.Carried, req.Minted, req.IdempotencyKey)
}

func (m *module) raidEnd(ctx context.Context, p []byte) (any, error) {
	var req struct {
		RaidToken string `json:"raid_token"`
		Failed    bool   `json:"failed"`
	}
	if err := json.Unmarshal(p, &req); err != nil {
		return nil, ledger.ErrBadRequest
	}
	n, err := m.svc.EndRaid(ctx, req.RaidToken, req.Failed)
	return map[string]any{"items": n, "at": time.Now().UTC()}, err
}
