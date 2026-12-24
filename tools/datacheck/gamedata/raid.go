package gamedata

import (
	"fmt"
	"strconv"
)

// RaidData is the raid timeline, extraction rules and Murk parameters (Data/Raid).
type RaidData struct {
	Timeline, Extractions, Murk *Table
}

// LoadRaid reads Data/Raid.
func LoadRaid(dir string) (*RaidData, error) {
	r := &RaidData{}
	for _, f := range []struct {
		dst **Table
		rel string
	}{{&r.Timeline, "Raid/raid_timeline.csv"}, {&r.Extractions, "Raid/extractions.csv"}, {&r.Murk, "Raid/raid_rules.csv"}} {
		t, err := readTable(dir, f.rel)
		if err != nil {
			return nil, err
		}
		*f.dst = t
	}
	return r, nil
}

// MurkParam returns a Murk parameter.
func (r *RaidData) MurkParam(name string) float64 {
	for _, row := range r.Murk.Rows {
		if row["param"] == name {
			v, _ := strconv.ParseFloat(row["value"], 64)
			return v
		}
	}
	return 0
}

// Validate checks timeline ordering and that the Murk always gives players its promised warning.
func (r *RaidData) Validate() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	lead := int(r.MurkParam("warning_lead_s"))
	prev := -1
	warn := map[int]int{}
	swallowed := map[int]int{}
	end := 0
	for _, e := range r.Timeline.Rows {
		t := e.Int("time_s")
		if t < prev {
			bad("raid_timeline: %s at %d s is before the previous event", e["event"], t)
		}
		prev = t
		switch e["event"] {
		case "murk_warning":
			warn[e.Int("layer")] = t
		case "murk_swallow":
			swallowed[e.Int("layer")] = t
			w, ok := warn[e.Int("layer")]
			if !ok || t-w != lead {
				bad("raid_timeline: layer %d swallowed at %d s without a %d s warning", e.Int("layer"), t, lead)
			}
		case "raid_end":
			end = t
		}
	}
	if end == 0 {
		bad("raid_timeline: no raid_end")
	}
	// Core/RaidTimeline looks these up by name, so each must be there once.
	count := map[string]int{}
	for _, e := range r.Timeline.Rows {
		count[e["event"]]++
	}
	for _, k := range []string{"raid_start", "rope_climbs_open", "last_light_warning", "last_light", "raid_end"} {
		if count[k] != 1 {
			bad("raid_timeline: want exactly one %s, got %d", k, count[k])
		}
	}
	for _, p := range []string{"damage_start", "damage_ramp", "light_radius_mult", "monster_damage_mult"} {
		if r.MurkParam(p) <= 0 {
			bad("raid_rules: %s must be present and positive", p)
		}
	}
	// Deeper layers must fall first, so the Murk always pushes players upward.
	if swallowed[3] == 0 || swallowed[2] == 0 || swallowed[3] >= swallowed[2] {
		bad("raid_timeline: layer 3 must be swallowed before layer 2")
	}
	types := map[string]bool{}
	for _, x := range r.Extractions.Rows {
		types[x["type"]] = true
		if x.Int("channel_s") <= 0 {
			bad("extractions: %s needs a channel time", x["type"])
		}
	}
	for _, want := range []string{"lift", "rope_climb", "sealed_gate", "last_light"} {
		if !types[want] {
			bad("extractions: missing %s", want)
		}
	}
	return errs
}
