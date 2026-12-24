package gamedata

import (
	"strings"
	"testing"
)

func loadLayout(t *testing.T) *LayoutData {
	t.Helper()
	l, err := LoadLayout("../../../Data")
	if err != nil {
		t.Fatal(err)
	}
	return l
}

func TestLayoutDataValidates(t *testing.T) {
	for _, e := range loadLayout(t).Validate() {
		t.Error(e)
	}
}

func TestLayoutValidatorCatchesBadData(t *testing.T) {
	for _, c := range []struct {
		name, want string
		edit       func(*LayoutData)
	}{
		{"unknown palette", "unknown palette", func(l *LayoutData) { l.Kinds.Rows[0]["themes"] = "disco" }},
		{"unknown enemy", "unknown enemy", func(l *LayoutData) { l.Monsters.Rows[0]["enemy"] = "en_nobody" }},
		{"missing rule", "missing cell_studs", func(l *LayoutData) { l.Rules.Rows[0]["param"] = "typo" }},
		{"doorway into chests", "reach the chests", func(l *LayoutData) {
			for _, r := range l.Rules.Rows {
				if r["param"] == "door_jitter" {
					r["value"] = "12"
				}
			}
		}},
	} {
		l := loadLayout(t)
		c.edit(l)
		if got := strings.Join(l.Validate(), "\n"); !strings.Contains(got, c.want) {
			t.Errorf("%s: want an error containing %q, got %q", c.name, c.want, got)
		}
	}
}
