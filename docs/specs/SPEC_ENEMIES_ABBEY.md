# Spec: Sunken Abbey Enemy Behaviours

Version 0.1 · 2026-12-20 · Owner: Lead
Stats: `Data/Enemies/enemies.csv` · Implementation target: UE StateTree + AI Perception (sight, hearing, custom **light** sense) on the dedicated server.

## 1. Shared rules
- **Senses:** sight (cone, blocked by darkness beyond 6 m unless the target carries light), hearing (footsteps, combat, doors, Lift chains; armour weight increases footstep loudness), **light** (any light source in range and line of sight).
- **Aggro is local:** monsters investigate before committing. Every monster goes *Idle → Suspicious (turns, approaches the noise) → Hunting → Combat → Searching → Idle*. Rogues and careful teams can break contact.
- **Monsters don't pick sides.** They attack whoever is closest/loudest, so a fight between two teams draws monsters onto both. PvE becomes a PvP tool.
- **Murk-touched:** inside or near the Murk, monsters deal +30% damage and never retreat.
- **Telegraphs:** every attack has a readable wind-up (≥ 400 ms for basic, ≥ 700 ms for heavy) plus an audio cue.
- **Budget:** ≤ 80 active AI per raid; AI farther than 60 m from any player sleeps (no perception ticks).

## 2. Enemies

### Hollowed (basic melee)
- **Idea:** slow, numerous, dangerous in groups and in the dark.
- **Behaviour:** wanders in packs of 3–4. Hearing-driven: investigates noises within 20 m. Shambles (2.8 m/s), lunges at 2 m.
- **Attacks:** overhead swipe (500 ms wind-up), grab (700 ms; holds a player 1.5 s unless a teammate hits the Hollowed).
- **Weakness:** headshots ×2; staggers easily. **Counter:** move quietly, fight in chokepoints.

### Lampwraith (light hunter)
- **Idea:** punishes carrying light.
- **Behaviour:** drifts towards the brightest light within 25 m, ignoring players in darkness. On reaching a light source it snuffs it (torches go out, lanterns lose fuel) and then attacks whoever is nearest.
- **Attacks:** chilling touch (slows 30%).
- **Weakness:** magic and fire damage ×1.5; dies to two Firebolts. **Counter:** douse your light when you hear its whisper.

### Bonewright Archer (ranged)
- **Idea:** controls open spaces; forces players to use cover.
- **Behaviour:** holds 10–20 m range on high ground; retreats to its next cover point when approached within 6 m; calls nearby Hollowed with a bone rattle when it spots a player.
- **Attacks:** aimed shot (900 ms draw with a visible glint), volley of 3 at 50% damage.
- **Weakness:** blunt damage ×1.5, fragile in melee. **Counter:** shields block arrows, flank, or Ranger counter-snipe.

### Choir Sister (caster / support elite)
- **Idea:** priority target that makes every nearby fight harder.
- **Behaviour:** stays behind other undead; sings an aura (+20% damage, +2 HP/s regen to undead within 12 m). Avoids light: steps back from torches. If alone, flees to the nearest pack.
- **Attacks:** Dirge (channel 1.5 s: deafens players in 10 m for 3 s, muting directional audio, a scary effect in a sound-driven game), Bone Spear (projectile).
- **Weakness:** interrupting the song (any stagger) stops the aura for 6 s. **Counter:** focus her first; Ranger Pinning Shot interrupts.

### Gloamstalker (stealth elite)
- **Idea:** the Rogue's mirror; teaches players to respect darkness.
- **Behaviour:** invisible in darkness (faint shimmer within 3 m); stalks the last player in a group; strikes from behind, then retreats into darkness. In light it becomes visible and 30% slower.
- **Attacks:** pounce (from out of combat, 22 damage + knockdown), rake combo.
- **Weakness:** light reveals and slows it; Flare Arrow and Kindle are hard counters. **Counter:** keep a torch lit at the rear.

### Ossuary Bulwark (defensive elite)
- **Idea:** a puzzle fight that rewards teamwork.
- **Behaviour:** guards a fixed post (usually a large chest). Its frontal tower shield blocks **all** damage from the front 140°. Turns slowly (60°/s).
- **Attacks:** shield slam (stagger), overhead cleave (1 s wind-up, 26 damage), shield charge (8 m, telegraphed by scraping).
- **Weakness:** back and sides take ×1.5; a parried slam leaves it open for 2 s. **Counter:** Warrior War Cry holds its attention while others flank.

> The bosses in the game are the three of D-049 (`Core/Boss`, `boss_moves.csv`). The Abbess is not in it.

### The Abbess Below (boss, layer 3)
- **Idea:** a fight about light. Needs preparation (light sources, a Mage or Ranger) and coordination.
- **Phase 1 (100–60%):** melee with a censer flail and summons 4 Hollowed every 30 s. The arena is lit by six braziers.
- **Phase 2 (60–25%):** **Extinguish**: snuffs all braziers; she becomes invisible in darkness like a Gloamstalker and hunts the player holding the brightest light. Players relight braziers (5 s interact) to reveal her and stun her for 3 s each time one lights.
- **Phase 3 (25–0%):** **Murk Surge**: the arena floods with ankle-deep Murk (damage over time); she gains speed. Burn phase.
- **Loot:** `lt_abbess` (3–4 rolls, boss rarity weights) + a chance at a Sealed Gate Key.
- **Rules (K-19):** `Core/Abbess.luau`, numbers in `ai_rules.csv` (`abbess_` rows). Phases always go one at a time. In phase 2 she puts the braziers out again once three burn; relighting one also breaks that. She never leaves the arena, and the fight resets when it has been empty for 15 s.
- **PvP twist:** the fight is loud (bells, censer). Other teams hear it from layer 2 and may arrive in phase 3.

## 3. Acceptance tests (M2–M4)
| # | Test | Pass |
|---|---|---|
| E1 | Hollowed investigate a thrown decoy noise at 18 m, ignore one at 25 m | Functional test |
| E2 | Lampwraith picks the torch carrier over a dark player standing closer | Functional test |
| E3 | Bulwark takes no damage from frontal hits, ×1.5 from behind | Functional test |
| E4 | Gloamstalker invisible beyond 3 m in darkness, visible in a Flare radius | Render + replication test |
| E5 | 80 active AI on a 2 vCPU server keep server frame time < 33 ms | Profiling capture |
| E6 | Abbess phase transitions at 60% / 25%; braziers stun her | Functional test |
