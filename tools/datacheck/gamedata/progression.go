package gamedata

import "fmt"

// Unlocks at level 1 besides the signature ability (SPEC_CLASSES section 6).
const (
	StartAbilities = 3
	StartUltimates = 1
	StartPerks     = 4
)

// validateProgression checks the XP curve and that every class unlocks what SPEC_CLASSES section 6 says:
// the signature, 3 more abilities, an ultimate and 4 perks at level 1, then one more thing every 2 levels until nothing is left.
func (d *Data) validateProgression() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	maxLevel := 0
	for _, r := range d.ProfileRules.Rows {
		if r["param"] == "max_level" {
			maxLevel = r.Int("value")
		}
	}
	if len(d.XpCurve.Rows) != maxLevel {
		bad("xp_curve: has %d levels, want %d", len(d.XpCurve.Rows), maxLevel)
	}
	prev := 0
	for i, r := range d.XpCurve.Rows {
		xp := r.Int("xp_to_next")
		if r.Int("level") != i+1 {
			bad("xp_curve: row %d is level %s", i+1, r["level"])
		}
		if last := i == len(d.XpCurve.Rows)-1; last && xp != 0 {
			bad("xp_curve: the last level needs xp_to_next 0")
		} else if !last && (xp <= 0 || xp < prev) {
			bad("xp_curve: level %s needs less XP than the level before, or none", r["level"])
		}
		prev = xp
	}

	rules := map[string]int{}
	for _, r := range d.XpRules.Rows {
		rules[r["param"]] = r.Int("value")
	}
	for _, k := range []string{"extraction_xp", "long_raid_death_xp", "long_raid_min_s"} {
		if rules[k] <= 0 {
			bad("xp_rules: %s must be a positive whole number", k)
		}
	}
	if rules["long_raid_death_xp"] >= rules["extraction_xp"] {
		bad("xp_rules: dying must give less XP than extracting")
	}

	kind, owner := map[string]string{}, map[string]string{}
	for _, a := range d.Abilities.Rows {
		kind[a["id"]], owner[a["id"]] = "ability", a["class"]
		if a["signature"] == "1" {
			kind[a["id"]] = "signature"
		} else if a["slot"] == "ultimate" {
			kind[a["id"]] = "ultimate"
		}
	}
	for _, p := range d.Perks.Rows {
		kind[p["id"]], owner[p["id"]] = "perk", p["class"]
	}
	type step struct {
		class string
		level int
	}
	first := map[string]map[string]int{} // class -> kind -> count at level 1
	later := map[step]int{}
	seen := map[string]bool{}
	for _, u := range d.Unlocks.Rows {
		id, class, level := u["unlock"], u["class"], u.Int("level")
		if kind[id] == "" || owner[id] != class {
			bad("unlocks: %s has no ability or perk %q", class, id)
			continue
		}
		if seen[id] {
			bad("unlocks: %s is listed twice", id)
		}
		seen[id] = true
		if level == 1 {
			if first[class] == nil {
				first[class] = map[string]int{}
			}
			first[class][kind[id]]++
		} else {
			later[step{class, level}]++
			if level < 1 || level > maxLevel || level%2 == 0 {
				bad("unlocks: %s cannot open at level %s", id, u["level"])
			}
		}
	}
	for id := range kind {
		if !seen[id] {
			bad("unlocks: %s never opens", id)
		}
	}
	for _, c := range d.Classes.Rows {
		f := first[c["id"]]
		if f["signature"] != 1 || f["ability"] != StartAbilities || f["ultimate"] != StartUltimates || f["perk"] != StartPerks {
			bad("unlocks: %s must start with its signature, %d more abilities, %d ultimate and %d perks", c["id"], StartAbilities, StartUltimates, StartPerks)
		}
		if c.Int("ability_slots") != StartAbilities+1 || c.Int("perk_slots") != StartPerks {
			bad("unlocks: a new %s cannot fill every slot", c["id"])
		}
		for level := 3; level <= maxLevel; level += 2 {
			if n := later[step{c["id"], level}]; n != 1 {
				bad("unlocks: %s opens %d things at level %d, want 1", c["id"], n, level)
			}
		}
	}
	return errs
}
