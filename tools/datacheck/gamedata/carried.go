package gamedata

import "fmt"

var consumableKinds = set("heal", "buff", "cure")
var lockPlaces = set("chest", "door", "descent", "gate")

// validateCarried checks belt items, consumables, keys and locks (Core/Belt, Core/Keyring).
func (d *Data) validateCarried() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	used := map[string]bool{}
	for _, r := range d.Consumables.Rows {
		id := r["item"]
		t, ok := d.TemplateByID[id]
		if !ok || t["slot"] != "utility" {
			bad("consumables: %s is not a utility item", id)
			continue
		}
		used[id] = true
		if !consumableKinds[r["kind"]] || r.Float("value") <= 0 || r.Int("use_ms") <= 0 {
			bad("consumables: %s needs a known kind, a value and a use time", id)
		}
		if r["kind"] == "buff" && r.Float("duration_s") <= 0 {
			bad("consumables: %s needs a duration", id)
		}
		if r["when"] == "belt" && t.Int("belt_stack") <= 0 {
			bad("consumables: %s needs a belt_stack", id)
		}
	}
	for _, t := range d.Templates.Rows {
		id, stack := t["id"], t.Int("belt_stack")
		if stack < 0 || stack > t.Int("stack_max") {
			bad("item_templates: %s belt_stack must be between 0 and stack_max", id)
		}
		if stack > 0 && t["slot"] != "utility" {
			bad("item_templates: %s cannot go on a belt", id)
		}
		if (t["family"] == "heal" || t["family"] == "potion") && !used[id] {
			bad("consumables: missing %s", id)
		}
		if t["family"] == "key" && t.Int("stack_max") != 1 {
			bad("item_templates: key %s must not stack", id)
		}
	}

	ids, opened := map[string]bool{}, map[string]bool{}
	for _, r := range d.Locks.Rows {
		if ids[r["id"]] {
			bad("locks: duplicate id %s", r["id"])
		}
		ids[r["id"]] = true
		if t, ok := d.TemplateByID[r["key"]]; !ok || t["family"] != "key" {
			bad("locks: %s needs a key, not %q", r["id"], r["key"])
		}
		opened[r["key"]] = true
		if !lockPlaces[r["applies_to"]] {
			bad("locks: %s applies to unknown %q", r["id"], r["applies_to"])
		}
		if r["single_use"] != "0" && r["single_use"] != "1" {
			bad("locks: %s single_use must be 0 or 1", r["id"])
		}
	}
	for _, t := range d.Templates.Rows {
		if t["family"] == "key" && !opened[t["id"]] {
			bad("locks: nothing opens with %s", t["id"])
		}
	}
	for _, r := range d.Bags.Rows {
		for _, k := range []string{"buy", "craft"} {
			if r[k] != "0" && r[k] != "1" {
				bad("bags: %s %s must be 0 or 1", r["id"], k)
			}
		}
	}
	return errs
}
