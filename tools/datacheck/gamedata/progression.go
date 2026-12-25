package gamedata

import "fmt"

// StartAbilities is how many abilities a new class has, its signature among them (SPEC_CLASSES section 6). They sit
// on Q E R Z in the order of the column "start"; the ultimate it starts with is number 5.
const StartAbilities = 4

// validateProgression checks the XP curve and that every class starts with what fills
// its slots, and has exactly one more ability or ultimate to choose for every choice the levels give.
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
	for _, k := range []string{"extraction_xp", "long_raid_death_xp", "long_raid_min_s", "share_range_m"} {
		if rules[k] <= 0 {
			bad("xp_rules: %s must be a positive whole number", k)
		}
	}
	if rules["long_raid_death_xp"] >= rules["extraction_xp"] {
		bad("xp_rules: dying must give less XP than extracting")
	}

	every := 0
	for _, r := range d.ClassRules.Rows {
		if r["param"] == "ability_every_levels" {
			every = r.Int("value")
		}
	}
	for _, c := range d.Classes.Rows {
		starts, rest := map[int]string{}, 0
		for _, a := range d.Abilities.Rows {
			if a["class"] != c["id"] {
				continue
			}
			n := a.Int("start")
			switch {
			case n == 0:
				rest++
			case n < 0 || n > StartAbilities+1 || starts[n] != "":
				bad("abilities: %s has a bad or repeated start %d", a["id"], n)
			case (n == StartAbilities+1) != (a["slot"] == "ultimate"):
				bad("abilities: %s can't start in place %d", a["id"], n)
			}
			if n != 0 {
				starts[n] = a["id"]
			} else if a["signature"] == "1" {
				bad("abilities: %s is a signature, so the class must start with it", a["id"])
			}
		}
		if len(starts) != StartAbilities+1 || c.Int("ability_slots") != StartAbilities {
			bad("abilities: a new %s cannot fill every slot", c["id"])
		}
		if every > 0 && maxLevel/every != rest {
			bad("abilities: a %s gets %d choices by level %d but has %d abilities to choose", c["id"], maxLevel/every, maxLevel, rest)
		}
	}
	return errs
}
