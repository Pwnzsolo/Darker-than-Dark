package gamedata

import (
	"fmt"
	"strings"
)

// TrophyData is the trophy wall (Data/Town/trophies.csv), the seasons (Data/World/seasons.csv) and what they refer to.
type TrophyData struct {
	Trophies, Seasons, Dungeons, Enemies *Table
}

// LoadTrophies reads the trophies and seasons.
func LoadTrophies(dir string) (*TrophyData, error) {
	d := &TrophyData{}
	for _, f := range []struct {
		dst **Table
		rel string
	}{
		{&d.Trophies, "Town/trophies.csv"},
		{&d.Seasons, "World/seasons.csv"},
		{&d.Dungeons, "Raid/dungeons.csv"},
		{&d.Enemies, "Enemies/enemies.csv"},
	} {
		t, err := readTable(dir, f.rel)
		if err != nil {
			return nil, err
		}
		*f.dst = t
	}
	return d, nil
}

// maxTrophies: which ones a player has travels as one number (Core/Trophies.mask).
const maxTrophies = 31

var daysIn = [13]int{0, 31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}

// Validate checks that every trophy can be earned and shown, and that seasons have real dates.
func (d *TrophyData) Validate() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	seasons, dungeons, enemies := map[string]bool{}, map[string]bool{}, map[string]bool{}
	floors := 0
	for _, r := range d.Seasons.Rows {
		if r["id"] == "" || r["name"] == "" || seasons[r["id"]] {
			bad("seasons: %q needs its own id and a name", r["id"])
		}
		seasons[r["id"]] = true
		for _, end := range []string{"from", "to"} {
			m, day := r.Int(end+"_month"), r.Int(end+"_day")
			if m < 1 || m > 12 || day < 1 || day > daysIn[m] {
				bad("seasons: %s has no such %s date", r["id"], end)
			}
		}
	}
	for _, r := range d.Dungeons.Rows {
		dungeons[r["id"]] = true
		floors += r.Int("floors")
	}
	for _, r := range d.Enemies.Rows {
		enemies[r["id"]] = true
	}
	if n := len(d.Trophies.Rows); n > maxTrophies {
		bad("trophies: %d trophies, the wall's number holds %d", n, maxTrophies)
	}
	seen := map[string]bool{}
	for _, r := range d.Trophies.Rows {
		id, ref := r["id"], r["ref"]
		if seen[id] || !strings.HasPrefix(id, "cos_trophy_") {
			bad("trophies: %q needs its own id starting cos_trophy_", id)
		}
		seen[id] = true
		if r["name"] == "" || r["hint"] == "" || r.Int("count") < 1 {
			bad("trophies: %s needs a name, a hint and a count", id)
		}
		ok := true
		switch r["deed"] {
		case "extract":
			ok = dungeons[ref]
		case "floor":
			ok = r.Int("ref") >= 1 && r.Int("ref") <= floors
		case "kill":
			ok = enemies[ref]
		case "season":
			ok = seasons[ref]
		case "loot":
		case "narrow":
			ok = r.Int("count") <= 100
		default:
			bad("trophies: %s has unknown deed %q", id, r["deed"])
		}
		if !ok {
			bad("trophies: %s has a bad ref or count for %s", id, r["deed"])
		}
		kind, what, _ := strings.Cut(r["look"], ":")
		if (kind != "bust" && kind != "prop") || what == "" || (kind == "bust" && !enemies[what]) {
			bad("trophies: %s has a bad look %q", id, r["look"])
		}
		if r["finish"] != "gold" && r["finish"] != "own" {
			bad("trophies: %s has unknown finish %q", id, r["finish"])
		}
	}
	return errs
}
