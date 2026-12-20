# Build and Test Instructions

Version 0.1 · 2026-12-20 · Status: **placeholder until the repo and PC toolchain exist (T-006 to T-009).**

## Machines (T-005, checked 2026-12-20)
| Machine | Specs | Role |
|---|---|---|
| Laptop LAPTOP-H9OMEVKT (this account) | Win 11 Home, Ryzen 3 7320U 4C/8T, Radeon 610M integrated (~2 GB shared), 5.7 GB usable RAM, 256 GB SSD (52 GB free). VS Community 2026 (desktop C++ only), Epic Launcher, no UE; GitHub Desktop but no Git/LFS on PATH; WSL available, no Docker | **Not viable for UE5.** Docs, design data, Git, scripting, reviewing builds |
| Desktop (partner account) | Specs to collect | Intended engine build/test machine |

## Required on the engine build machine
- Windows 10/11 64-bit
- GPU: RTX 3070 / RX 6800 class or better recommended for UE5 editor with Lumen
- RAM: 32 GB minimum, 64 GB recommended
- Disk: 300 GB+ free on an SSD (engine ~100 GB, project, derived data cache, builds)
- Unreal Engine 5.9 (Epic Games Launcher, free)
- Visual Studio (version required by UE 5.9) with "Game development with C++" workload, Community edition is free for individuals
- Linux cross-compile toolchain for UE (for dedicated server builds)
- Git + Git LFS, Docker Desktop, Claude Code

## Planned commands (to be implemented)
```
scripts/build.ps1 -Target Editor|Client|Server -Config Development|Shipping
scripts/test.ps1  -Suite Unit|Functional|Multiplayer
scripts/run-local-raid.ps1 -Clients 4        # dedicated server + 4 clients, 150ms simulated latency
backend/: docker compose up && go test ./...
```

## Test policy
- Every PR: unit tests + affected functional tests.
- Every merge to main: full multiplayer test suite on the PC.
- A feature is complete only when its acceptance criteria tests pass and it is integrated on main.
