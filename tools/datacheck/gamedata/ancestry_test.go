package gamedata

import (
	"strings"
	"testing"
)

func TestAncestryValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct {
		looks               bool
		column, value, want string
	}{
		{false, "stat", "physical_damage_pct", "may not change"},
		{false, "value", "-80", "must be between"},
		{false, "value", "10", "must be between"},
		{false, "id", "fenwalker", "repeats an id"},
		{true, "tier", "gold", "free or premium"},
		{true, "tier", "premium", "at least 3 free"},
		{true, "kind", "wings", "unknown ancestry or kind"},
	} {
		d, err := Load("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		table := d.Ancestries
		if c.looks {
			table = d.AncestryLooks
		}
		table.Rows[0][c.column] = c.value
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s = %s: want an error containing %q, got %q", c.column, c.value, c.want, got)
		}
	}
}
