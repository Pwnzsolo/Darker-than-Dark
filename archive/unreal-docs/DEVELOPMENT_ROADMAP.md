# Development Roadmap

Version 0.1 · 2026-12-20

**Key revision to the original phase plan:** multiplayer moves from Phase 3 into the first prototype. Retrofitting server authority onto a single-player prototype is the most common and most expensive mistake in this genre. From the first line of gameplay code, everything runs on a dedicated server with clients.

Time estimates assume: one Claude lead, 2–3 worker threads, engine work on Michael's PC, Michael reviewing weekly, and asset-store art. They are rough and will be re-estimated after M1.

---

## M0 · Foundation (now → ~2 weeks)
- [x] Environment and agent assessment
- [x] Engine and stack recommendation
- [x] Core documents v0.1
- [ ] Creative Director approves engine, perspective, title direction
- [ ] Private GitHub repo with Git LFS and file locking
- [ ] PC toolchain: UE 5.9, Visual Studio, Claude Code, Unreal MCP plugin
- [ ] Empty UE C++ project with module layout, builds client + Linux server
- [ ] Backend skeleton (Nakama + Postgres in Docker) with CI tests

**Done when:** the empty project builds editor, Windows client and Linux dedicated server from a script on the PC, and CI is green.

## M1 · "First Blood": networked combat sandbox (~4–6 weeks)
- Dedicated server + 2–4 clients on one PC.
- Warrior: movement, sprint, light/heavy attack, directional block, 1 ability, all via GAS.
- One enemy (Hollowed) with sound-reactive AI.
- One greybox test room, 2 chests, raid inventory grid, pick up / drop / equip.
- Death drops a lootable body; one Lift extraction.
- Torch and basic light level.

**Done when (measurable):**
1. Automated test: 4 clients connect, fight, one dies, another loots the body, one extracts. Passes 20/20 runs.
2. At 150 ms simulated latency + 2% packet loss, melee hits register as expected in ≥ 95% of scripted test swings.
3. No client-side code path can change health, inventory or extraction state (code review checklist + tests).
4. Michael plays it and signs off that the melee "feels promising".

## M2 · "First Raid": the full loop, greyboxed (~6–8 weeks)
- Backend: accounts, stash, escrow, extraction commit, raid allocation; anti-dupe tests.
- Party of 1–3, queue → raid → results screen → stash.
- Sunken Abbey layer 1–2 greybox, Rising Murk, Lift + Rope Climb.
- 3 enemy types, loot tables, 4 rarity tiers, weight.

**Done when:** 6 players in 2 parties complete 10 consecutive raids locally with correct persistence; a fuzz test of 10,000 simulated raids produces zero duplicated or lost item UIDs.

## M3 · "Four Paths": all classes and equipment (~8–10 weeks)
- Mage, Rogue, Ranger with 6 abilities and 8 perks each.
- Full equipment slots, affixes, sets, durability, Light & Dark stealth.
- Sealed Gate extraction, contracts v1.

**Done when:** internal playtests of each class; every ability has an automated test; balance spreadsheet within agreed targets.

## M4 · "Vertical Slice" (~10–14 weeks)
- Sunken Abbey fully dressed at target visual quality, all 3 layers.
- The Abbess Below boss; 6–7 enemy types.
- Audio pass (footsteps, ambience, combat, extraction cues), HUD/inventory/lobby UI pass.
- 18-player raid on a cloud dedicated server (needs approval, a few dollars per test).
- Performance budgets met on min and recommended spec.

**Done when:** an 18-player session runs 30 minutes with no server hitch above 50 ms, min-spec PC holds 60 fps, and outside playtesters (friends) complete raids and report fun.

**This is the decision gate** for funding art, a Steam page, and wider playtests.

## M5 · Content (months)
Gallowmere and Deepworks maps, more enemies and bosses, puzzles, crafting, guild reputation, progression.

## M6 · Polish and optimization
Animation refinement, network optimization (Iris evaluation), Easy Anti-Cheat, UI/UX polish, controller prototype, security testing.

## M7 · Commercial preparation
Steam page and wishlists, closed playtests (Steam Playtest), server cost model at real CCU, business plan, Early Access readiness.

---

## Systems first, and why
1. **Networked character + GAS framework.** Every other system is built on it. Getting authority wrong here poisons everything.
2. **Melee combat feel.** The game lives or dies on whether fighting is fun. Find out in week 4, not month 12.
3. **Item instance model + server inventory + ledger.** Economy security cannot be bolted on; duplication bugs kill extraction games.
4. **Extraction and death loop.** This is the identity; it must be tested early with real tension.
5. **Content and art** only after the loop is proven fun in greybox.
