package main

// End-to-end test against a running Nakama with this module loaded (DEV_MODE=1).
//   NAKAMA_URL=http://127.0.0.1:7350 NAKAMA_SERVER_KEY=dev-server-key NAKAMA_HTTP_KEY=dev-http-key go test -run Integration -v
// The matchmaker must be configured to form 3-player matches quickly (matchmaker.interval_sec: 1).

import (
	"bytes"
	"encoding/json"
	"io"
	"net/http"
	"net/url"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/gorilla/websocket"
)

type client struct {
	t     *testing.T
	base  string
	token string
}

func env(t *testing.T, k string) string {
	v := os.Getenv(k)
	if v == "" {
		t.Skipf("%s not set", k)
	}
	return v
}

func authDevice(t *testing.T, base, serverKey string) *client {
	body, _ := json.Marshal(map[string]string{"id": "dev-" + uuid.NewString()})
	req, _ := http.NewRequest("POST", base+"/v2/account/authenticate/device?create=true", bytes.NewReader(body))
	req.SetBasicAuth(serverKey, "")
	var out struct{ Token string }
	do(t, req, &out)
	return &client{t: t, base: base, token: out.Token}
}

func do(t *testing.T, req *http.Request, out any) int {
	t.Helper()
	req.Header.Set("Content-Type", "application/json")
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	defer resp.Body.Close()
	raw, _ := io.ReadAll(resp.Body)
	if resp.StatusCode == 200 && out != nil {
		if err := json.Unmarshal(raw, out); err != nil {
			t.Fatalf("decode %s: %v", raw, err)
		}
	}
	if resp.StatusCode != 200 && out != nil {
		t.Logf("HTTP %d: %s", resp.StatusCode, raw)
	}
	return resp.StatusCode
}

// rpc calls a player RPC with the session token. Payload is sent raw (unwrap).
func (c *client) rpc(id string, payload any, out any) int {
	b, _ := json.Marshal(payload)
	req, _ := http.NewRequest("POST", c.base+"/v2/rpc/"+id+"?unwrap=true", bytes.NewReader(b))
	req.Header.Set("Authorization", "Bearer "+c.token)
	return do(c.t, req, out)
}

func s2s(t *testing.T, base, httpKey, id string, payload any, out any) int {
	b, _ := json.Marshal(payload)
	req, _ := http.NewRequest("POST", base+"/v2/rpc/"+id+"?unwrap=true&http_key="+url.QueryEscape(httpKey), bytes.NewReader(b))
	return do(t, req, out)
}

type item struct {
	ItemID     uuid.UUID `json:"item_id"`
	TemplateID string    `json:"template_id"`
}

type assignment struct {
	RaidID        string `json:"raid_id"`
	ServerAddress string `json:"server_address"`
	JoinTicket    string `json:"join_ticket"`
	LoadoutOK     bool   `json:"loadout_ok"`
}

// queue opens a realtime socket, joins the matchmaker and returns a channel that receives the raid assignment.
func (c *client) queue() chan assignment {
	u := strings.Replace(c.base, "http", "ws", 1) + "/ws?format=json&token=" + c.token
	ws, _, err := websocket.DefaultDialer.Dial(u, nil)
	if err != nil {
		c.t.Fatal(err)
	}
	ch := make(chan assignment, 1)
	go func() {
		defer ws.Close()
		for {
			var msg struct {
				Notifications *struct {
					Notifications []struct {
						Subject string
						Content string
					}
				}
			}
			if err := ws.ReadJSON(&msg); err != nil {
				return
			}
			if msg.Notifications != nil {
				for _, n := range msg.Notifications.Notifications {
					if n.Subject == "raid_assigned" {
						var a assignment
						_ = json.Unmarshal([]byte(n.Content), &a)
						ch <- a
						return
					}
				}
			}
		}
	}()
	add := map[string]any{"cid": "1", "matchmaker_add": map[string]any{"min_count": 3, "max_count": 3, "query": "*"}}
	if err := ws.WriteJSON(add); err != nil {
		c.t.Fatal(err)
	}
	return ch
}

func TestIntegrationRaidLoop(t *testing.T) {
	base, serverKey, httpKey := env(t, "NAKAMA_URL"), env(t, "NAKAMA_SERVER_KEY"), env(t, "NAKAMA_HTTP_KEY")
	players := []*client{authDevice(t, base, serverKey), authDevice(t, base, serverKey), authDevice(t, base, serverKey)}

	stashes := make([][]item, 3)
	for i, p := range players {
		var out struct{ Items []item }
		if code := p.rpc("stash_get", map[string]any{}, &out); code != 200 || len(out.Items) == 0 {
			t.Fatalf("stash_get player %d: HTTP %d, %d items", i, code, len(out.Items))
		}
		stashes[i] = out.Items
	}
	// Player 0 tries to bring player 1's item: rejected.
	if code := players[0].rpc("loadout_set", map[string]any{"items": []uuid.UUID{stashes[1][0].ItemID}}, &struct{}{}); code == 200 {
		t.Fatal("loadout with another player's item accepted")
	}
	for i, p := range players {
		ids := []uuid.UUID{stashes[i][0].ItemID, stashes[i][1].ItemID, stashes[i][2].ItemID}
		if code := p.rpc("loadout_set", map[string]any{"items": ids, "class": "warrior"}, &struct{}{}); code != 200 {
			t.Fatalf("loadout_set %d: HTTP %d", i, code)
		}
	}
	// Players may not call server-to-server RPCs.
	if code := players[0].rpc("raid_end", map[string]any{"raid_token": "x"}, &struct{}{}); code == 200 {
		t.Fatal("player called a server-only RPC")
	}

	chans := []chan assignment{players[0].queue(), players[1].queue(), players[2].queue()}
	asg := make([]assignment, 3)
	for i, ch := range chans {
		select {
		case asg[i] = <-ch:
		case <-time.After(30 * time.Second):
			t.Fatalf("player %d never got a raid assignment", i)
		}
	}
	if asg[0].RaidID == "" || asg[0].RaidID != asg[1].RaidID || asg[1].RaidID != asg[2].RaidID || !asg[0].LoadoutOK {
		t.Fatalf("bad assignments: %+v", asg)
	}

	// The dedicated server picks up its token and the loadouts.
	var tok struct {
		RaidToken string `json:"raid_token"`
	}
	if code := s2s(t, base, httpKey, "dev_raid_token", map[string]string{"raid_id": asg[0].RaidID}, &tok); code != 200 {
		t.Fatalf("dev_raid_token HTTP %d", code)
	}
	var loadouts map[string][]item
	if code := s2s(t, base, httpKey, "raid_fetch_loadouts", map[string]string{"raid_token": tok.RaidToken}, &loadouts); code != 200 || len(loadouts) != 3 {
		t.Fatalf("fetch loadouts HTTP %d: %v", code, loadouts)
	}
	var join struct {
		PlayerID string `json:"player_id"`
	}
	if code := s2s(t, base, httpKey, "raid_verify_join", map[string]string{"raid_token": tok.RaidToken, "join_ticket": asg[0].JoinTicket}, &join); code != 200 || join.PlayerID == "" {
		t.Fatalf("verify join HTTP %d", code)
	}
	p0 := join.PlayerID
	_ = s2s(t, base, httpKey, "raid_verify_join", map[string]string{"raid_token": tok.RaidToken, "join_ticket": asg[1].JoinTicket}, &join)
	p1 := join.PlayerID

	// Player 0 kills player 1, takes all their gear plus a found item, and extracts. Others die.
	var carried []uuid.UUID
	for _, it := range append(loadouts[p0], loadouts[p1]...) {
		carried = append(carried, it.ItemID)
	}
	commit := map[string]any{
		"raid_token": tok.RaidToken, "player_id": p0, "carried": carried, "idempotency_key": "extract-" + p0,
		"minted": []map[string]any{{"item_id": uuid.Must(uuid.NewV7()), "template_id": "val_reliquary", "rarity": 1, "quantity": 1}},
	}
	var res struct{ Stashed, Minted int }
	for i := 0; i < 2; i++ { // second call is a network retry: same result, no double grant
		if code := s2s(t, base, httpKey, "raid_commit", commit, &res); code != 200 || res.Stashed != 6 || res.Minted != 1 {
			t.Fatalf("commit attempt %d: HTTP %d %+v", i, code, res)
		}
	}
	var end struct{ Items int }
	if code := s2s(t, base, httpKey, "raid_end", map[string]any{"raid_token": tok.RaidToken}, &end); code != 200 || end.Items != 3 {
		t.Fatalf("raid_end HTTP %d destroyed %d (want 3)", code, end.Items)
	}

	counts := make([]int, 3)
	for i, p := range players {
		var out struct{ Items []item }
		p.rpc("stash_get", map[string]any{}, &out)
		counts[i] = len(out.Items)
	}
	k := len(stashes[0])
	// One of the three is p0 (+3 from p1 +1 found), one is p1 (-3), one died (-3).
	got := map[int]int{}
	for _, c := range counts {
		got[c-k]++
	}
	if got[4] != 1 || got[-3] != 2 {
		t.Fatalf("stash deltas wrong: counts=%v starter=%d", counts, k)
	}
}
