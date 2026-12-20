# Risk Register

Version 0.1 · 2026-12-20 · Scale: Likelihood / Impact = Low, Med, High

| ID | Risk | L | I | Mitigation | Owner |
|---|---|---|---|---|---|
| R-01 | **Scope vs. team size.** The genre leader was built by an experienced studio team. A full commercial game is a multi-year effort. | High | High | Vertical-slice gate at M4 before scaling; cut content, not quality; buy assets rather than build | Lead |
| R-02 | **Engine work bottleneck.** Unreal only runs on the desktop (laptop can't run UE5: integrated GPU, 5.7 GB RAM); cloud agents cannot build or playtest. Engine work depends on the partner account's desktop. | High | High | Text-first (C++, CSV); batch PC sessions; later a cloud GPU build machine or self-hosted CI runner (cost, needs approval) | Lead |
| R-03 | **Art pipeline.** AI 3D/animation tools are not production-ready for hero characters, weapons and armour; licensing varies by tool. | High | High | Fab/asset-store kits + kitbashing for environments; AI-gen only for props/concepts, each checked for licence; budget for contract artists after M4 | Lead + Michael |
| R-04 | **Melee netcode feel.** Directional melee under latency feels unfair without lag compensation. | Med | High | Server rewind hit validation in M1; latency test gates | Gameplay |
| R-05 | **Item duplication / economy exploits.** | Med | High | Ledger with item UIDs, escrow, idempotent commits, fuzz tests, audit logs | Online |
| R-06 | **Legal / IP proximity.** Working name "Darker than Dark" is very close to "Dark and Darker" (trademark confusion risk); genre similarity draws scrutiny. | Med | High | Choose a distinct commercial title; clean-room design; asset register with licence for every file; trademark check before announcing | Michael |
| R-07 | **Player liquidity.** Extraction games need enough concurrent players; low population = long queues = death spiral. | High | High | Few queues, region consolidation, PvE-friendly "Low Delve", playtest community before launch | Lead |
| R-08 | **Cheating** (wallhacks, ESP are especially harmful in a stealth/sound game). | High | Med | Server authority; relevancy culling of hidden players; Easy Anti-Cheat (free via EOS) | Online |
| R-09 | **Experimental engine features** (Iris, Mover, Unreal MCP) change or break. | Med | Med | Stable systems in shipping paths; MCP only as dev tooling | Lead |
| R-10 | **Server costs** exceed revenue. | Med | Med | Linux servers, 2 vCPU target, on-demand hosting; cost model at M4 and M7 | Lead |
| R-11 | **Single machine, single person.** PC failure or unavailability stalls everything; unpushed work lost. | Med | High | Everything in Git, pushed daily; backups; documented setup script | Michael + Lead |
| R-12 | **Performance vs. fidelity.** Lumen + fog + many lights in dark interiors is expensive. | Med | Med | Budgets in architecture doc; Lumen Lite/MegaLights; profile from M1 | Engine Integrator |
| R-13 | **Agent consistency.** Multiple agents making incompatible choices. | Med | Med | Decision log, single architecture doc, lead review on every PR | Lead |
