package gamedata

import "fmt"

// UnlockData is how each class is opened (Data/Classes/unlocks.csv) and what that refers to.
type UnlockData struct {
	Unlocks, Classes, Guilds, Quests, Enemies *Table
}

// LoadUnlocks reads the class unlocks.
func LoadUnlocks(dir string) (*UnlockData, error) {
	d := &UnlockData{}
	for _, f := range []struct {
		dst **Table
		rel string
	}{
		{&d.Unlocks, "Classes/unlocks.csv"},
		{&d.Classes, "Classes/classes.csv"},
		{&d.Guilds, "Town/guilds.csv"},
		{&d.Quests, "Town/quests.csv"},
		{&d.Enemies, "Enemies/enemies.csv"},
	} {
		t, err := readTable(dir, f.rel)
		if err != nil {
			return nil, err
		}
		*f.dst = t
	}
	return d, nil
}

// Validate checks that every class has one way in, that it can be done, and that nobody starts without a class.
func (d *UnlockData) Validate() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	classes, enemies, quests, starts := map[string]bool{}, map[string]bool{}, map[string]int{}, map[string]bool{}
	for _, r := range d.Classes.Rows {
		classes[r["id"]] = true
		if r["about"] == "" {
			bad("classes: %s needs a line about it for the Class Book", r["id"])
		}
	}
	for _, r := range d.Enemies.Rows {
		enemies[r["id"]] = true
	}
	for _, r := range d.Quests.Rows {
		quests[r["guild"]]++
	}
	seen := map[string]bool{}
	for _, r := range d.Unlocks.Rows {
		id, ref, n := r["class"], r["ref"], r.Int("count")
		if !classes[id] || seen[id] {
			bad("unlocks: %q is unknown or listed twice", id)
		}
		seen[id] = true
		if r["how"] == "" || n < 1 {
			bad("unlocks: %s needs a count and a line that says how", id)
		}
		ok := true
		switch r["deed"] {
		case "start":
			starts[id] = true
		case "level":
			ok = n <= 20 && (ref == "" || (classes[ref] && ref != id))
		case "quests":
			ok = n <= quests[ref]
		case "kill":
			ok = enemies[ref]
		case "loot":
		default:
			bad("unlocks: %s has unknown deed %q", id, r["deed"])
		}
		if !ok {
			bad("unlocks: %s has a bad ref or count for %s", id, r["deed"])
		}
	}
	for id := range classes {
		if !seen[id] {
			bad("unlocks: %s has no way to be opened", id)
		}
	}
	if !starts["warrior"] {
		bad("unlocks: new players begin as a warrior, so that class must be open from the start")
	}
	return errs
}
