package gamedata

import (
	"strings"
	"testing"
)

func TestProgressionValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct {
		table               func(*Data) *Table
		row                 int
		column, value, want string
	}{
		{func(d *Data) *Table { return d.XpCurve }, 5, "xp_to_next", "10", "needs less XP than the level before"},
		{func(d *Data) *Table { return d.XpCurve }, 14, "xp_to_next", "10", "last level needs xp_to_next 0"},
		{func(d *Data) *Table { return d.XpCurve }, 3, "level", "9", "row 4 is level 9"},
		{func(d *Data) *Table { return d.XpRules }, 0, "value", "20", "dying must give less XP"},
		{func(d *Data) *Table { return d.XpRules }, 0, "param", "extract", "extraction_xp must be"},
		{func(d *Data) *Table { return d.Unlocks }, 0, "unlock", "mag_kindle", "warrior has no ability or perk"},
		{func(d *Data) *Table { return d.Unlocks }, 0, "unlock", "war_brace", "war_brace is listed twice"},
		{func(d *Data) *Table { return d.Unlocks }, 0, "unlock", "war_brace", "war_hold_the_line never opens"},
		{func(d *Data) *Table { return d.Unlocks }, 0, "level", "3", "warrior must start with its signature"},
		{func(d *Data) *Table { return d.Unlocks }, 9, "level", "4", "opens 0 things at level 3"},
		{func(d *Data) *Table { return d.Classes }, 0, "ability_slots", "5", "a new warrior cannot fill every slot"},
		{func(d *Data) *Table { return d.Abilities }, 6, "cost_resource", "stamina", "war_standfast is an ultimate"},
		{func(d *Data) *Table { return d.Abilities }, 6, "slot", "ability", "warrior has 7 abilities"},
		{func(d *Data) *Table { return d.Abilities }, 6, "slot", "ult", "invalid slot"},
		{func(d *Data) *Table { return d.ProfileRules }, 2, "value", "20", "has 15 levels, want 20"},
	} {
		d, err := Load("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		c.table(d).Rows[c.row][c.column] = c.value
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s = %s: want an error containing %q, got %q", c.column, c.value, c.want, got)
		}
	}
}
