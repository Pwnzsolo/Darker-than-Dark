package gamedata

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

// listColumns are pipe-separated CSV columns emitted as Luau arrays.
var listColumns = map[string]bool{
	"classes": true, "families": true, "armor_families": true, "weapon_families": true,
	"template_families": true, "leads_to": true, "buys": true, "inputs": true, "themes": true,
}

// textColumns are never converted to numbers even if they look numeric.
var textColumns = map[string]bool{"color_hex": true, "id": true, "name": true}

// LuauSources maps output path (relative, e.g. "Items/ItemTemplates.luau") to CSV path under Data/.
var LuauSources = map[string]string{
	"Items/Rarities.luau":        "Items/rarities.csv",
	"Items/ItemTemplates.luau":   "Items/item_templates.csv",
	"Items/Affixes.luau":         "Items/affixes.csv",
	"Items/CarryRules.luau":      "Items/carry_rules.csv",
	"Items/Bags.luau":            "Items/bags.csv",
	"Loot/RarityWeights.luau":    "Loot/rarity_weights.csv",
	"Loot/LootTables.luau":       "Loot/loot_tables.csv",
	"Loot/Families.luau":         "Loot/families.csv",
	"Enemies/Enemies.luau":       "Enemies/enemies.csv",
	"Enemies/AiRules.luau":       "Enemies/ai_rules.csv",
	"Enemies/FloorPressure.luau": "Enemies/floor_pressure.csv",
	"Enemies/BossMoves.luau":     "Enemies/boss_moves.csv",
	"Combat/Attacks.luau":        "Combat/attacks.csv",
	"Combat/Projectiles.luau":    "Combat/projectiles.csv",
	"Combat/CombatRules.luau":    "Combat/combat_rules.csv",
	"Classes/Classes.luau":       "Classes/classes.csv",
	"Classes/Abilities.luau":     "Classes/abilities.csv",
	"Classes/Talents.luau":       "Classes/talents.csv",
	"Classes/TalentEffects.luau": "Classes/talent_effects.csv",
	"Classes/Ancestries.luau":    "Classes/ancestries.csv",
	"Classes/AncestryLooks.luau": "Classes/ancestry_looks.csv",
	"Classes/Effects.luau":       "Classes/effects.csv",
	"Classes/ClassRules.luau":    "Classes/class_rules.csv",
	"Classes/XpCurve.luau":       "Classes/xp_curve.csv",
	"Classes/XpRules.luau":       "Classes/xp_rules.csv",
	"Raid/RaidTimeline.luau":     "Raid/raid_timeline.csv",
	"Raid/Darkness.luau":         "Raid/darkness.csv",
	"Raid/Extractions.luau":      "Raid/extractions.csv",
	"Raid/Shrines.luau":          "Raid/shrines.csv",
	"Raid/ChestPerils.luau":      "Raid/chest_perils.csv",
	"Profile/Rules.luau":         "Profile/rules.csv",
	"Raid/RaidRules.luau":        "Raid/raid_rules.csv",
	"Raid/Dungeons.luau":         "Raid/dungeons.csv",
	"World/LightPalettes.luau":   "World/light_palettes.csv",
	"World/LayoutRules.luau":     "World/layout_rules.csv",
	"World/LayoutKinds.luau":     "World/layout_kinds.csv",
	"World/LayoutPacks.luau":     "World/layout_packs.csv",
	"Items/Consumables.luau":     "Items/consumables.csv",
	"World/Seasons.luau":         "World/seasons.csv",
	"Town/Trophies.luau":         "Town/trophies.csv",
	"Classes/Unlocks.luau":       "Classes/unlocks.csv",
	"World/Locks.luau":           "World/locks.csv",
	"Town/Merchants.luau":        "Town/merchants.csv",
	"Town/Stock.luau":            "Town/stock.csv",
	"Town/Recipes.luau":          "Town/recipes.csv",
	"Town/TownRules.luau":        "Town/town_rules.csv",
	"Town/Contracts.luau":        "Town/contracts.csv",
	"Town/Quests.luau":           "Town/quests.csv",
	"Town/Guilds.luau":           "Town/guilds.csv",
	"Town/GuildRanks.luau":       "Town/guild_ranks.csv",
}

var goUnicodeEscape = regexp.MustCompile(`\\u([0-9a-fA-F]{4})|\\U([0-9a-fA-F]{8})`)

// luauString quotes s for Luau: ASCII-only output, with Go's \uXXXX escapes rewritten to Luau's \u{XXXX}.
func luauString(s string) string {
	q := strconv.QuoteToASCII(s)
	return goUnicodeEscape.ReplaceAllStringFunc(q, func(m string) string { return `\u{` + m[2:] + `}` })
}

func luauValue(col, v string) string {
	if listColumns[col] {
		if v == "" {
			return "{}"
		}
		parts := strings.Split(v, "|")
		q := make([]string, len(parts))
		for i, p := range parts {
			q[i] = luauString(p)
		}
		return "{ " + strings.Join(q, ", ") + " }"
	}
	if !textColumns[col] && !strings.HasSuffix(col, "_hex") && v != "" {
		if _, err := strconv.ParseFloat(v, 64); err == nil {
			return v
		}
	}
	return luauString(v)
}

func luauKey(k string) string {
	for i, c := range k {
		if !(c == '_' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (i > 0 && c >= '0' && c <= '9')) {
			return "[" + luauString(k) + "]"
		}
	}
	return k
}

// RenderLuau renders one CSV table as a frozen Luau array of records.
func RenderLuau(t *Table) string {
	var b strings.Builder
	fmt.Fprintf(&b, "--!strict\n-- GENERATED from Data/%s by tools/datacheck. Do not edit by hand.\n\nreturn table.freeze({\n", t.Name)
	for _, r := range t.Rows {
		b.WriteString("\ttable.freeze({ ")
		fields := make([]string, 0, len(t.Header))
		for _, h := range t.Header {
			fields = append(fields, luauKey(h)+" = "+luauValue(h, r[h]))
		}
		b.WriteString(strings.Join(fields, ", "))
		b.WriteString(" }),\n")
	}
	b.WriteString("})\n")
	return b.String()
}

// WriteLuau generates every module under outDir. With check=true it writes nothing and returns
// the files that are missing or out of date.
func WriteLuau(dataDir, outDir string, check bool) ([]string, error) {
	var stale []string
	keys := make([]string, 0, len(LuauSources))
	for k := range LuauSources {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	for _, out := range keys {
		t, err := readTable(dataDir, LuauSources[out])
		if err != nil {
			return nil, err
		}
		content := RenderLuau(t)
		path := filepath.Join(outDir, out)
		old, _ := os.ReadFile(path)
		if string(old) == content {
			continue
		}
		stale = append(stale, path)
		if check {
			continue
		}
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			return nil, err
		}
		if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
			return nil, err
		}
	}
	return stale, nil
}
