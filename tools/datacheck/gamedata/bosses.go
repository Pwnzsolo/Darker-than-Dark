package gamedata

import (
	"fmt"
	"strconv"
)

var bossKinds = set("slam", "rain", "blink", "ring", "summon", "rush", "wave", "mirror", "toss", "beam", "shell")

// ValidateBosses checks the special moves of the floor bosses (Data/Enemies/boss_moves.csv).
func (d *Data) ValidateBosses(moves *Table) []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	enemies, missiles := map[string]Row{}, map[string]bool{}
	for _, r := range d.Enemies.Rows {
		enemies[r["id"]] = r
	}
	for _, r := range d.Projectiles.Rows {
		missiles[r["id"]] = true
	}
	seen := map[string]bool{}
	for _, r := range moves.Rows {
		id := r["boss"] + "/" + r["move"]
		num := func(col string) float64 {
			v, err := strconv.ParseFloat(r[col], 64)
			if err != nil || v < 0 {
				bad("boss_moves: %s has a bad %s %q", id, col, r[col])
			}
			return v
		}
		if seen[id] {
			bad("boss_moves: %s is there twice", id)
		}
		seen[id] = true
		if e, ok := enemies[r["boss"]]; !ok || e["tier"] != "boss" {
			bad("boss_moves: %s is not a boss", r["boss"])
		}
		if !bossKinds[r["kind"]] {
			bad("boss_moves: %s has unknown kind %q", id, r["kind"])
		}
		// a child on a phone has to have time to see the circle and walk out of it
		if num("cast_s") < 0.8 {
			bad("boss_moves: %s warns for less than 0.8 s", id)
		}
		if num("every_s") <= num("cast_s") {
			bad("boss_moves: %s comes round before it is over", id)
		}
		if share := num("health_share"); share <= 0 || share > 1 {
			bad("boss_moves: %s needs a health share above 0 and up to 1", id)
		}
		num("first_s")
		num("expose_s")
		num("knock_s")
		seconds := num("time_s")
		calls := func() {
			if e, ok := enemies[r["ref"]]; !ok || e["tier"] != "basic" || count(r) < 1 {
				bad("boss_moves: %s must call at least one basic enemy, got %q", id, r["ref"])
			}
		}
		radius, damage := num("radius_m"), num("damage")
		num("count")
		switch r["kind"] {
		case "summon", "shell":
			calls()
		case "ring":
			if !missiles[r["ref"]] || count(r) < 1 || damage <= 0 {
				bad("boss_moves: %s needs a projectile, a count and damage", id)
			}
		default:
			if radius <= 0 || damage <= 0 {
				bad("boss_moves: %s needs a radius and damage", id)
			}
			if r["kind"] == "rain" && count(r) < 1 {
				bad("boss_moves: %s needs at least one wave", id)
			}
			if r["kind"] == "mirror" || r["kind"] == "toss" {
				calls()
			}
		}
		switch r["kind"] {
		case "rush", "wave", "mirror", "beam", "shell":
			if seconds <= 0 || count(r) < 1 {
				bad("boss_moves: %s needs a time and a count", id)
			}
		}
	}
	return errs
}

func count(r Row) float64 {
	v, _ := strconv.ParseFloat(r["count"], 64)
	return v
}

// LoadBossMoves reads Data/Enemies/boss_moves.csv.
func LoadBossMoves(dir string) (*Table, error) { return readTable(dir, "Enemies/boss_moves.csv") }
