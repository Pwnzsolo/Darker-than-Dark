# Lewter

_Repository name is the original WIP name; the working title is **Lewter**._

A first-/third-person PvPvE extraction game set in the sunken kingdom of Vael, built on **Roblox** (free to play; money never affects gameplay). KnightShyft Studios.

- Code: Luau in `src/`, synced into Roblox Studio with Rojo. Pure game rules in `src/shared/Core` are tested with Lune.
- Game data: CSVs in `Data/`, validated and turned into Luau by `tools/datacheck`.
- Docs: [`docs/`](docs/) are the single source of truth. Start with `docs/ROBLOX_MIGRATION_PLAN.md`, `docs/TECHNICAL_ARCHITECTURE.md` and `docs/DECISION_LOG.md`.
- Setup and daily commands: `docs/BUILD_AND_TEST_INSTRUCTIONS.md`.
- Unreal-era work is kept in `archive/` for reference.

## Contributing (humans and agents)
1. Read `docs/TECHNICAL_ARCHITECTURE.md` and `docs/DECISION_LOG.md` first. Don't change architecture without a decision entry.
2. Code lives in Git, never only in Studio. Don't edit `src/shared/Data/Generated` by hand.
3. Run `lune run tests/run`, `stylua src tests` and `selene src` before pushing; CI runs the same.
4. No asset uploads, packages, monetization items or API keys until the KnightShyft Studios group exists (D-023).
