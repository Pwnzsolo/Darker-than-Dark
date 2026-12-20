# Lewter
\n_Repository name is the original WIP name; the working title is now **Lewter**._

Working title. A first-/third-person PvPvE extraction game set in the sunken kingdom of Vael. KnightShyft Studios.

- Engine: Unreal Engine 5.9 (C++ + Gameplay Ability System), dedicated Linux servers
- Backend: Nakama + PostgreSQL item ledger (`backend/`, coming in M0)
- Docs: [`docs/`](docs/) are the single source of truth. Start with `docs/EXECUTIVE_REPORT.md`, then `docs/TECHNICAL_ARCHITECTURE.md` and `docs/DECISION_LOG.md`.

## Contributing (humans and agents)
1. Read `docs/TECHNICAL_ARCHITECTURE.md` and `docs/DECISION_LOG.md` before starting. Don't change architecture without a decision entry.
2. One branch and one PR per task from `docs/TASK_TRACKER.md` or a GitHub issue.
3. Lock `.uasset`/`.umap` files with `git lfs lock` before editing.
4. Every PR includes tests and is reviewed by the lead before merge.

Requires Git LFS: `git lfs install` before cloning.
