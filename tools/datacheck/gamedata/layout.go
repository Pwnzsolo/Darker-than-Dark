package gamedata

import (
	"fmt"
	"strconv"
)

// LayoutData is the raid layout generator's tuning (Data/World/layout_*.csv), plus the tables it refers to.
type LayoutData struct {
	Rules, Kinds, Monsters, Palettes, Enemies *Table
}

// LoadLayout reads the layout tables.
func LoadLayout(dir string) (*LayoutData, error) {
	l := &LayoutData{}
	for _, f := range []struct {
		dst **Table
		rel string
	}{
		{&l.Rules, "World/layout_rules.csv"},
		{&l.Kinds, "World/layout_kinds.csv"},
		{&l.Monsters, "World/layout_monsters.csv"},
		{&l.Palettes, "World/light_palettes.csv"},
		{&l.Enemies, "Enemies/enemies.csv"},
	} {
		t, err := readTable(dir, f.rel)
		if err != nil {
			return nil, err
		}
		*f.dst = t
	}
	return l, nil
}

// Every parameter Core/Layout.luau reads.
var requiredLayoutRules = []string{
	"cell_studs", "door_width", "door_width_narrow", "door_width_wide", "narrow_door_chance", "door_jitter",
	"extra_door_chance", "halls_2x2_per_16_cells", "halls_2x1_per_16_cells", "ropes_per_16_cells",
	"spawn_hops_preferred", "spawn_hops_min", "exit_hops_from_spawn", "dead_end_loot_mult", "max_monsters", "near_spawn_packs",
	"packs_per_extra_cell", "chests_per_extra_cell", "wall_inset", "monster_offset",
}

var layoutKinds = []string{"spawn", "lift", "rope", "combat", "loot", "shrine", "corridor"}

// Validate checks references and that generated rooms cannot break the generator's guarantees.
func (l *LayoutData) Validate() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	p := map[string]float64{}
	for _, r := range l.Rules.Rows {
		v, err := strconv.ParseFloat(r["value"], 64)
		if err != nil || v < 0 {
			bad("layout_rules: %s needs a non-negative number, got %q", r["param"], r["value"])
		}
		p[r["param"]] = v
	}
	missing := false
	for _, k := range requiredLayoutRules {
		if _, ok := p[k]; !ok {
			bad("layout_rules: missing %s", k)
			missing = true
		}
	}
	if !missing {
		// The four corner rooms are only guaranteed to be 2 apart.
		if p["spawn_hops_min"] != 2 || p["spawn_hops_preferred"] < 2 {
			bad("layout_rules: spawn_hops_min must be 2 and spawn_hops_preferred at least 2")
		}
		for _, k := range []string{"narrow_door_chance", "extra_door_chance"} {
			if p[k] > 1 {
				bad("layout_rules: %s is a chance, want 0 to 1", k)
			}
		}
		// Chests stand at cell corners; a doorway must leave them room (the large chest is 4.6 studs wide).
		if edge := p["cell_studs"]/2 - p["door_jitter"] - p["door_width_wide"]/2; edge < p["wall_inset"]+2.3 {
			bad("layout_rules: the widest doorway can reach the chests (%.1f studs of wall left)", edge)
		}
	}

	palettes := map[string]bool{}
	for _, r := range l.Palettes.Rows {
		palettes[r["id"]] = true
	}
	kinds := map[string]bool{}
	fillable := false
	for _, r := range l.Kinds.Rows {
		kinds[r["kind"]] = true
		if !set(layoutKinds...)[r["kind"]] {
			bad("layout_kinds: unknown kind %q", r["kind"])
		}
		if r.Int("packs_min") > r.Int("packs_max") || r.Int("chests_min") > r.Int("chests_max") {
			bad("layout_kinds: %s has a minimum above its maximum", r["kind"])
		}
		if r.Int("weight") > 0 && r.Int("max_cells") >= 4 {
			fillable = true
		}
		themes := r.List("themes")
		if len(themes) == 0 {
			bad("layout_kinds: %s needs a theme", r["kind"])
		}
		for _, t := range themes {
			if !palettes[t] {
				bad("layout_kinds: %s uses unknown palette %q", r["kind"], t)
			}
		}
	}
	for _, k := range layoutKinds {
		if !kinds[k] {
			bad("layout_kinds: missing %s", k)
		}
	}
	if !fillable {
		bad("layout_kinds: no weighted kind fits a 2x2 hall")
	}

	enemies := map[string]bool{}
	for _, r := range l.Enemies.Rows {
		enemies[r["id"]] = true
	}
	small := false
	for _, r := range l.Monsters.Rows {
		if !enemies[r["enemy"]] {
			bad("layout_monsters: unknown enemy %q", r["enemy"])
		}
		if r.Int("pack_min") < 1 || r.Int("pack_min") > r.Int("pack_max") {
			bad("layout_monsters: %s has a bad pack size", r["enemy"])
		}
		if r.Int("weight") > 0 && r.Int("min_cells") <= 1 {
			small = true
		}
	}
	if !small {
		bad("layout_monsters: no monster fits a single room")
	}
	return errs
}
