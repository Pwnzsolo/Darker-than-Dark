package gamedata

import "fmt"

// ValidatePressure checks how hard the monsters of each floor press a player (Data/Enemies/floor_pressure.csv).
// Every floor of every dungeon needs a row, and nobody may be left without monsters to fight.
func ValidatePressure(rows, dungeons *Table) []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	seen := map[int]bool{}
	for _, r := range rows.Rows {
		f := r.Int("floor")
		if seen[f] {
			bad("floor_pressure: floor %d is there twice", f)
		}
		seen[f] = true
		if r.Int("attackers") < 1 {
			bad("floor_pressure: floor %d lets nobody attack", f)
		}
		if g := r.Float("blow_gap_s"); g < 0 || g > 2 {
			bad("floor_pressure: floor %d has a bad blow_gap_s", f)
		}
		if g := r.Float("first_blow_s"); g < 0 || g > 2 {
			bad("floor_pressure: floor %d has a bad first_blow_s", f)
		}
		if m := r.Float("windup_mult"); m < 1 || m > 2 {
			bad("floor_pressure: floor %d needs a windup_mult from 1 to 2", f)
		}
		if m := r.Float("strike_speed"); m <= 0 || m > 1 {
			bad("floor_pressure: floor %d needs a strike_speed above 0 and up to 1", f)
		}
		// below 0.65 it could miss somebody who stands still at the distance it strikes from
		if m := r.Float("reach_mult"); m < 0.65 || m > 1 {
			bad("floor_pressure: floor %d needs a reach_mult from 0.65 to 1", f)
		}
		for _, col := range []string{"entrance_pack", "pack_max", "room_max"} {
			if r.Int(col) < 0 {
				bad("floor_pressure: floor %d has a bad %s", f, col)
			}
		}
	}
	for _, d := range dungeons.Rows {
		for i := 0; i < d.Int("floors"); i++ {
			if f := d.Int("first_floor") + i; !seen[f] {
				bad("floor_pressure: floor %d of %s has no row", f, d["id"])
			}
		}
	}
	return errs
}

// LoadPressure reads Data/Enemies/floor_pressure.csv.
func LoadPressure(dir string) (*Table, error) { return readTable(dir, "Enemies/floor_pressure.csv") }

// LoadDungeonRows reads Data/Raid/dungeons.csv, for which floors there are.
func LoadDungeonRows(dir string) (*Table, error) { return readTable(dir, "Raid/dungeons.csv") }
