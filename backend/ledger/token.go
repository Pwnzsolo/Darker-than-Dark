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
