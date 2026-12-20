package ledger

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"fmt"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
)

// ErrBadToken is returned for any invalid, forged or expired raid token.
var ErrBadToken = errors.New("ledger: invalid raid token")

// SignRaidToken issues the short-lived credential a raid server uses to commit results for its own raid.
// Format: <raid_id>.<expiry_unix>.<base64url(hmac_sha256(secret, raid_id "." expiry))>
func SignRaidToken(secret []byte, raidID uuid.UUID, expires time.Time) string {
	payload := fmt.Sprintf("%s.%d", raidID, expires.Unix())
	return payload + "." + mac(secret, payload)
}

// VerifyRaidToken checks signature and expiry and returns the raid the token is bound to.
func VerifyRaidToken(secret []byte, token string, now time.Time) (uuid.UUID, error) {
	parts := strings.Split(token, ".")
	if len(parts) != 3 {
		return uuid.Nil, ErrBadToken
	}
	payload := parts[0] + "." + parts[1]
	if !hmac.Equal([]byte(mac(secret, payload)), []byte(parts[2])) {
		return uuid.Nil, ErrBadToken
	}
	exp, err := strconv.ParseInt(parts[1], 10, 64)
	if err != nil || now.Unix() > exp {
		return uuid.Nil, ErrBadToken
	}
	id, err := uuid.Parse(parts[0])
	if err != nil {
		return uuid.Nil, ErrBadToken
	}
	return id, nil
}

func mac(secret []byte, payload string) string {
	h := hmac.New(sha256.New, secret)
	h.Write([]byte(payload))
	return base64.RawURLEncoding.EncodeToString(h.Sum(nil))
}

// SignPlayerTicket issues the join ticket a client presents to its raid server, binding player to raid.
func SignPlayerTicket(secret []byte, raidID, playerID uuid.UUID, expires time.Time) string {
	payload := fmt.Sprintf("%s.%s.%d", raidID, playerID, expires.Unix())
	return payload + "." + mac(secret, "ticket:"+payload)
}

// VerifyPlayerTicket checks a join ticket and returns the raid and player it is bound to.
func VerifyPlayerTicket(secret []byte, ticket string, now time.Time) (raidID, playerID uuid.UUID, err error) {
	parts := strings.Split(ticket, ".")
	if len(parts) != 4 {
		return uuid.Nil, uuid.Nil, ErrBadToken
	}
	payload := strings.Join(parts[:3], ".")
	if !hmac.Equal([]byte(mac(secret, "ticket:"+payload)), []byte(parts[3])) {
		return uuid.Nil, uuid.Nil, ErrBadToken
	}
	exp, perr := strconv.ParseInt(parts[2], 10, 64)
	if perr != nil || now.Unix() > exp {
		return uuid.Nil, uuid.Nil, ErrBadToken
	}
	r, e1 := uuid.Parse(parts[0])
	p, e2 := uuid.Parse(parts[1])
	if e1 != nil || e2 != nil {
		return uuid.Nil, uuid.Nil, ErrBadToken
	}
	return r, p, nil
}
