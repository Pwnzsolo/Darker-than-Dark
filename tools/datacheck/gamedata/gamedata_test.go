package gamedata

import "testing"

func load(t *testing.T) *Data {
	t.Helper()
	d, err := Load("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	return d
}

func TestDataValidates(t *testing.T) {
	for _, e := range load(t).Validate() {
		t.Error(e)
	}
}

// Design targets for the loot curve. If a data change breaks these, either the change is wrong
// or the target is: update docs/DECISION_LOG.md when changing a target.
func TestLootCurveTargets(t *testing.T) {
	d := load(t)
	const n = 3000
	var prev LayerStats
	for layer := 1; layer <= 3; layer++ {
		s := d.SimulateLayer(int64(layer), layer, n)
		if layer > 1 && s.AvgValue <= prev.AvgValue*1.25 {
			t.Errorf("layer %d value %.0f should be >25%% above layer %d (%.0f): deeper must pay more", layer, s.AvgValue, layer-1, prev.AvgValue)
		}
		prev = s
		switch layer {
		case 1:
			if s.RarityPerRun[5] > 0.25 {
				t.Errorf("layer 1 legendaries per clear %.2f > 0.25: too generous near the surface", s.RarityPerRun[5])
			}
		case 3:
			if s.RarityPerRun[5] < 0.3 || s.RarityPerRun[5] > 2.0 {
				t.Errorf("layer 3 legendaries per clear %.2f outside [0.3, 2.0]", s.RarityPerRun[5])
			}
		}
		// A full clear should not fit in a pack without choices: carrying everything must exceed ~25 kg.
		if s.AvgWeightKg < 25 {
			t.Errorf("layer %d full clear weighs %.1f kg: loot should force carry decisions", layer, s.AvgWeightKg)
		}
	}
	boss := d.SourceAvgValue(1, "lt_abbess", "boss", 3, n)
	elite := d.SourceAvgValue(2, "lt_bulwark", "monster_elite", 3, n)
	basic := d.SourceAvgValue(3, "lt_hollowed", "monster_basic", 3, n)
	if !(boss > 3*elite && elite > 3*basic) {
		t.Errorf("source value ladder broken: boss %.0f, elite %.0f, basic %.0f (each tier should be >3x the next)", boss, elite, basic)
	}
}

func TestEquipRules(t *testing.T) {
	d := load(t)
	class := map[string]Row{}
	for _, c := range d.Classes.Rows {
		class[c["id"]] = c
	}
	cases := []struct {
		class, item string
		want        bool
	}{
		{"warrior", "arm_breastplate", true},
		{"mage", "arm_breastplate", false},
		{"mage", "arm_leather_jerkin", false},
		{"rogue", "arm_leather_jerkin", true},
		{"ranger", "arm_hauberk", true},
		{"rogue", "arm_hauberk", false},
		{"mage", "wpn_ash_staff", true},
		{"warrior", "wpn_short_bow", false},
		{"rogue", "wpn_arming_sword", true},
		{"mage", "jwl_signet", true},
	}
	for _, c := range cases {
		if got := d.CanEquip(class[c.class], d.TemplateByID[c.item]); got != c.want {
			t.Errorf("%s equip %s = %v, want %v", c.class, c.item, got, c.want)
		}
	}
}

func TestValidatorCatchesBrokenClassData(t *testing.T) {
	d := load(t)
	d.Classes.Rows[0]["might"] = "99"                     // breaks attribute budget
	d.Abilities.Rows[0]["signature"] = "0"                // warrior loses its signature
	d.TemplateByID["arm_breastplate"]["classes"] = "mage" // mage can't wear plate
	errs := d.Validate()
	want := []string{"attributes sum", "signature abilities", "cannot be equipped by any class"}
	for _, w := range want {
		found := false
		for _, e := range errs {
			if contains(e, w) {
				found = true
			}
		}
		if !found {
			t.Errorf("validator did not report %q; got %v", w, errs)
		}
	}
}

func contains(s, sub string) bool {
	for i := 0; i+len(sub) <= len(s); i++ {
		if s[i:i+len(sub)] == sub {
			return true
		}
	}
	return false
}

func TestLuauString(t *testing.T) {
	cases := map[string]string{`plain`: `"plain"`, `a"b`: `"a\"b"`, "Saint’s": `"Saint\u{2019}s"`}
	for in, want := range cases {
		if got := luauString(in); got != want {
			t.Errorf("luauString(%q) = %s, want %s", in, got, want)
		}
	}
}
