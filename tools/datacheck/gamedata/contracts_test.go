package gamedata

import (
	"strings"
	"testing"
)

func TestContractValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct {
		table               func(*Data) *Table
		column, value, want string
	}{
		{func(d *Data) *Table { return d.Contracts }, "target", "use_nothing", "bad kind, target"},
		{func(d *Data) *Table { return d.Contracts }, "kind", "dance", "bad kind, target"},
		{func(d *Data) *Table { return d.Contracts }, "guild", "bakers", "unknown guild"},
		{func(d *Data) *Table { return d.Contracts }, "gold", "0", "needs a count"},
		{func(d *Data) *Table { return d.Contracts }, "min_rank", "9", "a rank that exists"},
		{func(d *Data) *Table { return d.Contracts }, "needs_layer", "2", "at least 3 contracts"},
		{func(d *Data) *Table { return d.Guilds }, "merchant", "baker", "a merchant of its own"},
		{func(d *Data) *Table { return d.Quests }, "step", "2", "the next step"},
		{func(d *Data) *Table { return d.Quests }, "target", "use_nothing", "bad kind, target"},
		{func(d *Data) *Table { return d.Stock }, "min_rank", "3", "need less trust"},
		{func(d *Data) *Table { return d.GuildRanks }, "recipe", "craft_cake", "unknown recipe"},
		{func(d *Data) *Table { return d.GuildRanks }, "title", "title_lamplit", "cos_title_"},
		{func(d *Data) *Table { return d.GuildRanks }, "rep", "500", "need more reputation"},
	} {
		d, err := Load("../../../Data")
		if err != nil {
			t.Fatal(err)
		}
		c.table(d).Rows[0][c.column] = c.value
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s = %s: want an error containing %q, got %q", c.column, c.value, c.want, got)
		}
	}
}
