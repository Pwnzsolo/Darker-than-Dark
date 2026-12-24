# Development Roadmap (Roblox)

Version 2.0 · 2026-12-24 · Unreal-era roadmap: `archive/unreal-docs/DEVELOPMENT_ROADMAP.md`

## R0 · Setup (in progress)
- [x] Repo restructured; Unreal backend and docs archived
- [x] Rojo project, toolchain (`rokit.toml`), StyLua/Selene config
- [x] CSV → Luau data generator with CI staleness check
- [x] Pure Luau core: `Rng`, `Loot`, `RaidLedger` with Lune tests and 10,000-raid fuzz
- [x] CI: data validation + Luau format, lint and tests
- [ ] Studio on the laptop connected through its MCP server; Rojo syncing; boot scripts print OK in a 2-client playtest
- [ ] KnightShyft Studios Roblox group (100 Robux, on hold; needed before R2)

## R1 · First Blood: first playable (~3–5 weeks)
One unpublished raid place, greybox rooms, Server Authority on.
- Warrior: movement (slower, tense pace), sprint, light/heavy attack, block, parry, stamina.
- Hollowed AI (hearing-driven), torch and light levels, darkness.
- Chests with loot from `Core/Loot`, raid inventory with weight, lootable bodies.
- One Lift extraction. 2–4 players.
- **Research spike:** hiding unseen players from clients (anti-ESP).

**Done when:** 4 clients in a Studio playtest can fight, loot, die, be looted and extract; speed/teleport cheats are rejected; melee feels fair at 150 ms simulated latency; Michael signs off on the feel.

## R2 · First Raid (~5–7 weeks)
Lanternhold hub place, ProfileStore stash with `RaidLedger` escrow, parties, queue → reserved raid server → back, Abbey layers 1–2 greybox, Rising Murk, Rope Climb, 3 enemy types. **Requires the published experience under the group.**

## R3 · Four Paths (~6–8 weeks)
Mage, Rogue, Ranger; full equipment and affixes; Sealed Gate; contracts.

## R4 · Vertical Slice (~8–10 weeks)
Abbey art pass, the Abbess, audio, UI, gamepad + touch controls, closed friends playtest (private).

## R5 · Launch prep (~4 weeks)
Cosmetic shop and cosmetic-only season pass, content maturity questionnaire (target: Moderate, D-022), analytics, moderation/reporting.

## R6 · Public launch
Soft launch, retention metrics, iterate.

## Systems first, and why
1. **Server-authoritative movement + melee.** The game is fighting in the dark; if that isn't fair and fun, nothing else matters.
2. **Item uids + raid ledger.** Duplication bugs destroy extraction economies; the rules are already tested.
3. **Light and darkness.** The identity; must be felt in R1, not bolted on.
4. **Extraction loop**, then content.
