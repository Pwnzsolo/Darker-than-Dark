package gamedata

import (
	"strings"
	"testing"
)

func TestTownValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct {
		table               func(*Data) *Table
		column, value, want string
	}{
		{func(d *Data) *Table { return d.Merchants }, "sell_cut", "1.3", "must buy for less"},
		{func(d *Data) *Table { return d.Merchants }, "buys", "materials", "nobody buys family"},
		{func(d *Data) *Table { return d.Stock }, "ref", "use_nothing", "unknown item"},
		{func(d *Data) *Table { return d.Stock }, "rarity", "4", "better than Fine"},
		{func(d *Data) *Table { return d.Recipes }, "gold", "0", "which makes gold"},
		{func(d *Data) *Table { return d.Recipes }, "gold", "50", "more than buying it"},
		{func(d *Data) *Table { return d.Recipes }, "inputs", "mat_linen", "bad input"},
		{func(d *Data) *Table { return d.Recipes }, "inputs", "val_murk_crystal:1", "nobody sells"},
		{func(d *Data) *Table { return d.TownRules }, "param", "restock", "restock_s must be present"},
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
