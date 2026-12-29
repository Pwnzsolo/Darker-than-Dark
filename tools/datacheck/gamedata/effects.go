package gamedata

import (
	"fmt"
	"strconv"
)

// MaxLockdown is the longest one player may hold another in place, in seconds (SPEC_CLASSES section 4).
const MaxLockdown = 2.0

var effectWhen = set("cast", "active", "hit", "zone", "trap", "backstab", "contact", "land", "splash", "echo", "after")
var effectKinds = set("damage", "heal", "buff", "debuff", "control", "resource", "world")
var requiredClassRules = []string{"hit_interrupt_cast_ms", "unlit_focus_per_s", "max_traps", "ability_every_levels", "talent_points_per_level",
	"echo_delay_s", "blink_ms_per_m", "fan_deg", "talent_haste_s", "low_shove_every_s", "mercy_radius_m",
	"ult_charge_per_s", "ult_charge_per_damage_dealt", "ult_charge_per_damage_taken",
	"strike_recovery_ms", "throw_guard_mult", "weight_elite", "slam_damage", "slam_stagger_s", "bowl_stagger_s",
	"control_immunity_s", "contact_every_ms", "judgement_delay_s", "wall_burn_every_s", "lamp_light_m",
	"kindle_burst_reach_m", "max_servants", "servant_health", "servant_damage", "servant_speed_m", "servant_sight_m",
	"servant_leash_m", "servant_lost_m", "servant_rest_s", "servant_charge_mult", "body_reach_m", "guard_resource", "malice_per_damage_taken"}

// validateEffects checks that every ability does something and that its effects suit its kind.
func (d *Data) validateEffects() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	kind := map[string]string{}
	for _, a := range d.Abilities.Rows {
		kind[a["id"]] = a["kind"]
	}
	seen := map[string]bool{}
	for _, e := range d.Effects.Rows {
		id := e["ability"]
		k, ok := kind[id]
		if !ok {
			bad("effects: unknown ability %q", id)
			continue
		}
		seen[id] = true
		if !effectWhen[e["when"]] || !effectKinds[e["kind"]] {
			bad("effects: %s has invalid when %q or kind %q", id, e["when"], e["kind"])
		}
		if held := k == "stance" || k == "toggle"; held != (e["when"] == "active" || e["when"] == "contact") {
			bad("effects: %s is a %s but has a %q effect", id, k, e["when"])
		}
		if (k == "trap") != (e["when"] == "trap") {
			bad("effects: %s is a %s but has a %q effect", id, k, e["when"])
		}
		v, err := strconv.ParseFloat(e["value"], 64)
		if err != nil || v == 0 {
			bad("effects: %s %s needs a value", id, e["stat"])
		}
		timed := (e["kind"] == "buff" || e["kind"] == "debuff") && e["when"] != "active"
		if timed && e.Float("duration_s") <= 0 {
			bad("effects: %s %s needs a duration", id, e["stat"])
		}
		if (e["stat"] == "stagger" || e["stat"] == "knockdown" || e["stat"] == "root" || e["stat"] == "pin") && e.Float("duration_s") > MaxLockdown {
			bad("effects: %s holds a player for more than %.0f s", id, MaxLockdown)
		}
	}
	for id := range kind {
		if !seen[id] {
			bad("effects: %s has no effects", id)
		}
	}

	rules := map[string]bool{}
	for _, r := range d.ClassRules.Rows {
		rules[r["param"]] = r.Float("value") > 0
	}
	for _, k := range requiredClassRules {
		if !rules[k] {
			bad("class_rules: %s must be present and positive", k)
		}
	}
	return errs
}
