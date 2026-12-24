package gamedata

import (
	"strings"
	"testing"
)

func TestProjectileValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct{ column, value, want string }{
		{"id", "pebble", "missing arrow"},
		{"speed_mps", "0", "positive speed"},
		{"speed_mps", "5", "drops more than"},
		{"gravity_mps2", "-1", "negative gravity"},
	} {
		d, err := Load("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		d.Projectiles.Rows[0][c.column] = c.value
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s = %s: want an error containing %q, got %q", c.column, c.value, c.want, got)
		}
	}
}
