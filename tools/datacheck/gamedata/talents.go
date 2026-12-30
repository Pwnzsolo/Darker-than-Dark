package gamedata

import "fmt"

// Talents (SPEC_CLASSES section 6): a talent either changes one ability, and then an ability has two to choose from, or
// it is a passive with a stat the server looks for.
const TalentsPerAbility = 2

var talentOps = set("add", "mult", "drop", "ability")
var abilityFields = set("cost", "cooldown_s", "range_m", "duration_s", "arc_deg")
var passiveStats = set("parry_shove", "heavy_shove", "slam_floor", "low_shove", "kill_haste", "dodge_haste", "max_resonance",
	"fire_spread", "spark_slow", "dodge_resource", "kill_cooldown", "footstep_noise_pct", "poison_on_hit", "dodge_unseen",
	"focus_on_hit", "draw_speed_pct", "shot_shove", "head_stagger", "resource_on_hit", "kill_heal",
	"unlit_after_kill", "max_traps", "heal_echo_pct", "max_servants", "servant_burst", "guard_resource", "leech_on_hit")

func (d *Data) validateTalents() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	ability := map[string]Row{}
	for _, a := range d.Abilities.Rows {
		ability[a["id"]] = a
	}
	has := map[string]bool{} // ability and stat
	for _, e := range d.Effects.Rows {
		has[e["ability"]+" "+e["stat"]] = true
		has[e["ability"]+" *"] = true
	}
	talent := map[string]Row{}
	twists, passives := map[string]int{}, map[string]int{}
	changes := map[string]bool{}
	for _, t := range d.Talents.Rows {
		id := t["id"]
		if talent[id] != nil || ability[id] != nil {
			bad("talents: duplicate id %s", id)
		}
		talent[id] = t
		if t["description"] == "" || t["name"] == "" {
			bad("talents: %s needs a name and a description", id)
		}
		if t["stat"] != "" && (!passiveStats[t["stat"]] || t.Float("value") == 0) {
			bad("talents: %s has a stat nothing reads, or no value: %q", id, t["stat"])
		}
		if t["ability"] == "" {
			passives[t["class"]]++
			if t["stat"] == "" {
				bad("talents: %s does nothing", id)
			}
		} else if a := ability[t["ability"]]; a == nil || a["class"] != t["class"] {
			bad("talents: %s changes %q, which %s doesn't have", id, t["ability"], t["class"])
		} else {
			twists[t["ability"]]++
		}
	}
	for _, e := range d.TalentEffects.Rows {
		id := e["talent"]
		t := talent[id]
		if t == nil || t["ability"] == "" {
			bad("talent_effects: %q is not a talent that changes an ability", id)
			continue
		}
		changes[id] = true
		on := t["ability"]
		switch op := e["op"]; {
		case !talentOps[op]:
			bad("talent_effects: %s has invalid op %q", id, op)
		case op == "ability" && (!abilityFields[e["stat"]] || e.Float("value") <= 0):
			bad("talent_effects: %s can't change %q by %s", id, e["stat"], e["value"])
		case (op == "mult" || op == "drop") && !has[on+" "+e["stat"]]:
			bad("talent_effects: %s changes %s, which %s doesn't do", id, e["stat"], on)
		case op == "mult" && (e.Float("value") <= 0 || e.Float("duration_s") <= 0 || e.Float("radius_m") <= 0):
			bad("talent_effects: %s multiplies %s by nothing", id, e["stat"])
		case op == "add" && (!effectWhen[e["when"]] || !effectKinds[e["kind"]] || e.Float("value") == 0):
			bad("talent_effects: %s adds an invalid effect %q", id, e["stat"])
		}
		held := e["stat"] == "stagger" || e["stat"] == "knockdown" || e["stat"] == "root"
		if e["op"] == "add" && held && (e.Float("duration_s") <= 0 || e.Float("duration_s") > MaxLockdown) {
			bad("talent_effects: %s must hold for more than 0 and at most %.0f s", id, MaxLockdown)
		}
	}
	for id, t := range talent {
		if t["ability"] != "" && t["stat"] == "" && !changes[id] {
			bad("talents: %s does nothing", id)
		}
	}
	for id := range ability {
		if twists[id] != TalentsPerAbility {
			bad("talents: %s has %d talents, want %d", id, twists[id], TalentsPerAbility)
		}
	}
	points := 0
	for _, r := range d.ClassRules.Rows {
		if r["param"] == "talent_points_per_level" {
			points = r.Int("value") * len(d.XpCurve.Rows)
		}
	}
	for _, c := range d.Classes.Rows {
		// one talent per ability and every passive must be more than the points, or there is nothing left to choose
		if most := AbilitiesPerClass + UltimatesPerClass + passives[c["id"]]; most <= points {
			bad("talents: a %s can take all %d at the cap", c["id"], most)
		}
	}
	return errs
}
