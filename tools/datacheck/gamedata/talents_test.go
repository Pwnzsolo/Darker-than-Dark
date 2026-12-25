package gamedata

import (
	"strings"
	"testing"
)

func TestTalentValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct {
		table               func(*Data) *Table
		id                  string
		column, value, want string
	}{
		{func(d *Data) *Table { return d.Talents }, "war_hook_long", "ability", "mag_blink", "which warrior doesn't have"},
		{func(d *Data) *Table { return d.Talents }, "war_hook_long", "ability", "war_leap", "war_leap has 3 talents, want 2"},
		{func(d *Data) *Table { return d.Talents }, "war_blood_rush", "stat", "luck", "stat nothing reads"},
		{func(d *Data) *Table { return d.Talents }, "war_blood_rush", "stat", "", "war_blood_rush does nothing"},
		{func(d *Data) *Table { return d.TalentEffects }, "rng_rain_pin", "stat", "root", "which rng_black_rain doesn't do"},
		{func(d *Data) *Table { return d.TalentEffects }, "war_bar_slam", "op", "more", "invalid op"},
		{func(d *Data) *Table { return d.TalentEffects }, "rog_vault_kick", "duration_s", "2.5", "at most 2 s"},
	} {
		d, err := Load("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		for _, r := range c.table(d).Rows {
			if r["id"] == c.id || r["talent"] == c.id {
				r[c.column] = c.value
				break
			}
		}
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s %s = %s: want an error containing %q, got %q", c.id, c.column, c.value, c.want, got)
		}
	}
}
