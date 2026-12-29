package gamedata

import (
	"strings"
	"testing"
)

func wants(t *testing.T, errs []string, want string) {
	t.Helper()
	if want == "" {
		for _, e := range errs {
			t.Error(e)
		}
		return
	}
	if !strings.Contains(strings.Join(errs, "\n"), want) {
		t.Errorf("want an error about %q, got %v", want, errs)
	}
}

func TestDarkness(t *testing.T) {
	for _, c := range []struct {
		row              int
		col, value, want string
	}{
		{0, "stage", "1", ""},
		{1, "from_s", "300", "before the last one ends"},
		{1, "radius_cells", "4", "doesn't get smaller"},
		{2, "radius_cells", "1", "never closes fully"},
		{3, "from_s", "640", "after the floor above is gone"},
		{8, "radius_cells", "0.5", "each closing fully"},
	} {
		d, err := LoadDarkness("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		d.Rows[c.row][c.col] = c.value
		wants(t, ValidateDarkness(d), c.want)
	}
}

func TestBossMoves(t *testing.T) {
	d, err := Load("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct{ col, value, want string }{
		{"notes", "", ""},
		{"boss", "en_goblin", "is not a boss"},
		{"cast_s", "0.3", "warns for less"},
		{"kind", "dance", "unknown kind"},
		{"radius_m", "0", "needs a radius"},
		{"every_s", "0.5", "before it is over"},
	} {
		moves, err := LoadBossMoves("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		moves.Rows[0][c.col] = c.value
		wants(t, d.ValidateBosses(moves), c.want)
	}
}
