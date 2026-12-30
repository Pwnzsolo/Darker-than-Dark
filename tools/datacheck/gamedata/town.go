package gamedata

import (
	"fmt"
	"math"
	"strconv"
	"strings"
)

// validateTown checks merchants, stock, recipes and town rules (Core/Merchant, Crafting, Upgrade, Party),
// and that nothing in town makes gold out of nothing.
func (d *Data) validateTown() []string {
	var errs []string
	bad := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }

	families := map[string]bool{}
	for _, t := range d.Templates.Rows {
		families[t["family"]] = true
	}
	merchants, bestCut, bestBuy := map[string]bool{}, map[string]float64{}, math.Inf(1)
	for _, m := range d.Merchants.Rows {
		id := m["id"]
		if merchants[id] {
			bad("merchants: duplicate id %s", id)
		}
		merchants[id] = true
		cut, mult := m.Float("sell_cut"), m.Float("buy_mult")
		if cut <= 0 || cut >= 1 || mult <= 1 {
			bad("merchants: %s must buy for less than the value and sell for more", id)
		}
		bestBuy = math.Min(bestBuy, mult)
		for _, name := range m.List("buys") {
			fams := d.FamilyGroup[name]
			if fams == nil {
				fams = []string{name}
			}
			for _, f := range fams {
				if !families[f] {
					bad("merchants: %s buys unknown family %q", id, f)
				}
				bestCut[f] = math.Max(bestCut[f], cut)
			}
		}
	}
	for f := range families {
		if bestCut[f] == 0 && f != "currency" {
			bad("merchants: nobody buys family %q", f)
		}
	}

	sold, lastRank := map[string]bool{}, map[string]int{}
	for _, r := range d.Stock.Rows {
		ref := r["ref"]
		if !merchants[r["merchant"]] {
			bad("stock: unknown merchant %q", r["merchant"])
		}
		switch r["entry_type"] {
		case "item":
			if d.TemplateByID[ref] == nil {
				bad("stock: unknown item %q", ref)
			}
			sold[ref] = true
		case "item_family":
			if d.FamilyGroup[ref] == nil {
				bad("stock: unknown family group %q", ref)
			}
		default:
			bad("stock: %s has invalid entry_type %q", ref, r["entry_type"])
		}
		// Rare and better gear only comes from the dungeon.
		if r.Int("rarity") < 0 || r.Int("rarity") > 2 {
			bad("stock: %s may not be better than Fine", ref)
		}
		if r.Int("qty_min") < 1 || r.Int("qty_min") > r.Int("qty_max") || r.Int("offers_min") > r.Int("offers_max") {
			bad("stock: %s has bad quantities", ref)
		}
		// Shelves that trust opens come after the others, so opening one never changes what the rest hold.
		if n := r.Int("min_rank"); n < lastRank[r["merchant"]] || n > 4 {
			bad("stock: %s must follow the rows that need less trust, 4 at most", ref)
		}
		lastRank[r["merchant"]] = r.Int("min_rank")
	}

	recipes := map[string]bool{}
	for _, r := range d.Recipes.Rows {
		id, out := r["id"], d.TemplateByID[r["output"]]
		if recipes[id] {
			bad("recipes: duplicate id %s", id)
		}
		recipes[id] = true
		if out == nil || r.Int("quantity") < 1 || r.Int("gold") < 0 || len(r.List("inputs")) == 0 {
			bad("recipes: %s needs a known output, a quantity, gold and inputs", id)
			continue
		}
		sellIn, buyIn := r.Float("gold"), r.Float("gold")
		for _, input := range r.List("inputs") {
			ref, n, _ := strings.Cut(input, ":")
			t, qty := d.TemplateByID[ref], 0
			qty, _ = strconv.Atoi(n)
			if t == nil || qty < 1 {
				bad("recipes: %s has a bad input %q", id, input)
				continue
			}
			if !sold[ref] {
				bad("recipes: nobody sells %s, needed for %s", ref, id)
			}
			sellIn += t.Float("base_value") * float64(qty) * bestCut[t["family"]]
			buyIn += t.Float("base_value") * float64(qty) * bestBuy
		}
		value := out.Float("base_value") * r.Float("quantity")
		if sell := value * bestCut[out["family"]]; sell > sellIn+1e-9 {
			bad("recipes: %s sells for %.1f but only uses up %.1f, which makes gold", id, sell, sellIn)
		}
		if buyIn >= value*bestBuy {
			bad("recipes: %s costs %.1f in bought materials, more than buying it", id, buyIn)
		}
	}

	rules := map[string]float64{}
	for _, r := range d.TownRules.Rows {
		rules[r["param"]] = r.Float("value")
	}
	for _, k := range []string{
		"restock_s", "repair_share", "refit_share", "add_affix_share", "improve_share", "improve_steps",
		"party_max", "invite_s", "ready_check_s", "raid_parties", "queue_wait_s",
		"wear_per_hit", "talent_change_gold", "trade_wait_s", "trade_ask_s", "trade_items",
	} {
		if rules[k] <= 0 {
			bad("town_rules: %s must be present and positive", k)
		}
	}
	if rules["raid_parties"] > 4 {
		bad("town_rules: raid_parties can't be above 4, a map has four corners")
	}
	for f, cut := range bestCut {
		if rules["refit_share"] < cut {
			bad("town_rules: refit_share must be at least the sell cut for %s", f)
			break
		}
	}
	return errs
}
