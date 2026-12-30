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
	merchants, recipes := map[string]bool{}, map[string]bool{}
	for _, m := range d.Merchants.Rows {
		merchants[m["id"]] = true
	}
	for _, r := range d.Recipes.Rows {
		recipes[r["id"]] = true
	}
	for _, g := range d.Guilds.Rows {
		guilds[g["id"]] = true
		if !merchants[g["merchant"]] {
			bad("guilds: %s needs a merchant of its own, not %q", g["id"], g["merchant"])
		}
		delete(merchants, g["merchant"])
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
		if r["recipe"] != "" && !recipes[r["recipe"]] {
			bad("guild_ranks: unknown recipe %q", r["recipe"])
		}
	}

	goal := func(c Row) bool {
		if n := len(c["goal"]); n == 0 || n > 28 {
			return false // the list on screen has one short line for it
		}
		switch target := c["target"]; c["kind"] {
		case "kill":
			return enemies[target]
		case "bring":
			return d.TemplateByID[target] != nil || families[target]
		case "open":
			return openTargets[target]
		case "extract":
			return extractTargets[target] && c.Int("count") == 1
		}
		return false
	}
	ids, starters := map[string]bool{}, map[string]int{}
	for _, c := range d.Contracts.Rows {
		id := c["id"]
		if ids[id] {
			bad("contracts: duplicate id %s", id)
		}
		ids[id] = true
		if !guilds[c["guild"]] {
			bad("contracts: %s has unknown guild %q", id, c["guild"])
		}
		if !goal(c) {
			bad("contracts: %s has a bad kind, target, count or goal", id)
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
	// The merchants' own quests, one after the other.
	step := map[string]int{}
	for _, q := range d.Quests.Rows {
		id, g := q["id"], q["guild"]
		if ids[id] {
			bad("quests: duplicate id %s", id)
		}
		ids[id] = true
		if !guilds[g] || q.Int("step") != step[g]+1 {
			bad("quests: %s needs a known guild and the next step", id)
		}
		step[g] = q.Int("step")
		if !goal(q) || q.Int("count") < 1 || q.Int("gold") < 1 || q.Int("rep") < 1 {
			bad("quests: %s has a bad kind, target, goal, count, gold or reputation", id)
		}
	}
	for g := range guilds {
		if step[g] == 0 {
			bad("quests: %s has none", g)
		}
	}
	return errs
}
