package gamedata

import (
	"fmt"
	"strconv"
)

// arrivalGap is the least time between one floor being gone and the next one starting to close, so whoever takes the
// stairs at the last moment still arrives in light.
const arrivalGap = 60

// ValidateDarkness checks the closing darkness (Data/Raid/darkness.csv): on every floor it only ever closes, ends at
// nothing, and starts once the floor above is gone.
func ValidateDarkness(t *Table) []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	layer, stage, end, radius := 0, 0, -arrivalGap, 0.0
	for _, r := range t.Rows {
		at := fmt.Sprintf("darkness: layer %s stage %s", r["layer"], r["stage"])
		from, to := r.Int("from_s"), r.Int("to_s")
		size, err := strconv.ParseFloat(r["radius_cells"], 64)
		if err != nil || size < 0 {
			bad("%s needs a radius of 0 or more", at)
		}
		if to <= from {
			bad("%s ends before it starts", at)
		}
		switch {
		case r.Int("layer") == layer && r.Int("stage") == stage+1:
			if from < end {
				bad("%s starts before the last one ends", at)
			}
			if size >= radius {
				bad("%s doesn't get smaller", at)
			}
		case r.Int("layer") == layer+1 && r.Int("stage") == 1:
			if layer > 0 && radius != 0 {
				bad("darkness: layer %d never closes fully", layer)
			}
			if from < end+arrivalGap {
				bad("%s starts less than %d s after the floor above is gone", at, arrivalGap)
			}
		default:
			bad("%s is out of order", at)
		}
		layer, stage, end, radius = r.Int("layer"), r.Int("stage"), to, size
	}
	if layer != 3 || radius != 0 {
		bad("darkness: want all three floors, each closing fully")
	}
	return errs
}

// LoadDarkness reads Data/Raid/darkness.csv.
func LoadDarkness(dir string) (*Table, error) { return readTable(dir, "Raid/darkness.csv") }
