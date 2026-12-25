package gamedata

import "fmt"

// validateProjectiles checks that every projectile flies, hurts and doesn't fall steeply before its range.
func (d *Data) validateProjectiles() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	ids := map[string]bool{}
	for _, r := range d.Projectiles.Rows {
		id := r["id"]
		if ids[id] {
			bad("projectiles: duplicate id %s", id)
		}
		ids[id] = true
		speed, gravity, reach := r.Float("speed_mps"), r.Float("gravity_mps2"), r.Float("max_range_m")
		if speed <= 0 || reach <= 0 || r.Float("damage_mult") <= 0 {
			bad("projectiles: %s needs a positive speed, range and damage", id)
			continue
		}
		if gravity < 0 || r.Float("stagger_ms") < 0 {
			bad("projectiles: %s has negative gravity or stagger", id)
		}
		// drop on a level shot at full range: g * t^2 / 2
		if t := reach / speed; gravity*t*t/2 > reach/4 {
			bad("projectiles: %s drops more than a quarter of its range", id)
		}
	}
	for _, id := range []string{"arrow", "volley_arrow", "bolt", "spark"} {
		if !ids[id] {
			bad("projectiles: missing %s", id)
		}
	}
	for _, a := range d.Abilities.Rows {
		if a["kind"] == "projectile" && !ids[a["id"]] {
			bad("projectiles: %s flies but has no row", a["id"])
		}
	}
	return errs
}
