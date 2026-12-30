# Game Data

Design data as CSV, the single source of truth for numbers. Unreal imports these into Data Tables; the backend reads them too.

| Folder | Contents |
|---|---|
| `Items/` | `rarities.csv` (6 tiers), `item_templates.csv` (weapons, armour, jewellery, consumables, valuables), `affixes.csv` (rolled properties), `bags.csv`, `consumables.csv` (what belt items do) |
| `Loot/` | `loot_tables.csv` (what each source can drop), `rarity_weights.csv` (rarity odds by source and layer), `families.csv` |
| `Enemies/` | `enemies.csv` (every monster and boss), `ai_rules.csv` (how they behave), `floor_pressure.csv` (how hard a pack presses a player on each floor, D-062), `boss_moves.csv` (each boss's special moves) |
| `Classes/` | `classes.csv` (stats, resources, allowed gear), `abilities.csv` (8 abilities and 2 ultimates per class), `talents.csv` (26 per class) and `talent_effects.csv` (what each talent changes), `effects.csv` (what each ability does, as numbers), `class_rules.csv` (casting, trap, ability choice and talent rules), `xp_curve.csv` and `xp_rules.csv` (levels 1 to 15), `ancestries.csv` (one small bonus each), `ancestry_looks.csv` (appearance options, free or premium) |
| `Raid/` | `darkness.csv` (when each floor closes, D-049), `raid_timeline.csv` (28-min raid, Murk phases, Last Light), `extractions.csv`, `raid_rules.csv` |
| `Town/` | `merchants.csv` (who buys what, and prices), `stock.csv` (what they sell), `recipes.csv` (crafting), `town_rules.csv` (restock timer, smith costs, party limits), `quests.csv` (the merchants' own quests, in order), `contracts.csv` (daily quests), `guilds.csv`, `guild_ranks.csv` (titles and recipes) |
| `World/` | `light_palettes.csv` (light colours), `layout_rules.csv`, `layout_kinds.csv`, `layout_packs.csv` (raid layout generator), `locks.csv` (which key opens what) |
| `Combat/` | `attacks.csv` (attack timings, stamina, damage multipliers), `projectiles.csv` (arrow and bolt flight) |

After any change: `cd backend && go run ./cmd/datacheck -data ../Data -report ../docs/balance/LOOT_REPORT.md && go test ./gamedata`. CI rejects data that breaks references or the loot-curve targets in `backend/gamedata/gamedata_test.go`.
