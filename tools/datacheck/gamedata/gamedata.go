// Package gamedata loads and validates the design data in /Data (CSV files authored as text so
// agents and designers can diff and review them) and provides a reference loot roller used for
// balance simulation. The Unreal server imports the same CSVs into Data Tables.
package gamedata

import (
	"encoding/csv"
	"fmt"
	"math/rand"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

// Row is one CSV record keyed by header name.
type Row map[string]string

func (r Row) Int(k string) int {
	v, _ := strconv.Atoi(r[k])
	return v
}

func (r Row) Float(k string) float64 {
	v, _ := strconv.ParseFloat(r[k], 64)
	return v
}

func (r Row) List(k string) []string {
	if r[k] == "" {
		return nil
	}
	return strings.Split(r[k], "|")
}

// Table is a parsed CSV file.
type Table struct {
	Name   string
	Header []string
	Rows   []Row
}

func readTable(dir, rel string) (*Table, error) {
	f, err := os.Open(filepath.Join(dir, rel))
	if err != nil {
		return nil, err
	}
	defer f.Close()
	recs, err := csv.NewReader(f).ReadAll()
	if err != nil {
		return nil, fmt.Errorf("%s: %w", rel, err)
	}
	if len(recs) < 2 {
		return nil, fmt.Errorf("%s: no data rows", rel)
	}
	t := &Table{Name: rel, Header: recs[0]}
	for _, rec := range recs[1:] {
		row := Row{}
		for i, h := range t.Header {
			row[h] = strings.TrimSpace(rec[i])
		}
		t.Rows = append(t.Rows, row)
	}
	return t, nil
}

// Data is the full design data set.
type Data struct {
	Projectiles *Table

	Ancestries, AncestryLooks             *Table
	Merchants, Stock, Recipes, TownRules  *Table
	Contracts, Guilds, GuildRanks, Quests *Table

	Rarities, Templates, Affixes, RarityWeights, LootTables, Families, Enemies, Attacks *Table
	Classes, Abilities, Talents, CombatRules, CarryRules, Bags, LightPalettes           *Table
	Effects, TalentEffects, ClassRules                                                  *Table

	TemplateByID map[string]Row
	FamilyGroup  map[string][]string // group -> template families
	Tables       map[string][]Row    // loot table id -> entries

	ProfileRules       *Table
	Consumables, Locks *Table
	XpCurve, XpRules   *Table
}

// Load reads every CSV under dir (the repo's /Data folder).
func Load(dir string) (*Data, error) {
	d := &Data{}
	files := []struct {
		dst **Table
		rel string
	}{
		{&d.Rarities, "Items/rarities.csv"},
		{&d.Templates, "Items/item_templates.csv"},
		{&d.Affixes, "Items/affixes.csv"},
		{&d.CarryRules, "Items/carry_rules.csv"},
		{&d.Bags, "Items/bags.csv"},
		{&d.Consumables, "Items/consumables.csv"},
		{&d.Locks, "World/locks.csv"},
		{&d.ProfileRules, "Profile/rules.csv"},
		{&d.Merchants, "Town/merchants.csv"},
		{&d.Stock, "Town/stock.csv"},
		{&d.Recipes, "Town/recipes.csv"},
		{&d.TownRules, "Town/town_rules.csv"},
		{&d.RarityWeights, "Loot/rarity_weights.csv"},
		{&d.LootTables, "Loot/loot_tables.csv"},
		{&d.Families, "Loot/families.csv"},
		{&d.Enemies, "Enemies/enemies.csv"},
		{&d.Contracts, "Town/contracts.csv"},
		{&d.Quests, "Town/quests.csv"},
		{&d.Guilds, "Town/guilds.csv"},
		{&d.GuildRanks, "Town/guild_ranks.csv"},
		{&d.Attacks, "Combat/attacks.csv"},
		{&d.Projectiles, "Combat/projectiles.csv"},
		{&d.CombatRules, "Combat/combat_rules.csv"},
		{&d.Classes, "Classes/classes.csv"},
		{&d.Abilities, "Classes/abilities.csv"},
		{&d.Talents, "Classes/talents.csv"},
		{&d.TalentEffects, "Classes/talent_effects.csv"},
		{&d.Ancestries, "Classes/ancestries.csv"},
		{&d.AncestryLooks, "Classes/ancestry_looks.csv"},
		{&d.Effects, "Classes/effects.csv"},
		{&d.ClassRules, "Classes/class_rules.csv"},
		{&d.XpCurve, "Classes/xp_curve.csv"},
		{&d.XpRules, "Classes/xp_rules.csv"},
		{&d.LightPalettes, "World/light_palettes.csv"},
	}
	for _, f := range files {
		t, err := readTable(dir, f.rel)
		if err != nil {
			return nil, err
		}
		*f.dst = t
	}
	d.TemplateByID = map[string]Row{}
	for _, r := range d.Templates.Rows {
		d.TemplateByID[r["id"]] = r
	}
	d.FamilyGroup = map[string][]string{}
	for _, r := range d.Families.Rows {
		d.FamilyGroup[r["family_group"]] = r.List("template_families")
	}
	d.Tables = map[string][]Row{}
	for _, r := range d.LootTables.Rows {
		d.Tables[r["table_id"]] = append(d.Tables[r["table_id"]], r)
	}
	return d, nil
}

var requiredCombatRules = []string{
	"armor_k", "armor_cap", "zone_head", "zone_torso", "zone_limb", "friendly_fire", "block_cone_deg",
	"block_stamina_per_damage", "block_chip", "parry_window_ms", "feint_stamina", "stamina_regen_delay_ms",
	"heavy_hold_ms", "plate_stamina_mult", "wall_bounce_recovery_ms", "rewind_cap_ms", "interp_delay_ms", "hit_hold_cap_ms", "sprint_speed_mult",
	"sprint_stamina_per_s",
	"dodge_stamina", "dodge_cooldown_ms", "dodge_cooldown_free_ms", "dodge_duration_ms", "dodge_distance_m",
	"dodge_invuln_from_ms", "dodge_invuln_ms", "dodge_distance_mult_medium", "dodge_distance_mult_heavy",
	"dodge_duration_mult_medium", "dodge_duration_mult_heavy",
	"bow_draw_ms", "bow_heavy_draw_ms", "shot_min_power", "draw_speed_mult",
}

var (
	validSlots   = set("head", "chest", "hands", "legs", "feet", "primary", "secondary", "offhand", "neck", "ring", "utility", "back", "loot")
	validClasses = set("any", "warrior", "mage", "rogue", "ranger", "cleric", "necromancer", "paladin", "shadow_knight")
	armorSlots   = set("head", "chest", "hands", "legs", "feet")
)

func set(xs ...string) map[string]bool {
	m := map[string]bool{}
	for _, x := range xs {
		m[x] = true
	}
	return m
}

// Validate returns every problem found; empty means the data is consistent.
func (d *Data) Validate() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	// combat rules: every parameter the game reads exists and is numeric
	rules := map[string]Row{}
	for _, r := range d.CombatRules.Rows {
		if _, err := strconv.ParseFloat(r["value"], 64); err != nil {
			bad("combat_rules: %s has non-numeric value %q", r["param"], r["value"])
		}
		rules[r["param"]] = r
	}
	for _, p := range requiredCombatRules {
		if _, ok := rules[p]; !ok {
			bad("combat_rules: missing %s", p)
		}
	}
	if c := rules["armor_cap"].Float("value"); c <= 0 || c >= 1 {
		bad("combat_rules: armor_cap must be between 0 and 1, got %v", c)
	}
	if safe := rules["dodge_invuln_from_ms"].Float("value") + rules["dodge_invuln_ms"].Float("value"); safe >= rules["dodge_duration_ms"].Float("value") {
		bad("combat_rules: a dodge must end with a part that can be punished")
	}

	// light palettes: colours are 6-digit hex, numbers positive
	for _, r := range d.LightPalettes.Rows {
		for _, c := range []string{"flame_hex", "light_hex", "glass_hex"} {
			if _, err := strconv.ParseUint(r[c], 16, 32); err != nil || len(r[c]) != 6 {
				bad("light_palettes: %s has bad %s %q", r["id"], c, r[c])
			}
		}
		if r.Float("brightness") <= 0 || r.Float("range_m") <= 0 || r.Float("range_m") > 17 {
			bad("light_palettes: %s needs brightness > 0 and 0 < range_m <= 17 (60 studs)", r["id"])
		}
		if f := r.Float("flicker"); f < 0 || f > 1 {
			bad("light_palettes: %s flicker must be 0..1", r["id"])
		}
	}
	if len(d.LightPalettes.Rows) == 0 || d.LightPalettes.Rows[0]["id"] != "ember" {
		bad("light_palettes: first row must be the default palette 'ember'")
	}

	// carry rules and bags
	carry := map[string]bool{}
	for _, r := range d.CarryRules.Rows {
		if _, err := strconv.ParseFloat(r["value"], 64); err != nil {
			bad("carry_rules: %s has non-numeric value %q", r["param"], r["value"])
		}
		carry[r["param"]] = true
	}
	for _, p := range []string{"free_carry_kg", "speed_loss_per_kg", "min_speed_mult", "pocket_w", "pocket_h", "bag_cols_per_rarity", "worn_out_mult"} {
		if !carry[p] {
			bad("carry_rules: missing %s", p)
		}
	}
	bags := map[string]bool{}
	for _, r := range d.Bags.Rows {
		bags[r["id"]] = true
		t, ok := d.TemplateByID[r["id"]]
		if !ok || t["slot"] != "back" {
			bad("bags: %s is not a back-slot item template", r["id"])
		}
		if r.Int("cap_w") <= 0 || r.Int("cap_h") <= 0 {
			bad("bags: %s needs a positive capacity", r["id"])
		}
	}
	for _, t := range d.Templates.Rows {
		if t["slot"] == "back" && !bags[t["id"]] {
			bad("bags: back-slot item %s has no capacity row", t["id"])
		}
	}

	// rarities 0..5 contiguous
	for i, r := range d.Rarities.Rows {
		if r.Int("rarity") != i {
			bad("rarities: row %d has rarity %s, want %d", i, r["rarity"], i)
		}
		if r.Int("affixes_min") > r.Int("affixes_max") {
			bad("rarities: %s affixes_min > affixes_max", r["id"])
		}
	}

	families := map[string]bool{}
	ids := map[string]bool{}
	for _, r := range d.Templates.Rows {
		id := r["id"]
		if ids[id] {
			bad("item_templates: duplicate id %s", id)
		}
		ids[id] = true
		families[r["family"]] = true
		if !validSlots[r["slot"]] {
			bad("item_templates: %s has invalid slot %q", id, r["slot"])
		}
		for _, c := range r.List("classes") {
			if !validClasses[c] {
				bad("item_templates: %s has invalid class %q", id, c)
			}
		}
		if r.Float("weight_kg") <= 0 || r.Int("grid_w") <= 0 || r.Int("grid_h") <= 0 || r.Int("stack_max") <= 0 {
			bad("item_templates: %s needs positive weight, grid size and stack_max", id)
		}
		if r.Int("base_value") <= 0 {
			bad("item_templates: %s needs a positive base_value", id)
		}
		if (r["slot"] == "primary" || r["slot"] == "secondary") && r.Int("damage") <= 0 {
			bad("item_templates: weapon %s has no damage", id)
		}
		if armorSlots[r["slot"]] && r.Int("armor_phys")+r.Int("armor_mag") <= 0 {
			bad("item_templates: armor %s has no armor", id)
		}
		if armorSlots[r["slot"]] || r["slot"] == "primary" || r["slot"] == "offhand" {
			if r.Int("durability") <= 0 {
				bad("item_templates: %s needs durability", id)
			}
		}
	}

	for _, r := range d.Affixes.Rows {
		if r.Float("min") > r.Float("max") {
			bad("affixes: %s min > max", r["id"])
		}
		for _, f := range r.List("families") {
			if f != "any" && !families[f] && !validSlots[f] && f != "gauntlets" {
				bad("affixes: %s references unknown family or slot %q", r["id"], f)
			}
		}
		for _, c := range r.List("classes") {
			if !validClasses[c] {
				bad("affixes: %s has invalid class %q", r["id"], c)
			}
		}
		if r.Int("weight") <= 0 {
			bad("affixes: %s needs positive weight", r["id"])
		}
	}

	covered := map[string]bool{}
	for g, fams := range d.FamilyGroup {
		for _, f := range fams {
			if !families[f] {
				bad("families: group %s references unknown family %q", g, f)
			}
			covered[f] = true
		}
	}
	for f := range families {
		if !covered[f] && f != "currency" && f != "key" && f != "bag" {
			bad("families: template family %q is not in any loot family group", f)
		}
	}

	sourceTiers := map[string]bool{}
	for _, r := range d.RarityWeights.Rows {
		sourceTiers[r["source_tier"]] = true
		sum := 0
		for _, k := range rarityCols {
			if r.Int(k) < 0 {
				bad("rarity_weights: %s layer %s has a negative weight", r["source_tier"], r["layer"])
			}
			sum += r.Int(k)
		}
		if sum <= 0 {
			bad("rarity_weights: %s layer %s sums to zero", r["source_tier"], r["layer"])
		}
	}

	for id, entries := range d.Tables {
		for _, e := range entries {
			switch e["entry_type"] {
			case "item":
				if _, ok := d.TemplateByID[e["ref"]]; !ok {
					bad("loot_tables: %s references unknown item %q", id, e["ref"])
				}
			case "item_family":
				if _, ok := d.FamilyGroup[e["ref"]]; !ok {
					bad("loot_tables: %s references unknown family group %q", id, e["ref"])
				}
			case "nothing":
			default:
				bad("loot_tables: %s has invalid entry_type %q", id, e["entry_type"])
			}
			if e.Int("weight") <= 0 || e.Int("qty_min") > e.Int("qty_max") || e.Int("rolls_min") > e.Int("rolls_max") {
				bad("loot_tables: %s entry %s has bad weight/qty/rolls", id, e["ref"])
			}
		}
	}

	errs = append(errs, d.validateProfileRules()...)
	errs = append(errs, d.validateCarried()...)
	errs = append(errs, d.validateTown()...)
	for _, r := range d.Enemies.Rows {
		if _, ok := d.Tables[r["loot_table"]]; !ok {
			bad("enemies: %s references unknown loot table %q", r["id"], r["loot_table"])
		}
		if !sourceTiers[r["source_tier"]] {
			bad("enemies: %s references unknown source tier %q", r["id"], r["source_tier"])
		}
		if r.Int("health") <= 0 || r.Int("damage") <= 0 {
			bad("enemies: %s needs positive health and damage", r["id"])
		}
	}

	errs = append(errs, d.validateProjectiles()...)
	errs = append(errs, d.validateAncestry()...)
	errs = append(errs, d.validateContracts()...)

	monsters := map[string]bool{} // monster attacks use the enemy id without "en_" as family
	for _, r := range d.Enemies.Rows {
		monsters[strings.TrimPrefix(r["id"], "en_")] = true
	}
	monsters["servant"] = true // the dead a Necromancer raises (ServantService)
	for _, r := range d.Attacks.Rows {
		if r["family"] != "any" && !families[r["family"]] && !monsters[r["family"]] {
			bad("attacks: %s references unknown family %q", r["id"], r["family"])
		}
		if r.Int("windup_ms") < 0 || r.Int("active_ms") <= 0 {
			bad("attacks: %s needs non-negative windup and positive active window", r["id"])
		}
	}
	errs = append(errs, d.validateClasses()...)
	errs = append(errs, d.validateEffects()...)
	errs = append(errs, d.validateTalents()...)
	errs = append(errs, d.validateProgression()...)
	sort.Strings(errs)
	return errs
}

var rarityCols = []string{"worn", "common", "fine", "rare", "relic", "legendary"}

// Drop is one rolled item.
type Drop struct {
	TemplateID string
	Rarity     int
	Quantity   int
	Value      float64
}

// Roll rolls a loot table for a source tier at a dungeon layer.
func (d *Data) Roll(rng *rand.Rand, tableID, sourceTier string, layer int) []Drop {
	entries := d.Tables[tableID]
	if len(entries) == 0 {
		return nil
	}
	rolls := entries[0].Int("rolls_min") + rng.Intn(entries[0].Int("rolls_max")-entries[0].Int("rolls_min")+1)
	var out []Drop
	for i := 0; i < rolls; i++ {
		e := pickWeighted(rng, entries)
		switch e["entry_type"] {
		case "nothing":
			continue
		case "item":
			out = append(out, d.makeDrop(rng, d.TemplateByID[e["ref"]], e, sourceTier, layer))
		case "item_family":
			fams := set(d.FamilyGroup[e["ref"]]...)
			var cands []Row
			for _, t := range d.Templates.Rows {
				if fams[t["family"]] {
					cands = append(cands, t)
				}
			}
			if len(cands) > 0 {
				out = append(out, d.makeDrop(rng, cands[rng.Intn(len(cands))], e, sourceTier, layer))
			}
		}
	}
	return out
}

func pickWeighted(rng *rand.Rand, entries []Row) Row {
	total := 0
	for _, e := range entries {
		total += e.Int("weight")
	}
	n := rng.Intn(total)
	for _, e := range entries {
		n -= e.Int("weight")
		if n < 0 {
			return e
		}
	}
	return entries[len(entries)-1]
}

// Stackables, valuables and currency don't roll rarity: they are always Common.
func rollsRarity(t Row) bool {
	switch t["slot"] {
	case "loot", "utility":
		return false
	}
	return true
}

func (d *Data) makeDrop(rng *rand.Rand, t Row, e Row, sourceTier string, layer int) Drop {
	qty := e.Int("qty_min") + rng.Intn(e.Int("qty_max")-e.Int("qty_min")+1)
	if qty < 1 {
		qty = 1
	}
	rarity := 1
	if rollsRarity(t) {
		rarity = d.rollRarity(rng, sourceTier, layer)
	}
	mult := d.Rarities.Rows[rarity].Float("value_mult")
	return Drop{TemplateID: t["id"], Rarity: rarity, Quantity: qty, Value: float64(t.Int("base_value")*qty) * mult}
}

func (d *Data) rollRarity(rng *rand.Rand, sourceTier string, layer int) int {
	var row Row
	for _, r := range d.RarityWeights.Rows {
		if r["source_tier"] == sourceTier && r.Int("layer") <= layer {
			if row == nil || r.Int("layer") > row.Int("layer") {
				row = r
			}
		}
	}
	if row == nil {
		return 1
	}
	total := 0
	for _, k := range rarityCols {
		total += row.Int(k)
	}
	n := rng.Intn(total)
	for i, k := range rarityCols {
		n -= row.Int(k)
		if n < 0 {
			return i
		}
	}
	return 1
}
