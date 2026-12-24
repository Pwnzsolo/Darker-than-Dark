package gamedata

import (
	"fmt"
	"math"
)

// ancestryCaps lists the stats an ancestry may change and the most a full (100%) lineage may give.
// Bonuses are small sidegrades (D-034), so nothing that raises damage or health is on the list.
var ancestryCaps = map[string]float64{
	"burn_taken_pct": -30, "footstep_noise_pct": -20, "stagger_taken_pct": -15,
	"dark_vision": 1.5, "bandage_speed_pct": 25, "carry_capacity_kg": 5,
}

var lookKinds = set("ears", "horns", "markings", "eyes", "hair")

// validateAncestry checks ancestries.csv and ancestry_looks.csv (Core/Ancestry).
func (d *Data) validateAncestry() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	ids, stats := map[string]bool{}, map[string]bool{}
	for _, r := range d.Ancestries.Rows {
		id, stat, v := r["id"], r["stat"], r.Float("value")
		if ids[id] || stats[stat] {
			bad("ancestries: %s repeats an id or stat", id)
		}
		ids[id], stats[stat] = true, true
		limit, ok := ancestryCaps[stat]
		if !ok {
			bad("ancestries: %s may not change %q", id, stat)
		} else if v == 0 || (v > 0) != (limit > 0) || math.Abs(v) > math.Abs(limit) {
			bad("ancestries: %s %s must be between 0 and %g", id, stat, limit)
		}
	}
	if !ids["hearthkin"] {
		bad("ancestries: hearthkin is the default and must exist")
	}
	free, looks := map[string]int{}, map[string]bool{}
	for _, r := range d.AncestryLooks.Rows {
		id := r["id"]
		if looks[id] {
			bad("ancestry_looks: duplicate id %s", id)
		}
		looks[id] = true
		if !ids[r["ancestry"]] || !lookKinds[r["kind"]] {
			bad("ancestry_looks: %s has an unknown ancestry or kind", id)
		}
		switch r["tier"] {
		case "free":
			free[r["ancestry"]]++
		case "premium":
		default:
			bad("ancestry_looks: %s tier must be free or premium", id)
		}
	}
	for id := range ids {
		if free[id] < 3 {
			bad("ancestry_looks: %s needs at least 3 free options", id)
		}
	}
	return errs
}
