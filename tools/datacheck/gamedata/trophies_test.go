package gamedata

import "testing"

func TestTrophyDataValidates(t *testing.T) {
	d, err := LoadTrophies("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	for _, e := range d.Validate() {
		t.Error(e)
	}
}

func TestTrophyValidatorCatchesMistakes(t *testing.T) {
	for _, c := range []struct{ id, col, v string }{
		{"cos_trophy_cellar", "ref", "attic"},
		{"cos_trophy_goblins", "ref", "9"},
		{"cos_trophy_troll", "ref", "en_nobody"},
		{"cos_trophy_troll", "look", "bust:en_nobody"},
		{"cos_trophy_troll", "id", "trophy"},
		{"cos_trophy_halloween", "ref", "easter"},
		{"cos_trophy_rich", "deed", "dance"},
	} {
		d, _ := LoadTrophies("../../../Data")
		for _, r := range d.Trophies.Rows {
			if r["id"] == c.id {
				r[c.col] = c.v
			}
		}
		if len(d.Validate()) == 0 {
			t.Errorf("validator accepted %s %s = %s", c.id, c.col, c.v)
		}
	}
	d, _ := LoadTrophies("../../../Data")
	d.Seasons.Rows[0]["to_day"] = "31"
	if len(d.Validate()) == 0 {
		t.Error("validator accepted 31 November")
	}
}
