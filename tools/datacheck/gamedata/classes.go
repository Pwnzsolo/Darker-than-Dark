package gamedata

import "fmt"

// Class rules: every class gets the same attribute budget, exactly 6 abilities (one signature)
// and 8 perks, and must be able to build a full starter kit from the item templates.
const (
	AttributeBudget   = 75
	AbilitiesPerClass = 6
	UltimatesPerClass = 2
	PerksPerClass     = 8
	UltimateCost      = 100 // a full charge, in percent
)

var attributes = []string{"might", "agility", "will", "vigor", "wits"}
var validResources = set("stamina", "resonance", "focus", "devotion", "ammo")
var validPaths = map[string]map[string]bool{
	"warrior": set("any", "bulwark", "reaver"),
	"mage":    set("any", "pyre", "frost", "storm"),
	"rogue":   set("any", "assassin", "infiltrator"),
	"ranger":  set("any", "marksman", "trapper"),
	"cleric":  set("any", "mercy", "wrath"),
}

// CanEquip reports whether a class can equip a template (explicit class list AND class's allowed families).
func (d *Data) CanEquip(class Row, t Row) bool {
	listed := false
	for _, c := range t.List("classes") {
		if c == "any" || c == class["id"] {
			listed = true
		}
	}
	if !listed {
		return false
	}
	switch t["slot"] {
	case "head", "chest", "hands", "legs", "feet":
		return set(class.List("armor_families")...)[t["family"]]
	case "primary", "secondary", "offhand":
		return set(class.List("weapon_families")...)[t["family"]]
	}
	return true
}

func (d *Data) validateClasses() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	families := map[string]bool{}
	for _, t := range d.Templates.Rows {
		families[t["family"]] = true
	}
	classes := map[string]Row{}
	for _, c := range d.Classes.Rows {
		id := c["id"]
		classes[id] = c
		if !validClasses[id] || id == "any" {
			bad("classes: unknown class id %q", id)
		}
		total := 0
		for _, a := range attributes {
			total += c.Int(a)
		}
		if total != AttributeBudget {
			bad("classes: %s attributes sum to %d, want %d", id, total, AttributeBudget)
		}
		if c.Float("stamina_max") <= 0 || c.Float("stamina_regen") <= 0 {
			bad("classes: %s needs stamina", id)
		}
		if !validResources[c["resource"]] {
			bad("classes: %s has invalid resource %q", id, c["resource"])
		}
		for _, f := range append(c.List("armor_families"), c.List("weapon_families")...) {
			if !families[f] {
				bad("classes: %s allows unknown family %q", id, f)
			}
		}
	}

	// Explicitly listed classes on templates must actually be allowed to use the family.
	for _, t := range d.Templates.Rows {
		equippable := false
		for _, c := range d.Classes.Rows {
			if d.CanEquip(c, t) {
				equippable = true
			}
		}
		if !equippable {
			bad("item_templates: %s cannot be equipped by any class", t["id"])
		}
		for _, cid := range t.List("classes") {
			if c, ok := classes[cid]; ok && !d.CanEquip(c, t) {
				bad("item_templates: %s lists %s but %s cannot use family %q", t["id"], cid, cid, t["family"])
			}
		}
	}

	// Every class can build a full starter kit: one item per armour slot and a primary weapon.
	for _, c := range d.Classes.Rows {
		for _, slot := range []string{"head", "chest", "hands", "legs", "feet", "primary"} {
			ok := false
			for _, t := range d.Templates.Rows {
				if t["slot"] == slot && d.CanEquip(c, t) {
					ok = true
					break
				}
			}
			if !ok {
				bad("classes: %s has no equippable item for slot %s", c["id"], slot)
			}
		}
	}

	count := map[string]int{}
	ults := map[string]int{}
	sig := map[string]int{}
	ids := map[string]bool{}
	for _, a := range d.Abilities.Rows {
		cid := a["class"]
		if ids[a["id"]] {
			bad("abilities: duplicate id %s", a["id"])
		}
		ids[a["id"]] = true
		if _, ok := classes[cid]; !ok {
			bad("abilities: %s has unknown class %q", a["id"], cid)
			continue
		}
		if a["slot"] != "ability" && a["slot"] != "ultimate" {
			bad("abilities: %s has invalid slot %q", a["id"], a["slot"])
		}
		if a["slot"] == "ultimate" {
			ults[cid]++
			if a["cost_resource"] != "charge" || a.Int("cost") != UltimateCost || a["signature"] == "1" {
				bad("abilities: %s is an ultimate, so it must cost %d charge and not be a signature", a["id"], UltimateCost)
			}
		} else {
			count[cid]++
		}
		sig[cid] += a.Int("signature")
		if !validPaths[cid][a["path"]] {
			bad("abilities: %s has invalid path %q for %s", a["id"], a["path"], cid)
		}
		if a["slot"] != "ultimate" && a["cost_resource"] != classes[cid]["resource"] && a["cost_resource"] != "ammo" && a["cost_resource"] != "stamina" {
			bad("abilities: %s costs %s but %s uses %s", a["id"], a["cost_resource"], cid, classes[cid]["resource"])
		}
		if a.Float("cooldown_s") <= 0 {
			bad("abilities: %s needs a cooldown", a["id"])
		}
		if a["description"] == "" {
			bad("abilities: %s needs a description", a["id"])
		}
	}
	pcount := map[string]int{}
	for _, p := range d.Perks.Rows {
		cid := p["class"]
		if _, ok := classes[cid]; !ok {
			bad("perks: %s has unknown class %q", p["id"], cid)
			continue
		}
		pcount[cid]++
		if !validPaths[cid][p["path"]] {
			bad("perks: %s has invalid path %q", p["id"], p["path"])
		}
	}
	for cid := range classes {
		if count[cid] != AbilitiesPerClass {
			bad("abilities: %s has %d abilities, want %d", cid, count[cid], AbilitiesPerClass)
		}
		if ults[cid] != UltimatesPerClass {
			bad("abilities: %s has %d ultimates, want %d", cid, ults[cid], UltimatesPerClass)
		}
		if sig[cid] != 1 {
			bad("abilities: %s has %d signature abilities, want 1", cid, sig[cid])
		}
		if pcount[cid] != PerksPerClass {
			bad("perks: %s has %d perks, want %d", cid, pcount[cid], PerksPerClass)
		}
	}
	return errs
}
