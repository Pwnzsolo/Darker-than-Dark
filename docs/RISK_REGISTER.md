# Risk Register

Version 2.0 · 2026-12-24 (Roblox) · Scale: Likelihood / Impact = Low, Med, High

| ID | Risk | L | I | Mitigation | Owner |
|---|---|---|---|---|---|
| R-01 | **Scope vs. team size.** The genre leader was built by an experienced studio team. A full commercial game is a multi-year effort. | High | High | Vertical-slice gate at M4 before scaling; cut content, not quality; buy assets rather than build | Lead |
| R-02 | **Studio work bottleneck.** Studio runs only on Michael's laptop (integrated GPU, 5.7 GB RAM; fine for greybox, tight for big maps); cloud threads cannot playtest. | Med | High | Pure logic in Core/ tested in CI; Studio MCP driven over Remote Control; batch Studio sessions; desktop later | Lead |
| R-03 | **Art pipeline.** Roblox art needs meshes, animations and audio; AI tools uneven; licences vary. Uploads must wait for the group (D-023). | High | High | Greybox first; Creator Store assets with licence check; contract artists after the vertical slice (budget needs approval) | Lead + Michael |
| R-04 | **Melee feel under Server Authority.** PvP contact always mispredicts; 8 animation tracks per Animator. | Med | High | Server-decided hits in BindToSimulation, generous windups, 150 ms latency test gate in R1 | Gameplay |
| R-05 | **Item duplication / economy exploits.** | Med | High | Item uids, one server per save, claims before another player's item is kept (D-046); fuzz tests with crashes and failing saves in CI. Real DataStores still to be tried (SPEC_ITEM_LEDGER §8) | Online |
| R-06 | **Legal / IP proximity.** Working name "Darker than Dark" is very close to "Dark and Darker" (trademark confusion risk); genre similarity draws scrutiny. | Med | High | Choose a distinct commercial title; clean-room design; asset register with licence for every file; trademark check before announcing | Michael |
| R-07 | **Player liquidity.** Extraction games need enough concurrent players; low population = long queues = death spiral. | High | High | Few queues, region consolidation, PvE-friendly "Low Delve", playtest community before launch | Lead |
| R-08 | **Cheating (ESP/wallhacks).** Roblox has no per-player replication filter, so hidden players reach every client. Exploits run client-side. | High | High | Server authority everywhere; R1 research spike on server-managed proxy characters; audio gated on server; reporting | Online |
| R-09 | **Platform features change.** Server Authority and Studio MCP are new; Roblox policy and fees can change. | Med | Med | Pin tool versions; keep logic pure and engine-agnostic; follow DevForum release notes | Lead |
| R-10 | **Server CPU and DataStore quotas.** Roblox hosts for free, but servers are shared and limited. | Med | Med | 18-player raids, AI sleeping, save only on extraction + autosave; profile in R2 | Lead |
| R-11 | **Single machine, single person.** PC failure or unavailability stalls everything; unpushed work lost. | Med | High | Everything in Git, pushed daily; backups; documented setup script | Michael + Lead |
| R-12 | **Performance on low-end devices.** Many Roblox players are on phones; darkness and fog must still read. | Med | Med | Lighting budgets, StreamingEnabled, test on a phone from R4 | Lead |
| R-13 | **Agent consistency.** Multiple agents making incompatible choices. | Med | Med | Decision log, single architecture doc, lead review on every PR | Lead |
| R-14 | **Group ownership.** Assets, packages or keys created under a personal account may break after transfer to a group. | Med | Med | D-023: unpublished place only until the group exists; group required before R2 (100 Robux, Michael) | Michael |
| R-15 | **Audience fit.** Roblox skews young; Moderate (9+) rating limits gore and some horror. | Med | Med | Tone through darkness and sound, not gore; maturity questionnaire in R5 (D-022) | Lead + Michael |
