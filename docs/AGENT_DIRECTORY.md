# Agent Directory

Version 2.0 · 2026-12-24 (updated for Roblox, D-021)

## 1. What is actually available (assessed 2026-12-20)

| Resource | What it is | Strengths | Limits |
|---|---|---|---|
| **Lead (this thread)** | Claude Opus 5.5, persistent project thread | Architecture, design, review, integration, research, coding | One context; cannot run Roblox Studio in the cloud |
| **Worker threads** | Separate Claude sessions the project coordinator can start on request, each with its own cloud container | Persistent, parallel, full coding + test ability in Linux/Docker; can open PRs | No GPU, no Roblox Studio (Linux); can run Lune tests, generators and CI; 4 cores / 15 GB RAM; containers' local disk is wiped within 30 days (work must live in Git) |
| **Sub-agents** (spawned by a thread) | Short-lived helpers: general-purpose, Explore (read-only search), Plan (architecture); models Opus, Sonnet, Haiku, Fable | Parallel research, broad code search, focused one-off tasks | No memory after the task; expensive if overused; must be reviewed |
| **PC session** (Remote Control on Michael's PC) | Claude Code running on your PC with your tools | The **only** place Roblox Studio runs: Rojo sync, Studio MCP (script edits, Luau execution, playtests, input simulation, screenshots) | Only while your PC is on and Remote Control approved; one at a time |
| **Folder access** on your PC | Read/write files in an approved folder | Moving files, inspecting logs/screenshots | Cannot run programs |
| **Browser** (built-in browser on your PC) | Web research and forms | Docs, store pages | Never used to buy, sign up or publish without approval |

| **Laptop (LAPTOP-H9OMEVKT)** | Michael's machine for this account; this project's threads run against it | Local files, possibly builds (specs pending) | Laptop GPU/thermals may limit UE5 editor work |
| **Partner team (second account)** | Another Claude account on Michael's desktop PC, plus a human team member directing agents | A second, independent workforce; the desktop is the likely engine build/test machine | Different account: no shared project chat or files. Coordination only through Git and shared cloud storage |

Not yet verified: the laptop's GPU, RAM, disk, OS and whether Unreal is installed (the PC was offline during assessment).

## 2. Team structure (functions mapped to real agents)

Rule: **as few standing agents as possible**; add one only when a lane has enough queued work to keep it busy.

| Lane | Covers functions | Agent | Runs where | Starts |
|---|---|---|---|---|
| **Lead / PM / Architect / QA lead** | A, H (review, integration, test standards) | This thread | Cloud + directs PC session | Now |
| **Engine Integrator** | B, D, E, G work that needs the editor; builds, multi-client tests | PC session (Remote Control) | Your PC | M0 (toolchain setup) |
| **Gameplay Engineer** | B (combat, GAS, classes, inventory, loot code), E (AI code) | Worker thread | Cloud, C++ in Git branches | M1 |
| **Online Engineer** | C (backend, ledger, matchmaking, server-to-server, anti-cheat) | Worker thread | Cloud, fully testable in Docker | M0/M1 |
| **Design & Data** | B/D/E/F/G specs, balance spreadsheets, loot tables, level layouts, audio and UI specs | Sub-agents on demand, later a worker thread | Cloud | M2 |

Max concurrently: Lead + 2 worker threads + 1 PC session. More would just queue behind the single PC.

## 2b. Working with the partner team
- **Git is the contract.** All cross-team work goes through the shared repo: issues for tasks, PRs for deliverables, the docs in `/docs` as the single source of truth.
- Partner work packages are written as GitHub issues with the same fields as internal tasks (deliverable, dependencies, acceptance criteria).
- Good fits for the partner team: engine-bound work on the desktop (builds, editor/level work, playtests, profiling), art/audio sourcing, and anything a human needs to judge by playing.
- This thread stays the architecture authority: partner PRs get the same lead review before merge.
- For now (per Michael, 2026-12-20) work continues with this account's own agents; partner packages start once the repo exists.

## 3. Delegation contract (every task)
1. Task, deliverable, dependencies, acceptance criteria written in TASK_TRACKER.md.
2. Worker reads TECHNICAL_ARCHITECTURE.md and DECISION_LOG.md before starting; may not change architecture.
3. Worker delivers a PR with tests and a short decision note.
4. Lead reviews, PC session builds and runs tests, lead merges.
5. Only one agent may hold a lock on any `.uasset` or shared C++ module at a time.

## 4. Reliability record
Filled in as work completes: tasks delivered, review rework rate, test pass rate, regressions introduced.

| Agent | Tasks | First-pass accepted | Regressions | Notes |
|---|---|---|---|---|
| Lead | 1 (foundation docs) | n/a | 0 | |


## Roblox update (2026-12-24)
Studio runs on Michael's laptop. The lead writes and tests pure logic in the cloud and pushes to `main`; a Remote Control session on the laptop pulls, runs `rojo serve`, and drives Studio through its built-in MCP server for playtests. Open Cloud Luau Execution (5-minute tasks, no physics) can later run engine tests from CI once the experience is published under the group.
