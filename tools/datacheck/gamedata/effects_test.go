package gamedata

import (
	"strings"
	"testing"
)

func TestEffectsValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct{ name, stat, column, value, want string }{
		{"unknown ability", "root", "ability", "rng_nothing", "unknown ability"},
		{"long lockdown", "root", "duration_s", "3", "for more than 2 s"},
		{"endless buff", "ambush_pct", "duration_s", "0", "needs a duration"},
		{"trap effect that never triggers", "root", "when", "cast", "is a trap"},
	} {
		d, err := Load("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		for _, e := range d.Effects.Rows {
			if e["stat"] == c.stat {
				e[c.column] = c.value
			}
		}
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s: want an error containing %q, got %q", c.name, c.want, got)
		}
	}
}
