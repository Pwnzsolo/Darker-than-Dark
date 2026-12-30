# Game Design Document

Version 0.1 · 2026-12-20 · Owner: Lead Architect (Claude) · Creative Director: Michael
Status: **First draft.** Items marked ⚑ need Creative Director approval.

Working title (WIP): **Lewter** (D-005). Final commercial title after a trademark check.

---

## 1. One-line pitch
A tense PvPvE extraction delve into a buried kingdom where **light is your lifeline and your giveaway**, and the darkness itself rises to swallow anyone who stays too long.

## 2. Originality guardrails
Inspiration is the genre (extraction, class-based melee, dungeon atmosphere). We do **not** copy any specific game's names, maps, items, stats, UI layouts, art, audio, class kits or code. The Nexon v. Ironmace case was decided on trade-secret misuse, not on genre similarity, which is why our rule is strict clean-room development: no leaked data, no ripped assets, no item/stat tables transcribed from other games.

Our identity is built on three original pillars that the genre leader does not have:
1. **Light & Dark** as a core system (stealth, enemy behaviour, player detection, magic).
2. **The closing darkness** (D-049): each floor's light shrinks towards a real way out, floor by floor from the top. It puts out lamps on its way and drives parties down the stairs or up a rope.
3. **Physical extractions** with distinct trade-offs (noise, time, weight, keys) rather than portals that just appear.

## 3. Setting (accepted as starting point, D-016)
> **Replaced by D-037 (2026-12-24):** a lighter, clean fantasy look for a younger audience, and three floors: a cursed mansion, a goblin dungeon and a floor of demons and crystal creatures. The story text below is out of date. Colours and monsters per floor are in `src/shared/Floors.luau`.

The kingdom of **Vael** bargained with something beneath the world for eternal light. The bargain failed: the city sank, and its vaults, abbeys and catacombs now sit inside a living darkness called **the Murk**. Each night the Murk recedes a little, and **Delvers** descend from the **Lanternhold**, a fortified waystation at the pit's edge, to recover Vael's treasures before the dark returns.

Tone: grounded dark fantasy, more dread than gore. Environmental storytelling over cutscenes.

## 3b. Camera (decided, D-006)
Players switch freely between **first-person** and **third-person over-the-shoulder**. To keep ambushes and stealth fair, third-person cannot be used to peek: an enemy is only rendered (and only replicated by the server) when the character's own eyes have line of sight, not the camera. Separate first-person-only queues can be added later if playtests show the need.

## 4. Core loop
```
Lanternhold (hub)            Raid (20–30 min)                     Outcome
 ├ pick class & loadout  →   enter at surface layer          →   EXTRACT: keep everything
 ├ accept guild contract     explore, loot, fight AI/players      DIE: lose everything carried
 ├ party up (1–3)            descend for better loot              (free "Delver's Kit" always available)
 ├ craft / repair / trade    Murk rises → decide when to leave
 └ stash management          choose extraction type
```

## 5. Raid structure
- **Players:** up to 16 per raid: four parties of up to 4, each starting in its own corner (D-041).
- **Layers:** each map has 3 vertical layers. Deeper = darker, richer, deadlier. Going down is easy (drops, collapsed floors, one-way slides). Coming up is the hard part.
- **The closing darkness** replaces the Rising Murk below (D-049): the floors go dark one after another from the top, each closing on its stairs or a rope.
- **The Rising Murk (old plan):** at fixed intervals the deepest active layer is swallowed. Being in the Murk drains health and lures stronger monsters. This pushes survivors upward toward each other and toward the extractions. Late raid = tense convergence.
- **Extraction types** (all present in each map, evaluated in playtests):

| Type | How it works | Trade-off |
|---|---|---|
| **Lift** | Call a chain lift; it takes ~30 s to arrive, loudly | Fits whole team and full packs, but announces you to the map |
| **Rope Climb** | Quiet, individual, appears in fixed spots | Over-encumbered players cannot climb; you may have to drop loot |
| **Sealed Gate** | Requires a key found in the raid | Quiet, instant, safe; keys are rare and themselves valuable |
| **Last Light** | Final minute: one beacon lights at the top layer | Everyone left converges; highest PvP risk |

Extraction is a strategic decision: weight, noise, time, and team state all matter.

## 6. Light & Dark system
- Every area has a light level. Players carry a **light source** (torch, lantern, spell) with limited fuel.
- **Light** lets you see, spot traps and read loot, but makes you visible from far away and attracts light-seeking monsters.
- **Dark** hides you (Rogue gets stealth here), but some monsters only hunt in darkness, and you can miss loot and traps.
- Sound: footsteps differ by armour weight and surface; doors creak; lifts clang. Sound is information.

## 7. Classes
Design goal: five different *verbs*, not five damage types. The kits as built are in SPEC_CLASSES §7. Every class has 1 class resource, 8 abilities and 2 ultimates to choose from (4 and one equipped), 26 talents, and a weapon/armour family.

### Warrior ("Vanguard")
- **Fantasy:** the wall. Protects allies, controls space, wins close fights.
- **Resource:** Stamina (blocks, heavy swings, sprinting).
- **Verbs:** directional block and parry, shield bash, brace doors shut, kick enemies off ledges.
- **Signature:** *Hold the Line*: while planted, the Warrior and allies behind them take reduced damage. Perfect for defending a Lift call.
- **Weakness:** slow, loud in heavy armour, poor against kiting and magic.
- **Paths:** Bulwark (defence/control) · Reaver (two-handed damage).

### Mage ("Arcanist")
- **Fantasy:** prepared scholar who reshapes the battlefield.
- **Resource:** **Resonance**: limited spell charges prepared before the raid and restored by meditating in quiet places (a risk in itself). No passive mana regen in combat.
- **Verbs:** area denial, elemental interactions with the world (fire burns webs and doors, frost freezes water into bridges, lightning chains through water and metal armour), light creation, wards.
- **Signature:** *Kindle*: create or snuff light in an area; turns the Light & Dark system into a weapon.
- **Weakness:** fragile, casting is visible and loud, limited charges punish waste.
- **Paths:** Pyre/Frost/Storm schools; choose 2 per raid.

### Rogue ("Shade")
- **Fantasy:** the unseen hand. Gets the team into places and gets the first strike.
- **Resource:** Focus (builds while hidden, spent on finishers).
- **Verbs:** stealth in darkness, extinguish lights, lockpick sealed caches and gates, climb, poisons, decoy noises.
- **Signature:** *Unlit*: near-invisibility in darkness while moving slowly; broken by light or attacking.
- **Weakness:** dies fast in light, weak in prolonged fights.
- **Paths:** Assassin (burst) · Infiltrator (utility, lockpicks, traps).

### Ranger ("Warden")
- **Fantasy:** the hunter who reads the dungeon.
- **Resource:** Ammunition (physical, looted, crafted).
- **Verbs:** precise shots, special arrows (fire, barbed, **rope arrow** that creates a private Rope Climb, flare arrow that lights an area), snares, **tracking** (sees recent footprints and blood trails).
- **Signature:** *Read the Signs*: reveals the direction and age of nearby player tracks.
- **Weakness:** weak in tight corridors, dependent on ammo supply.
- **Paths:** Marksman (damage) · Trapper (control, scouting).

### Cleric (added 2026-12-25, D-044)
- **Fantasy:** the light the team stands in.
- **Resource:** Devotion (built by landing hits, spent on healing).
- **Verbs:** hold ground, throw enemies back, pull a friend out of trouble.
- **Signature:** *Hallowed Ground*: a ring of light that throws enemies out, reveals the hidden and heals the team.
- **Weakness:** has to stand in the fight, short reach, bright and easy to find.
- **Paths:** Mercy (healing) · Wrath (blows).

### Necromancer (added 2026-12-29, D-048)
- **Fantasy:** the dead of the dungeon fight for you.
- **Resource:** Essence (comes back slowly, faster by landing hits).
- **Verbs:** raise bodies, send servants, burst bones, change places with the dead.
- **Signature:** *Raise Dead*: a body gets up and fights for them.
- **Weakness:** frail, slow to start, helpless once the servants are gone.

### Paladin (added 2026-12-29, D-048)
- **Fantasy:** the knight whose light nobody can hide from.
- **Resource:** Conviction (built by landing hits and by blocking).
- **Verbs:** stand in front, throw back, call down light, heal by touch.
- **Signature:** *Radiance*: light that goes where they go, shows the hidden and burns whoever stays close.
- **Weakness:** short reach, loud, easy to find.

### Shadow Knight (added 2026-12-29, D-048)
- **Fantasy:** the knight who pays in blood and takes it back.
- **Resource:** Malice (built by landing hits and by losing health; never returns by itself).
- **Verbs:** drain, drag closer, step through shadow, frighten away.
- **Signature:** *Shroud of Dusk*: darkness that goes where they go and that nobody sees into.
- **Weakness:** nothing to live off when enemies keep away.

### Synergies (examples)
- Ranger's flare lights a room → Mage's Kindle detonates it; Rogue snuffs it after to escape.
- Rogue opens a Sealed Gate cache → Warrior holds the corridor while the team loots.
- Warrior's Hold the Line + Mage's ward make the loud Lift extraction survivable.
- Ranger tracks a team → Rogue scouts unseen → ambush.

## 8. Attributes and combat
- Attributes: **Might, Agility, Will, Vigor, Wits** (affect damage, speed, spell power, health, interaction speed/perception). Soft caps prevent stat stacking.
- Melee: directional, physics-traced swings, hit zones (head/body/limbs), friendly fire on ⚑.
- Armour: physical and magical reduction, **movement penalty by weight class** (cloth/leather/mail/plate), noise level.
- Healing is scarce: bandages and potions, out-of-combat Mage/Warden perks. Encourages caution.

## 9. Equipment, items and loot
- **Slots:** Head, Chest, Hands, Legs, Feet, Primary, Secondary, Offhand/Shield, Neck, Ring ×2, Utility ×3, Backpack (capacity + weight).
- **Inventory:** grid-based raid backpack; **weight** affects speed and extraction options.
- **Rarity tiers:** Worn · Common · Fine · Rare · Relic · Legendary (named uniques). Each tier adds affix budget, not raw base damage multipliers, to limit power creep.
- **Affixes:** rolled from pools per item family, with budgets and exclusions. Class-specific affixes on class gear.
- **Sets:** 2-piece and 4-piece bonuses, rare, map-specific.
- **Durability:** gear wears; repair at the Lanternhold costs gold (main currency sink).
- **Gear score cap per queue tier** ⚑: "Low Delve" lobbies cap total gear value so new players are protected; "Deep Delve" is uncapped.
- **Risky chests and shrines (D-050):** a chest may be trapped or a mimic, and careful players can tell. Shrines heal, bless or bring back a fallen teammate.
- **Loot sources:** monsters, bosses, chests, hidden rooms, puzzles, Sealed Gate caches, other players. Loot quality scales with layer depth and risk.
- **Economy guardrails:** items exit through death and durability; currency exits through repairs, crafting fees, contracts; trading is in-person at the Lanternhold first (no global market at launch ⚑).

## 10. Progression
- **Class level** gives a talent point every level and a new ability to choose every 3 (sidegrades, not raw power; D-045).
- **Merchants' quests** build trust (guild reputation, 3 guilds with a merchant each), which opens better stock and recipes (D-053).
- **Daily quests** (contracts): small goals for one raid, new ones every day.
- **Seasons with wipes** (D-009): proposed to keep the economy fresh; cosmetics and account titles persist.

## 11. Environments (first set)
| Map | Theme | Identity |
|---|---|---|
| **The Sunken Abbey** (first map) | Crypts, cloisters, flooded ossuary | Tight corridors, candlelit chapels vs pitch-black crypts |
| **Gallowmere** | Haunted marsh forest above the pit | Open sightlines, fog, Ranger territory |
| **The Deepworks** | Collapsed mines and foundries | Verticality, lifts, molten hazards |
| **Vael Below** | The drowned capital | Largest map, endgame loot, multiple bosses |

Maps are handcrafted **modules** (rooms, halls, set-pieces) assembled into several authored layouts plus randomized loot, enemy and secret placement. Hand-authored landmarks stay fixed.

## 12. Enemies (Sunken Abbey roster)
| Enemy | Role | Behaviour hook |
|---|---|---|
| **Hollowed** | basic melee | Wander, react to sound; slow but swarm |
| **Lampwraith** | light hunter | Drawn to light sources, extinguishes them |
| **Bonewright Archer** | ranged | Keeps distance, retreats to cover |
| **Choir Sister** | caster/support | Buffs nearby undead; priority target |
| **Gloamstalker** | stealth | Invisible in darkness, visible in light |
| **Ossuary Bulwark** | defensive elite | Front shield; must be flanked or staggered |
| **The Abbess Below** | boss | Multi-phase; plunges the arena into darkness; rewards coordination and light management |

Monsters react to player fights (noise draws them), so PvE becomes a weapon in PvP.

## 13. Audio direction
Audio is information first, mood second: footsteps by armour/surface, occluded and reverberant directional audio, distinct lift/gate sounds audible map-wide, enemy tells. Music is sparse: ambience-led, with dynamic stingers for combat, Murk rising and extraction. Proximity voice chat ⚑.

## 14. Business model (decided, D-010)
**Company rule: money never affects gameplay.** We want to make money, but never at the cost of quality.
- **Price:** buy-to-play at **USD 10 or less**.
- **Purchases:** cosmetics and fun extras only. No power, no stash or convenience advantages, no loot boxes, no paid shortcuts to gear.
- Free, permanent "Delver's Kit" so nobody is locked out by gear loss.
- **Sustainability check:** after Steam's 30% cut, roughly $6 net per copy. Estimated server cost is about $0.006 per player-hour (≈$0.10 per 18-player raid-hour), so one copy covers on the order of 1,000 hours of play. Cosmetics fund long-term content and servers for very long-term players. Re-checked at M4 and M7.

## 14b. Playtest additions (D-028 to D-034)
Dodge roll, perfect block, four abilities plus an ultimate per class, rebindable keys, potion belt,
keyring, bags, the Town Square hub and the ancestry system (no races; players use their own avatars).
Details in `docs/specs/SPEC_R2_PLAYTEST_ADDITIONS.md`.

## 14c. A gentle start, fun in the village, seasons (D-056 to D-058)
The Old Cellars are a small first dungeon with lent gear and no fighting between players. Eight free emotes, a trophy wall
in the village for deeds, and floors that dress up for a season, Halloween first. None of it is sold or makes anyone stronger.

## 15. Open design questions
See DECISION_LOG.md, items D-005 to D-010.
