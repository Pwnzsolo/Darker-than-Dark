package gamedata

import "testing"

func loadPerils(t *testing.T) *PerilData {
	p, err := LoadPerils("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	return p
}

func TestPerilsValidate(t *testing.T) {
	for _, e := range loadPerils(t).Validate() {
		t.Error(e)
	}
}

func TestPerilsValidatorCatchesUnfairChests(t *testing.T) {
	for col, v := range map[string]string{"fuse_s": "0.1", "damage": "90", "weight_small": "500"} {
		p := loadPerils(t)
		for _, r := range p.Chests.Rows {
			if r["id"] == "fire" {
				r[col] = v
			}
		}
		if len(p.Validate()) == 0 {
			t.Errorf("validator accepted a fire trap with %s = %s", col, v)
		}
	}
}

func TestPerilsValidatorWantsEveryShrine(t *testing.T) {
	p := loadPerils(t)
	for _, r := range p.Shrines.Rows {
		if r["kind"] == "return" {
			r["kind"] = "heal"
		}
	}
	if len(p.Validate()) == 0 {
		t.Fatal("validator accepted a dungeon without a Shrine of Return")
	}
}
