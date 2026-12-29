package gamedata

import (
	"fmt"
	"strconv"
)

// PerilData is what makes a chest a gamble and what a shrine gives (Data/Raid/chest_perils.csv, shrines.csv).
type PerilData struct {
	Shrines, Chests, Enemies *Table
}

// LoadPerils reads the shrine and chest tables.
func LoadPerils(dir string) (*PerilData, error) {
	p := &PerilData{}
	for _, f := range []struct {
		dst **Table
		rel string
	}{{&p.Shrines, "Raid/shrines.csv"}, {&p.Chests, "Raid/chest_perils.csv"}, {&p.Enemies, "Enemies/enemies.csv"}} {
		t, err := readTable(dir, f.rel)
		if err != nil {
			return nil, err
		}
		*f.dst = t
	}
	return p, nil
}

var (
	shrineKinds = []string{"heal", "swift", "ward", "embers", "return"}
	chestPerils = []string{"none", "darts", "fire", "alarm", "mimic"}
)

// Validate checks that every kind the server knows is there once, and that every danger can be answered.
func (p *PerilData) Validate() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	seen := map[string]int{}
	for _, r := range p.Shrines.Rows {
		seen[r["kind"]]++
		if !set(shrineKinds...)[r["kind"]] {
			bad("shrines: %s has unknown kind %q", r["id"], r["kind"])
		}
		if r.Float("channel_s") <= 0 || r.Int("uses") < 1 || r.Int("per_floor") < 0 || r.Float("value") <= 0 {
			bad("shrines: %s needs a channel time, uses and a value", r["id"])
		}
		if _, err := strconv.ParseUint(r["color_hex"], 16, 32); err != nil || len(r["color_hex"]) != 6 {
			bad("shrines: %s has bad color_hex %q", r["id"], r["color_hex"])
		}
		if (r["kind"] == "heal" || r["kind"] == "return") && r.Float("value") > 100 {
			bad("shrines: %s gives a share of full health, want at most 100", r["id"])
		}
		if r["kind"] != "return" && r.Float("seconds") <= 0 {
			bad("shrines: %s needs to last some seconds", r["id"])
		}
	}
	for _, k := range shrineKinds {
		if seen[k] != 1 {
			bad("shrines: want exactly one %s, got %d", k, seen[k])
		}
	}

	seen = map[string]int{}
	small, large, safeSmall, safeLarge := 0, 0, 0, 0
	for _, r := range p.Chests.Rows {
		seen[r["id"]]++
		if !set(chestPerils...)[r["id"]] {
			bad("chest_perils: unknown id %q", r["id"])
		}
		if r.Int("weight_small") < 0 || r.Int("weight_large") < 0 {
			bad("chest_perils: %s has a negative weight", r["id"])
		}
		small += r.Int("weight_small")
		large += r.Int("weight_large")
		if r["id"] == "none" {
			safeSmall, safeLarge = r.Int("weight_small"), r.Int("weight_large")
			continue
		}
		if r["id"] != "mimic" && r.Float("reach_m") <= 0 { // its bite is an ordinary attack
			bad("chest_perils: %s needs a reach", r["id"])
		}
		if r.Float("damage") > 0 && r.Float("fuse_s") < 0.4 {
			bad("chest_perils: %s must give people 0.4 s to get away", r["id"])
		}
		// a full health bar always survives the worst chest (the weakest class has 80 or more)
		if total := r.Float("damage") + r.Float("over_time")*r.Float("over_time_s"); total > 40 {
			bad("chest_perils: %s does %.0f damage in all, want at most 40", r["id"], total)
		}
	}
	for _, k := range chestPerils {
		if seen[k] != 1 {
			bad("chest_perils: want exactly one %s, got %d", k, seen[k])
		}
	}
	if safeSmall*2 < small || safeLarge*2 < large {
		bad("chest_perils: at least half of all chests must be ordinary")
	}
	mimic := false
	for _, r := range p.Enemies.Rows {
		mimic = mimic || r["id"] == "en_mimic"
	}
	if !mimic {
		bad("chest_perils: enemies.csv has no en_mimic")
	}
	return errs
}
