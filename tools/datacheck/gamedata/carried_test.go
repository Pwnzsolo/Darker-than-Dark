package gamedata

import (
	"strings"
	"testing"
)

func TestCarriedValidatorCatchesBadData(t *testing.T) {
	template := func(id string) func(*Data) Row {
		return func(d *Data) Row { return d.TemplateByID[id] }
	}
	for _, c := range []struct {
		row                 func(*Data) Row
		column, value, want string
	}{
		{template("use_bandage"), "belt_stack", "99", "between 0 and stack_max"},
		{template("use_bandage"), "belt_stack", "0", "use_bandage needs a belt_stack"},
		{template("wpn_dirk"), "belt_stack", "1", "cannot go on a belt"},
		{template("use_door_key"), "stack_max", "5", "must not stack"},
		{func(d *Data) Row { return d.Consumables.Rows[0] }, "item", "use_healing_draught", "missing use_bandage"},
		{func(d *Data) Row { return d.Locks.Rows[0] }, "key", "use_torch", "needs a key"},
		{func(d *Data) Row { return d.Locks.Rows[0] }, "key", "use_door_key", "nothing opens with use_chest_key"},
		{func(d *Data) Row { return d.Bags.Rows[0] }, "buy", "yes", "must be 0 or 1"},
	} {
		d := load(t)
		c.row(d)[c.column] = c.value
		if got := strings.Join(d.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s = %s: want an error containing %q, got %q", c.column, c.value, c.want, got)
		}
	}
}
