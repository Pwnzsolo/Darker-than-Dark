package gamedata

import "fmt"

// validateProfileRules checks the limits Core/Profile.luau reads, and that the stash can hold any item.
func (d *Data) validateProfileRules() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	p := map[string]int{}
	for _, r := range d.ProfileRules.Rows {
		p[r["param"]] = r.Int("value")
	}
	for _, k := range []string{"stash_w", "stash_h", "max_level", "max_gold", "max_settings"} {
		if p[k] <= 0 {
			bad("profile rules: %s must be present and positive", k)
		}
	}
	for _, t := range d.Templates.Rows {
		if t.Int("grid_w") > p["stash_w"] || t.Int("grid_h") > p["stash_h"] {
			bad("profile rules: the stash is too small for %s", t["id"])
		}
	}
	return errs
}
