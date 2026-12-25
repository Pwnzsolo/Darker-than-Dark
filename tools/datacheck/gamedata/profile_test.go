package gamedata

import (
	"strings"
	"testing"
)

func TestProfileRulesValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct{ column, value, want string }{
		{"param", "stash_width", "stash_w must be present"},
		{"value", "1", "too small for"},
	} {
		d, err := Load("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		d.ProfileRules.Rows[0][c.column] = c.value
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s = %s: want an error containing %q, got %q", c.column, c.value, c.want, got)
		}
	}
}

func TestLockOutlivesAMissedAutosave(t *testing.T) {
	d, err := Load("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	for _, r := range d.ProfileRules.Rows {
		if r["param"] == "lock_stale_s" {
			r["value"] = "100"
		}
	}
	if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, "missed autosave") {
		t.Errorf("a short lock_stale_s passed: %q", got)
	}
}
