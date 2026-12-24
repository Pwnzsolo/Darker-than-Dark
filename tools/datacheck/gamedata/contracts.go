package gamedata

import (
	"fmt"
	"strings"
)

var openTargets = set("chest", "chest_small", "chest_large", "sealed_gate", "door")
var extractTargets = set("lift", "rope_climb", "sealed_gate", "last_light")

// validateContracts checks guilds, ranks and contracts (Core/Contracts).
func (d *Data) validateContracts() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	guilds, enemies, families := map[string]bool{}, map[string]bool{}, map[string]bool{}
	for _, g := range d.Guilds.Rows {
		guilds[g["id"]] = true
	}
	for _, e := range d.Enemies.Rows {
		enemies[e["id"]] = true
	}
	for _, t := range d.Templates.Rows {
		families[t["family"]] = true
	}

	rank, rep, titles := map[string]int{}, map[string]int{}, map[string]bool{}
	for _, r := range d.GuildRanks.Rows {
		g := r["guild"]
		if !guilds[g] {
			bad("guild_ranks: unknown guild %q", g)
		}
		if r.Int("rank") != rank[g]+1 || r.Int("rep") <= rep[g] {
			bad("guild_ranks: %s rank %s must follow the one before and need more reputation", g, r["rank"])
		}
		rank[g], rep[g] = r.Int("rank"), r.Int("rep")
		if !strings.HasPrefix(r["title"], "cos_title_") || titles[r["title"]] {
			bad("guild_ranks: title %q must be unique and start with cos_title_", r["title"])
		}
		titles[r["title"]] = true
	}

	ids, starters := map[string]bool{}, map[string]int{}
	for _, c := range d.Contracts.Rows {
		id, target := c["id"], c["target"]
		if ids[id] {
			bad("contracts: duplicate id %s", id)
		}
		ids[id] = true
		if !guilds[c["guild"]] {
			bad("contracts: %s has unknown guild %q", id, c["guild"])
		}
		ok := false
		switch c["kind"] {
		case "kill":
			ok = enemies[target]
		case "bring":
			ok = d.TemplateByID[target] != nil || families[target]
		case "open":
			ok = openTargets[target]
		case "extract":
			ok = extractTargets[target] && c.Int("count") == 1
		}
		if !ok {
			bad("contracts: %s has a bad kind, target or count", id)
		}
		if c.Int("count") < 1 || c.Int("weight") < 1 || c.Int("gold") < 1 || c.Int("rep") < 1 {
			bad("contracts: %s needs a count, weight, gold and reputation", id)
		}
		if c.Int("needs_layer") < 1 || c.Int("needs_layer") > 3 || c.Int("min_rank") > rank[c["guild"]] {
			bad("contracts: %s needs a layer from 1 to 3 and a rank that exists", id)
		}
		if c.Int("needs_layer") == 1 && c.Int("min_rank") == 0 {
			starters[c["guild"]]++
		}
	}
	// Five offers a day plus two held ones, for a new player on a one-layer map.
	total := 0
	for g := range guilds {
		total += starters[g]
		if starters[g] < 3 {
			bad("contracts: %s needs at least 3 contracts for new players on layer 1", g)
		}
	}
	if total < 7 {
		bad("contracts: need at least 7 contracts for new players on layer 1")
	}
	return errs
}
