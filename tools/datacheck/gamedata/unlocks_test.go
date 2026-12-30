package gamedata

import "testing"

func TestUnlockDataValidates(t *testing.T) {
	d, err := LoadUnlocks("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	for _, e := range d.Validate() {
		t.Error(e)
	}
}

func TestUnlockValidatorCatchesMistakes(t *testing.T) {
	for _, c := range []struct{ id, col, v string }{
		{"mage", "count", "21"},
		{"mage", "ref", "mage"},
		{"mage", "class", "wizard"},
		{"paladin", "count", "99"},
		{"paladin", "ref", "nobody"},
		{"necromancer", "ref", "en_nobody"},
		{"rogue", "deed", "dance"},
		{"rogue", "how", ""},
		{"warrior", "deed", "loot"},
	} {
		d, _ := LoadUnlocks("../../../Data")
		for _, r := range d.Unlocks.Rows {
			if r["class"] == c.id {
				r[c.col] = c.v
			}
		}
		if len(d.Validate()) == 0 {
			t.Errorf("validator accepted %s %s = %q", c.id, c.col, c.v)
		}
	}
}
