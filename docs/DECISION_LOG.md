# Decision Log

Statuses: **Proposed** (awaiting Creative Director) · **Accepted** · **Superseded**

| ID | Date | Decision | Status | Rationale |
|---|---|---|---|---|
| D-001 | 2026-12-20 | Engine: Unreal Engine 5.9, C++ first, GAS | Proposed | Fidelity, mature dedicated servers, genre fit, royalty-free to $1M. See TECHNICAL_ARCHITECTURE §1 |
| D-002 | 2026-12-20 | Backend: self-hosted Nakama + PostgreSQL + Go ledger modules | Proposed | Free, testable in cloud containers, no lock-in for item security |
| D-003 | 2026-12-20 | Source control: private GitHub repo, Git LFS with locking | Proposed | Agent-native workflow; Perforce as fallback |
| D-004 | 2026-12-20 | Hosting for playtests: Edgegap on-demand | Proposed | ~$0.069/vCPU-hr, per-minute billing, free trial |
| D-005 | 2026-12-20 | Work-in-progress title: **Lewter**. Final commercial title decided before any public announcement, after a trademark check | Accepted (Creative Director) | Distinct from "Darker than Dark" (R-06) |
| D-006 | 2026-12-20 | Both perspectives: first-person and third-person over-the-shoulder, switchable by the player. Anti-peek: other players are only shown when the *character's eyes* can see them, not the camera | Replaced by D-100. Was accepted (Creative Director) | Player choice and gear visibility; anti-peek rule keeps stealth fair and also defeats wallhacks (R-08). Needs full-body animation quality in both views |
| D-007 | 2026-12-20 | Server crash: escrowed loadout returned, nothing gained | Proposed | Fair to players; prevents crash-exploits for loot |
| D-008 | 2026-12-20 | Team size max 3; separate solo/duo/trio queues | Proposed | Balance and fairness |
| D-009 | 2026-12-20 | Seasonal wipes with persistent cosmetics | Accepted (Creative Director) | Economy freshness |
| D-010 | 2026-12-20 | Buy-to-play at USD 10 or less; purchases are cosmetic or just-for-fun only; money never affects gameplay | Accepted (Creative Director) | Company rule: not greedy, quality first |
| D-011 | 2026-12-20 | Multiplayer from the first prototype (roadmap revision) | Accepted (routine) | Avoids costly retrofit |
| D-012 | 2026-12-20 | Default UE replication now, Iris evaluated in M6 | Accepted (routine) | Iris is experimental in 5.9 |
| D-013 | 2026-12-20 | Gameplay code in C++, Blueprints only for content | Accepted (routine) | Agents can read/diff/test text |
| D-014 | 2026-12-20 | Docs live in project files until a repo exists, then move to `/docs` in the repo | Accepted (routine) | Coordinator asked not to create a repo without approval |
| D-015 | 2026-12-20 | Signature identity: Light & Dark, Rising Murk, physical extractions (Lift, Rope Climb, Sealed Gate, Last Light) | Accepted provisionally (Creative Director: "see where you take it") | To be proven in greybox playtests M1–M2; revisit if not fun |
| D-016 | 2026-12-20 | Setting: sunken kingdom of Vael, the Murk, Lanternhold hub | Accepted as starting point (Creative Director) | Can be refined as lore develops |
| D-017 | 2026-12-20 | Two-account setup: this account on the laptop, partner account + human teammate on the desktop; coordination via Git and cloud storage only | Accepted (Creative Director) | Doubles capacity; makes the shared repo urgent |
| D-018 | 2026-12-20 | Standing permission: lead may push to main and proceed on reversible work without asking; Michael reviews periodically. Spending, publishing and external commitments still need approval | Accepted (Creative Director) | Keeps work moving |
| D-019 | 2026-12-20 | Nakama v3.43.1 built from source with a Go plugin module; starter kit granted lazily on first stash call; local dev allocator + DEV_MODE token RPC | Accepted (routine) | Runs without Docker (laptop has none); same build path in CI |
| D-020 | 2026-12-20 | Downed state in duos/trios lasts 60 s; 8 s teammate revive; one heavy attack finishes; none in solo | Accepted (Creative Director) | Gives teams time to rescue; tune in playtests |
| D-021 | 2026-12-24 | **Platform: Roblox (final), free to play.** Supersedes D-001 (Unreal), D-002/D-004 (Nakama, Edgegap), D-012/D-013 (UE specifics), D-019 (Nakama build) and the $10 price in D-010. The rule "money never affects gameplay" from D-010 stands. Migration plan: docs/ROBLOX_MIGRATION_PLAN.md | Accepted (Creative Director) | Laptop can run Studio now; no server costs; built-in multiplayer |
| D-022 | 2026-12-24 | Roblox age rating target: Moderate (ages 9+): light non-gory blood, dread over gore | Accepted (Creative Director) | Keeps most of the audience |
| D-023 | 2026-12-24 | Until the Roblox group exists: unpublished place only, no asset uploads, packages, monetization items or API keys under the personal account; group required before R2 | Accepted (routine) | Avoids ownership-transfer problems (assets, passes, keys) |

## D-024 · Studio MCP server connected on the laptop (2026-12-24)
**Decision:** Michael approved connecting Claude Code on his laptop to Roblox Studio's built-in MCP server (user scope; undo with `claude mcp remove Roblox_Studio -s user`).
**Rules:** use it for local places only: playtests, console output, input simulation, screenshots, script reads and edits. The tools that reach Roblox's services (`upload_image`, `insert_asset`, `generate_*`, `open_cloud_invoke`, `submit_feedback`, `store_image`) are **not** used without Michael's approval, consistent with D-023 (no uploads before the group exists).
**Status:** Accepted

## D-025 · Free Creator Store assets allowed (2026-12-24)
**Decision:** Michael approved using **free** Roblox Creator Store models, animations and sounds for the prototype. No paid assets, nothing uploaded under the personal account (D-023 still applies).
**Rules:** check each asset's creator and licence, scan models for scripts before use (strip any we didn't write), and log every asset in `docs/ASSET_REGISTER.md` with its asset id and creator. Replace with owned assets before launch where licences or quality require.
**Status:** Accepted

## D-026 · Partner agent merges its own approved PRs (2026-12-24)
**Decision:** Michael set up a second Claude agent (KnightShyft Studios account) for Studio-free work, briefed in `docs/agents/PARTNER_AGENT_BRIEF.md`. It works on `ks/*` branches; the Lead reviews each PR and comments a verdict; the partner merges once the comment says "approved, please merge" (Michael's instruction). The Lead keeps sole ownership of `src/client`, `src/server`, `assets` and the Studio build.
**Status:** Accepted

## D-027 · Level 1 has a full perk loadout (2026-12-24)
**Decision:** a new class starts with its signature, 2 abilities and **4 perks**, filling every perk slot, so it is never weaker than a levelled one. The remaining 7 unlocks fall one each on levels 3, 5, ..., 15, so everything is unlocked at the cap. Updates SPEC_CLASSES §6 (was "2 perks"). Keeps progression to sidegrades only.
**Status:** Accepted (Lead, from the K-8 review)

## D-028 · Playtest fixes first (2026-12-24)
**Decision:** from Michael's first playtest, fix what was played before adding features: hits and tracking through walls, the rope, windows closing with the menu, tooltips at the cursor, and a noticeable perfect block. Everything is specified in `docs/specs/SPEC_R2_PLAYTEST_ADDITIONS.md`.
**Status:** Accepted (Creative Director)

## D-029 · Controls and rebinding (2026-12-24)
**Decision:** abilities on Q E R Z, ultimate on X, potion belt on 1-5, dodge on C, interact moves from E to F, extraction from F to G. All PC keys can be rebound and are saved with the profile; mobile uses on-screen buttons. Esc stays the Roblox menu (Roblox doesn't allow blocking it); opening it closes game windows.
**Status:** Accepted (Creative Director asked for QERZX and rebinding; key details by Lead)

## D-030 · Dodge roll (2026-12-24)
**Decision:** add a dodge roll with brief invulnerability, stamina cost and cooldown; heavier armour rolls shorter.
**Status:** Accepted (Creative Director)

## D-031 · Four abilities and an ultimate per class (2026-12-24)
**Decision:** each class has 4 ability slots and 1 ultimate, all filled at level 1; levels unlock alternatives (sidegrades). Replaces "6 abilities, 3 equipped" in SPEC_CLASSES and updates D-027's starting set.
**Status:** Accepted (Creative Director)

## D-032 · Potion belt, keyring and bags (2026-12-24)
**Decision:** a 5-slot potion belt is its own container used with keys 1-5; keys live on a keyring that takes no bag space and is used automatically; bags are found, crafted or bought. Belt and keyring contents drop on death.
**Status:** Accepted (Creative Director)

## D-033 · Town Square hub (2026-12-24)
**Decision:** extraction takes players to a Town Square, an outdoor village that grew up around the newly found dungeon (Michael: "a small village square, some markets and nice looking buildings for a quaint village that popped up when the dungeon was discovered"), with stash, merchants, crafting, smith, party board and the raid gate. First built in the same place as the dungeon so it works unpublished; separate places and saved progress need a published experience, which waits on the Roblox group (D-023).
**Status:** Accepted (Creative Director)

## D-034 · Ancestry instead of races (2026-12-24)
**Decision:** players use their own Roblox avatars, so there are no races. A character's ancestry (up to three lineages with shares) gives small, free gameplay bonuses and appearance options. Bonuses are never sold. Every ancestry has free baseline looks; unique premium appearance options may be sold later, around publishing. No monetization is built now.
**Status:** Accepted (Creative Director, 2026-12-24: "yes and there will be free appearance options baseline but later after the game is published or right before we can add some really awesome unique ones")

## D-035 · Lead and assistant swap roles (2026-12-24)
**Decision:** at Michael's request the AI on his PC (KnightShyft Studios agent) becomes the Lead: it drives Studio, owns `src/client`, `src/server`, the trackers and the assistant brief, and reviews and merges PRs. The cloud Claude becomes the assistant: Studio-free Core modules, data, tests and tools on `cl/*` branches through PRs. Handover in `docs/agents/LEAD_HANDOVER.md`; brief v1.8. Supersedes the roles in D-026. All other rules (D-018, D-022 to D-025, D-034) stand.
**Status:** Accepted (Creative Director)

## D-036 · Studio testing moves to the desktop (2026-12-24)
**Decision:** Michael chose the desktop (DESKTOP-49V2QAH, 16 GB of RAM) for Studio tests, because the laptop can't handle it. They also allowed installing whatever tools the project needs and opening Studio there whenever the project needs it. The Lead still stays out of Studio while Michael is playing. Tests stay single player until Michael agrees to more.
**Status:** Accepted (Creative Director)

## D-037 · A lighter look for a younger audience, and three new floors (2026-12-24)
**Decision:** the realistic dark style is dropped for a typical Roblox look: modern, clean and crisp, with a fantasy feel, for a younger audience. The extraction gameplay stays. Menus become cleaner and more modern.
- **Floor 1, cursed mansion:** undead, cursed thralls, werewolves and vampires.
- **Floor 2, dungeon:** goblins, ooze cubes, gnolls, trolls and the like.
- **Floor 3:** demons, and earthen or crystal creatures.

The Warrior's abilities get a rework after these changes; Michael will describe how they should feel. Supersedes the tone and setting of D-016 (Vael, the Murk, the Abbey) and the art direction in the design document. Interpretation by the Lead, open to change: enemies are defeated without blood, monsters are built from code in the default Roblox body style, and light stays a game rule but rooms are readable without a torch.
**Status:** Accepted (Creative Director, 2026-12-24: "Modern clean crisp aesthetics with a fantasy vibe")

## D-038 · The models are original, made by us (2026-12-24)

**Asked by Michael:** the first D-037 pass looked too much like stock Roblox; they want more detailed, more believable models and floors, both charming and menacing. Store assets are for inspiration only, and the game's models should be unique ones made by us.

**Decision:** monsters, furniture and patterns are sculpted in code with Blender (`tools/models`, run `blender -b --factory-startup -P tools/models/<name>.py`; pictures go to `build/models`). No Creator Store or Roblox catalog models in the game. Look test: `docs/screens/originals` (werewolf, vampire, drawing room). These are Blender renders, not the game yet.

**Accepted by Michael the same day** ("You nailed the style Im looking for. Go ahead with your plan full steam."). The plan they answered: the rest of the mansion and its monsters in this style, then the other two floors, and uploading our own original models and textures to the Roblox account signed in to Studio on the Lead's PC, to be uploaded again to the group later. This amends D-023 for our own meshes and textures only; the place stays unpublished, and nothing else is uploaded.

**Uploads:** Studio only lets the Lead upload from a published private place where Michael has granted `asset:read` and `asset:write` for the `build/models` folder. Ids go in `assets/models/ids.json`; `lune run tools/models/build.luau` turns them into rigs and props. Until then the game shows the old placeholder shapes. Done for floor 1 on 2026-12-24 (evening). Run `tools/models/outward.py` on every new model and look at it in Studio before uploading: uploads are permanent.

## D-039 · A bigger inventory, made for wide screens (2026-12-25)
**Decision:** a character starts with 7 columns by 5 rows without a bag (was 4x2 pockets plus a starting satchel). Bags come in several sizes and rarities, are found in the dungeon, and can be bought in the market once its stalls work. Most players will hold their device sideways, so menus grow sideways, not down.
**Details by the Lead, open to change:** pouch 8x5, satchel 8x6, pack 9x6, frame 10x6, and one more column for every rarity step above Common (`bag_cols_per_rarity` in `carry_rules.csv`), so a Legendary frame is 14x6. Bags roll rarity like gear but have no affixes. Players no longer start with a satchel, because any bag is now an upgrade to find. Updates the bag sizes in D-032.
**Status:** Accepted (Creative Director: "i meant 7 across as most will play on devices in landscape orientation")

## D-040 · Three floors in one raid, joined by stairs (2026-12-25)
**Decision:** every raid has all three floors: the Cursed Mansion, the Goblin Dungeon and the Crystal Depths. A railed stairwell leads down from floors 1 and 2; walking to the bottom takes you to one of the next floor's entrances. A rope on floors 2 and 3 climbs up to the top of the stairs you came down. The Lift and the rope out are on the first floor only, so going deeper means a longer way home with the loot. Deeper floors roll better loot (the layer weights that were already in the loot tables).
**How:** floors stand 1,600 studs apart, so only one streams in at a time. A floor's monsters appear when its first visitor arrives and rest while nobody is there. The player attribute `Floor` drives the light, the fade and the monsters.
**Habits (Lead, open to change):** goblins run once when badly hurt; the second gnoll of a pair circles behind; ooze cubes split in two; trolls heal when left alone 4 s; imps throw fire; geodes burst into shards after a hard hit; stone golems take 40% from the front and 140% from elsewhere; demon brutes charge and are stunned by walls. Numbers are in `Data/Enemies` and `Data/Combat`.
**Status:** Accepted (Creative Director asked for the floors on 2026-12-24 and for the stairs on 2026-12-25)

## D-041 · Floors made for ambushes: corner starts, doors, lamps, escape ropes and a queue (2026-12-25)
**Asked by Michael:** an escape rope on every floor, a good distance from the stairs down; doors in every doorway that open and close, with a few seconds to lock or unlock; lamps players can put out to set up ambushes; floors big enough that parties are safe from each other unless they cross paths; parties of up to 4, each starting in its own corner; and a queue for the dungeon like Dark and Darker's.
**Decision:**
- **Floors** are 8 by 8 cells (about 48 rooms). Up to four parties, one per corner. The stairs down bring a party to its own corner of the next floor. Stairs only go down.
- **Escape ropes:** two on every floor, and every one leaves the raid. At least 3 rooms from the stairs, usually 4 or more. The Lift stays on floor 1. Replaces the part of D-040 where ropes on floors 2 and 3 led up one floor.
- **Doors:** F opens and closes, holding G for 3 s locks or unlocks. Anyone can do either from either side. A closed door blocks sight, bodies and arrows. Monsters can't open, unlock or break doors, so a closed door keeps them out (Michael, 2026-12-25).
- **Lamps:** look at one and press F to put it out, hold to light it again. Glowing crystals and mushrooms can't be put out.
- **Parties** hold up to 4, replacing the 3 of D-008. Hits on your own party do half damage (`friendly_fire` in `combat_rules.csv`, kept for now, Michael 2026-12-25). Names are hidden in the dungeon, except your own party's.
- **Queue:** from the raid gate or the party window. A party gets a ready check first. The raid starts when four parties wait, or 25 s after the first one.
**Limit:** one raid at a time per server, with a new dungeon built once the last player is out. Matching players across servers needs reserved servers, which only work in a published game; the header of `Services/MatchService.luau` says where that goes.
**Numbers:** `Data/World/layout_rules.csv`, `Data/Town/town_rules.csv`, `Data/Raid/extractions.csv`, `Data/Enemies/ai_rules.csv` and the Door and Light values in `Config`.
**Status:** Accepted (Creative Director asked for the features; the numbers and details are the Lead's and open to change)

## D-042 · Gear carries over and the stalls are open (2026-12-25)
**Asked by Michael:** gear, gold and stash that last from one raid to the next, then the merchant, the smith and the crafter (his yes to the plan, 2026-12-25).
**Decision:**
- **Carry-over:** what you wear, your belt and your keyring go into the dungeon; the rest of the stash is safe. Get out and everything you carry is yours, still worn, with coins in your purse. Die and all you took is lost. Replaces the fresh kit for every raid.
- **Basic kit:** someone without a weapon is lent the old starting kit in Worn quality, filling empty places only. Carried out, it is theirs.
- **A stash that overflows** has to be cleared (sold or used) before the next raid.
- **Wear:** a weapon loses 1 durability with each blow it lands, armour or a shield with each blow it takes (`wear_per_hit`). Worn out, it does half its damage or armour until repaired (`worn_out_mult`).
- **Rarity and affixes now count** in a raid: Worn gear is 10% weaker, and better gear found in chests has affixes. Only affixes with a working effect are found, sold or added by the smith (`Inventory.AFFIX_STATS`); the others wait until their stat does something.
- **Windows:** one wide window for every stall. The bag key opens the stash anywhere in the village. The stash is 16 wide by 10 deep (was 10 by 16).
- **Bags:** the Outfitter always has a pouch and a satchel, and sometimes a pack or a Fine bag. Shops never sell better than Fine; Rare and better bags and the Expedition Frame are only found.
**How:** `Core/Carry` (tested), `Services/TownService`, `client/StallUi`. Everything lasts until the player leaves the server, because saving needs a published game (D-023). Then `RaidLedger`'s owners, mint budget and save order come in as well; see the header of `Core/Carry`.
**Status:** Accepted for the plan; the numbers, the wear rules and the lent kit are the Lead's and open to change

## D-043 · Abilities move people, not numbers (2026-12-25)
**Asked by Michael:** Charge feels fine, but the Warrior's other abilities have no weight, and damage or mitigation numbers aren't fun because players can't feel them. He had no design in mind and wanted direction.
**Decision:**
- **Rule for every class:** an ability must visibly do something to an enemy or to the space. Bonuses in numbers belong on perks and gear.
- **Warrior at level 1:** Hold the Line, Shield Charge, Cleave, Skull Crusher (new) and Ground Breaker (ultimate). War Cry moves to level 5 and Standfast to level 9. Bloodrush is removed.
- **Shared rules:** throws, slams into walls and doors, bodies knocking others aside, knockdowns and broken guards.
- **Fair between players:** every strong blow has a wind-up others can see; rolls, perfect blocks and guards each answer something; 2.5 s of safety after being held.
**How:** SPEC_CLASSES §7.
**Status:** The Lead's proposal, waiting for Michael to play it; every number is open to change

## D-044 · Rogue, Ranger, Mage and a new class, the Cleric (2026-12-25)
**Asked by Michael:** start on Rogue, Ranger, Cleric and Mage; the Warrior can be changed later.
**Decision:**
- **Five classes.** The Cleric is new: a front-line healer who holds ground, with Devotion built by landing hits.
- **Kits** follow D-043: every ability does something you can see to an enemy or to the space (SPEC_CLASSES §7).
- **Stamina for everyone**, with the class resource on a bar of its own. Before, a Mage out of charges couldn't block.
- **Picking a class:** buttons at the top of the stash window, in the village only. Each class is lent its own starting kit.
- **Teammates** aren't hurt by area spells or ability missiles. Weapon hits stay at half damage (D-041).
- **Ordinary arrows** are unlimited for now.
**Not built:** the level 5 to 13 abilities of these classes are in the data only (levels aren't earned in play yet).
**Status:** The Lead's proposal, waiting for Michael to play it; every number is open to change

## D-045 · Choose your own abilities and talents (2026-12-25)
**Asked by Michael:** each class unlocks new abilities as it levels and players mix and match their build in a window in town; a talent point every level, so not every level needs an ability (maybe a new ability every 2 or 3 levels); changing talents costs gold from the stash; abilities swap at will, only in town; no management in the dungeon.
**Decision:**
- **A new ability every 3 levels**, chosen by the player from 5 (4 abilities and an ultimate), free and for good. At level 15 a class knows all 10. The spacing is one number in `class_rules.csv`.
- **One talent point a level.** 130 talents: 2 for each ability, one active at a time, and 6 passives per class. They replace perks completely.
- **New points are free; taking one back costs 3 gold x level.** The window shows the price and the server refuses any other.
- **XP is earned in raids** for the first time: extracting, time alive and monsters, shared with party mates nearby. Nothing for killing players, so nobody farms beginners.
- **The four newer classes** get the abilities they were missing, so all five have 8 and 2 ultimates.
**How:** SPEC_CLASSES §6 and §7, `Core/Progression`, `Core/HubModel`, `client/BuildUi`, `client/SpellsMore`.
**Status:** The rules are Michael's; the spacing, prices, choice of abilities and every talent are the Lead's proposal and open to change. Checked solo in Studio; gaps in T-058

## D-046 · Progress is saved, and an item has one owner whatever breaks (2026-12-25)
**Decision:** levels, abilities, talents, gear, gold, stash and keys are saved once the game is published. Until then, and always in Studio, the same code saves into the server's memory, so it plays as before and is gone when the server closes.
- **Our own code instead of ProfileStore** (replaces that choice in ROBLOX_MIGRATION_PLAN §3). We have to know that a save arrived before a raid goes on, and CI has to be able to break it on purpose. `Core/Saves` is small, runs on a stand-in and uses the same idea: one server at a time holds a player's save.
- **Going into a raid waits for a save** that says what was taken along. If it can't be saved, the player stays in the village.
- **Walking out with another player's item** first claims it in a record of that raid, unless the owner's own save shows the loss already. After a crash the owner takes things back through the same record, so only one of them can win. This answers the open question about the save order when the giver's save is held elsewhere: nobody ever writes to another player's save. When in doubt an item is lost, never doubled.
- **Leaving in the middle of a raid counts as dying there.** If the server crashes or closes, everyone still inside gets back what they brought and nothing they found (D-007).
- **No play without a loaded save:** if Roblox can't load someone's progress, they are asked to come back later, so nobody plays on an empty character by mistake.
- **Later versions:** the save has a version (`Profile.VERSION`) with a step for each change. An item the game no longer knows is set aside in the save and returns if it comes back. An older server refuses a newer save.
**Not used:** RaidLedger's mint budget. It guarded against raid servers we couldn't trust; here the server that rolls the loot is the one that saves it.
**Status:** The Lead's proposal. Losing the gear for leaving, and turning players away when loading fails, are open to change. Not tried on real DataStores yet: SPEC_ITEM_LEDGER §8

## D-047 · Fair fights between players, and numbered builds (2026-12-25)
**Asked by Michael:** a party and PvP pass, and build names like 1.1 and 1.2.
**Decision:**
- **A wall can't hold a player in place.** Someone who was staggered, or got up, less than 2.5 s ago (`control_immunity_s`) still takes the 8 damage of being thrown into a wall, but isn't staggered by it. Four Cleaves against a wall held a player for 3.3 s before and 0.8 s now.
- **A guard stops shoves too.** Shield Charge used to go through a raised guard because it does no damage. Skull Crusher still breaks a guard.
- **The stronger shield stays.** A weaker one no longer replaces it.
- **Shields can be seen:** a glow around the player, `+N` next to your own health, and health and shield bars under a teammate's name.
- **No balance numbers changed.** With starting kits, a player who stands still lasts 4 to 12 s against any class and the longest single hold measured is 1.5 s (Ground Breaker, Great Bell), or 2 s rooted but free to fight (Snare).
- **Quick loot clicks count.** The server took one thing per 0.1 s and dropped the rest without a word, which lost clicks when it was busy. The same went for the bag, the stalls and the party board. All four still allow 10 to 12 a second, but those may come at once (`Core/RateLimit`).
- **Builds are numbered** (`docs/BUILDS.md`).
**Status:** Tested with two players on one PC (T-060). The Lead's proposal, waiting for Michael to play it

## D-048 · Necromancer, Paladin and Shadow Knight (2026-12-29)
**Asked by Michael:** three more classes with their talents and abilities: Necromancer, Paladin and Shadow Knight.
**Decision:** eight classes. Each new one has what the others have: 8 abilities, 2 ultimates, 26 talents, starting gear and a resource of its own.
- **Necromancer:** the dead fight for them. Bodies in the dungeon become servants; the rest of the kit throws, holds and moves them. First class with creatures of its own.
- **Paladin and Shadow Knight are opposites:** one carries light that shows the hidden, the other darkness that hides. One gains its resource by blocking, the other by being hurt.
- **Every ability moves, holds, throws, hides or raises something** (D-043). None is only a damage or armour number.
- **Servants are limited:** two at a time, 25 to 45 s, no doors, half the ultimate charge. They walk through their own Necromancer, so nobody is stuck in a corridor behind their dead.
- **Their own kind only:** servants never hurt teammates, and teammates' weapons pass through them.
- **The five earlier classes are unchanged.**
**How:** SPEC_CLASSES §7, `Core/Servant`, `Services/ServantService`, `Services/AbilityService`, `client/SpellsOaths`.
**Status:** Michael chose the classes; everything they do is the Lead's proposal and open to change. Not played yet: T-061

## D-049 · The closing darkness, and a boss on each floor (2026-12-29)
**Asked by Michael:** yes to a darkness that slowly swallows each floor and pushes parties together and towards the ropes and stairs, and to a boss on each floor guarding loot worth fighting over.
**Decision:**
- **The light shrinks, floor by floor from the top.** Each floor closes in three stages, with a pause after each, and is then gone. The next floor starts at least a minute later. This replaces the older plan where the deepest floor fell first and pushed people up (D-015, `raid_timeline.csv`), because the stairs only lead down now (D-041).
- **The last light is at a way out:** the stairs on floors 1 and 2, one of the two ropes on floor 3. The first ring usually holds a second way out as well.
- **In the dark** you lose 5 health a second, 1 more for every 10 s you stay. Lamps go out, torches reach half as far, monsters hit 30% harder. It doesn't shake anyone off a rope.
- **Times:** floor 1 from 3:30 to 10:30, floor 2 from 12:00 to 19:00, floor 3 from 20:30 to 29:00.
- **Bosses:** Countess Velmora (mansion), Mossback the Troll King (dungeon), Ashmaw the Crystal Fiend (depths). Each holds a big hall near the middle of its floor, sleeps until someone comes in, never leaves, and starts over when the hall has been empty for 15 s.
- **Every special move shows a circle first,** and a test proves that each circle can be walked out of in time. A guard or a roll works too. Nothing outside the hall can hurt a boss.
- **Loot:** 3 or 4 boss-quality items on the body, and a hoard chest that opens only when the boss falls. The whole floor hears it wake and fall.
- **What a boss calls gives no loot and no XP,** so a fight can't be milked.
**Not used:** the Abbess (K-19) stays in `Core` for a later floor; her fight needs braziers and belongs to the old abbey.
**How:** `Core/Darkness`, `Core/Boss`, `Services/DarknessService`, `Services/BossService`, `client/Darkness`, `client/BossUi`. Numbers in `Data/Raid/darkness.csv`, `raid_rules.csv`, `Data/Enemies/boss_moves.csv` and `enemies.csv`.
**Status:** Accepted for the features; names, times and every number are the Lead's and open to change. Not played yet (T-062)

## D-050 · Shrines, bringing a teammate back, and chests that bite (2026-12-29)
**Asked by Michael:** shrines that heal, bless or revive a fallen teammate; trapped and mimic chests that make looting a gamble.
**Decision:**
- **Shrines** are rare, shared and run dry: seven on a floor, four uses each, once per player. Blessings are things you can see (D-043): speed, a shell of light, blows that burn.
- **Coming back is a journey.** A fallen player's soul has to be carried to a Shrine of Return, as a light every rival can see. They come back with half their health and nothing in their hands; the gear stays on the body. So death still costs something, and a rescue is a risk for the team.
- **Every danger can be seen, answered or avoided.** Each trap has a mark, clicks before it goes off, and can be taken apart with three quiet seconds. The server never tells clients which chest is which.
- **Traps pay:** the loot in them is from one floor deeper.
- **Never for sale:** shrines and revives have nothing to do with money.
**How:** specs/SPEC_SHRINES_AND_CHESTS.md
**Status:** The Lead's proposal; every number is open to change. Not tried in Studio yet. The downed state of D-020 stays planned

## D-053 · Quests from the merchants, and daily quests (2026-12-29)
**Asked by Michael:** quests from the town merchants that unlock better stock, and daily quests.
**Decision:**
- **The contracts of K-21 are now in the game**, with the merchants as the ones who ask. Each speaks for one guild, and reputation is shown as that merchant's trust.
- **Each merchant has six quests of their own**, one after the other, that add up over many raids. Daily quests: five offers a day, two at a time, done in one raid. Nothing counts from a raid the player dies in.
- **Trust opens stock** at four levels: potions, bags, keys and more Fine gear. Nothing better than Fine is sold, as before.
- **Goals fit the current floors.** The Abbey's monsters, Sealed Gates and the Last Light aren't in the game, so nobody is asked for them.
**How:** SPEC_CONTRACTS, `Core/QuestModel`, `client/QuestUi`, `Data/Town/quests.csv`. The save is at version 4.
**Status:** Quests, pay and stock are the Lead's proposal and open to change. Not tried in Studio yet: T-066

## D-054 · Trading between players, switched off for now (2026-12-29)
**Asked by Michael:** player trading in town, once saving is live.
**Decision:**
- **Walk up to someone and press Trade.** They are asked, then both put items and gold on a table and agree. Up to 12 stacks each; nothing that is worn or on the belt.
- **Against tricks:** any change takes back both players' yes, and nobody can agree for 3 seconds after it.
- **A crash can't double or lose anything:** a third record decides each trade in one write, and both saves follow it (SPEC_ITEM_LEDGER §7).
- **Off until the game is published** and saving has passed its checks: `Config.Trading`.
- **Roblox decides who may trade:** we ask its `IsPaidItemTradingAllowed` for both players and refuse if either may not. Our gold can't be bought, so this may be stricter than needed. Cosmetics aren't items and can't be traded.
**How:** `Core/Trade`, `Core/Saves`, `Services/TradeService`, `client/TradeUi`.
**Status:** The Lead's proposal. Tested on the stand-in store only: T-067

## D-056 · A gentle first dungeon, The Old Cellars (2026-12-29)
**Decision:** the feature list Michael approved has a beginner dungeon with lent gear. It is a second dungeon beside the mansion, reached through the cellar hatch by the inn or the "The Old Cellars" button in the party window.
- **One small floor** of 5 by 5 rooms, at most 16 monsters, never more than two together. Skeletons, ghosts and small oozes with less health (x0.65) and lighter hits (x0.6). Up to four parties, and it starts after 8 seconds.
- **No fighting between players:** everyone in the cellars is on one team, and hits and arrows pass friends by.
- **Lent gear:** each player goes in with a plain kit for their class. Their own gear stays at home and can't be lost. The kit goes back at the end. Anything found is theirs, and found gear goes straight into empty slots.
- **For beginners only:** a party gets in when someone in it is level 5 or lower, so a friend can show them round.
- **First steps:** a short list on screen: beat a monster (with the keys to hit and block), search a chest, climb out by a rope.
**How:** `Data/Raid/dungeons.csv` holds every number. The server can now run both dungeons at once (`MatchService`, `Greybox.build(dungeon)`). `Core/Dungeons`, `Core/Carry`, `client/Coach`.
**Status:** Accepted (Creative Director asked for it; the details are ours and open to change)

## D-057 · Emotes and the trophy wall (2026-12-29)
**Decision:** eight free emotes on a wheel (B, or the Emote button on touch): wave, chicken dance, laugh, flex, faint, tiny violin, noodle dance and a grand bow. Everybody sees them, moving or fighting ends them, and the camera steps back so you see yourself. They hide nothing and give nothing, so they also work in a raid.
**The trophy wall** stands in the village with 12 trophies for deeds: getting out of each dungeon and floor, beating the big monsters, carrying out 500 gold of loot, escaping with a tenth of your health, and one for Halloween. A deed only counts if you get out. Each player sees their own wall, and F shows the walls of the others in the village. Trophies are looks only and are kept in the save.
**How:** `shared/Emotes`, `EmoteService`, `client/EmoteUi`; `Data/Town/trophies.csv`, `Core/Trophies`, `client/TrophyWall`.
**Status:** Accepted (Creative Director asked for them; the details are ours and open to change)

## D-058 · Seasons change a floor (2026-12-29)
**Decision:** a season replaces the look, name and monster mix of a floor between two dates. The first is Halloween, 15 October to 3 November: the mansion becomes **The Haunted Mansion**, with purple light and fog, jack-o'-lanterns, gravestones, cobwebs and more ghosts, and pumpkins stand in the village. Rooms, loot and rules stay the same, so nobody who misses it falls behind.
**How:** `Data/World/seasons.csv` (dates in UTC, any year), `Core/Season`, `shared/SeasonFloors`, `server/Seasonal`. A running raid keeps the season it started with. `Config.Season = "halloween"` shows it on any date.
**Status:** Accepted (Creative Director asked for it; the details are ours and open to change)

## D-059 · How the pieces of build 1.3 fit together (2026-12-29)
Five pieces were made side by side. Where they met, build 1.3 does this:
- **The Old Cellars stay gentle:** no closing darkness, no boss, and no traps or mimics. They have one Shrine of Mending and one Shrine of Return, so friends can still bring each other back.
- **Each dungeon has its own clock.** The darkness, the servants and the bodies of one dungeon are cleared without touching the other.
- **The new classes are lent their own kits** in the cellars, like the other five.
- **A boss's hoard is never trapped,** has no "Look it over", and counts as a large chest for quests.
- **Bosses and mimics have voices** from the sound cues; the bosses borrow the vampire's, troll's and demon's.
- **Coming back from the dead keeps** a player's quest counts and First steps list for that raid.
**Status:** The Lead's proposal, open to change. Checked by the automatic tests only until T-072

## D-060 · A Class Book in the village, and classes that are earned (2026-12-29)
**Asked by Michael:** move the classes to a book on a pedestal in town; later players unlock classes, with a few starters and a variety of ways to earn the others.
**Decision:**
- **The book** (`client/ClassUi`, `tools/models/book.py`) stands to the right of where players arrive. It shows every class, what it is good at, what it starts with and how it is earned. The stash window only names the current class now.
- **Three starters:** Warrior, Ranger and Cleric.
- **The others:** Mage for level 4 with any class; Rogue for carrying 500 gold worth of things out of one raid; Paladin for 3 of Oda's quests; Necromancer for beating Countess Velmora and getting out; Shadow Knight for a level 10 Warrior.
- **One table to change it:** `Data/Classes/unlocks.csv` (`Core/Unlocks`). What was earned stays earned (`Profile.unlocked`, save version 5), and whoever played a class before keeps it.
- **Test builds leave every class open** (`Config.AllClasses`). It has to be off before the game is published.
**Status:** The starters and deeds are the Lead's proposal, open to change by Michael

## D-062 · Monsters press less hard on the first floor, and give more warning (2026-12-29)
**Asked by the Creative Director:** after builds 1.3 and 1.4, "mobs are a bit rough early on yet".
**What was wrong:** a pack struck all at once and without a pause, monsters walked along with their own blow so stepping back didn't help, and every monster's arm moved at the same speed whatever its wind-up, so slow blows landed long after the swing. Large halls two doors from an entrance could hold 16 monsters, and werewolves could stand next door to it.
**Decision:** no monster lost health or damage. On the first floor instead:
- **They take turns.** At most two go for one player at a time; the others wait a few steps off and watch. Each player of a party has their own two. Werewolves and vampires go first.
- **Blows come one after the other,** at least 0.45 s apart, and a monster that has just arrived waits half a second.
- **You see it coming.** A monster about to strike glows orange, brighter until the blow falls. The wind-up is a quarter longer, and the arm now moves in time with it. The glow and the arm are the same on every floor, except for bosses.
- **Stepping back works:** monsters nearly stand still while they strike, and an everyday blow reaches 30% less far (`reach_mult`; 15% less in the Goblin Dungeon). The first try in Studio showed that standing still alone wasn't enough: six of seven blows still hit someone walking away.
- **Smaller crowds:** two at most in the rooms next to an entrance, with no werewolf or vampire; three in a pack anywhere; seven in a room.
The Goblin Dungeon is halfway between that and before; packs and timing in the Crystal Depths are unchanged. The Old Cellars get the timing of the first floor, a little gentler.
**How:** `Data/Enemies/floor_pressure.csv`, one row a floor; `Core/Pressure`, `MonsterService`, `Greybox`, `client/Feel`. `lune run tools/balance/early_fight` plays simple fights with the real rules, before and after.
**Added 2026-12-30, a dead servant no longer keeps monsters busy.** From the playtest of 1.3: monsters stayed aggressive towards the spot where a servant had died, which gave the Necromancer far too much time to kill them. They kept their dead target for up to 8 s (`give_up_s`), struck at the empty spot and heard nobody else. Now, at the next thought, they go for the nearest living enemy in plain sight within 20 m (`hearing_range_m`) and keep their eyes on them until they arrive or a wall comes between. With nobody in sight they forget that fight and listen again. The same goes when a player dies: monsters turn on teammates in sight. Another servant still draws them if it is nearer, and archers come looking too. `Hollowed.lost`, `Bonewright.lost`, `MonsterService.moveOn`.
**Status:** The Lead's proposal, every number open to change. Tried alone in Studio 2026-12-29: T-075

## D-070 · Each floor boss has its own body and its own fight (2026-12-29)
**Asked by Michael:** "lets get some really cool boss models and mechanics going".
**What was there:** the three bosses of D-049 wore the enlarged bodies of ordinary monsters, and shared circles, shards and called monsters.
**Decision:**
- **Three original models:** Velmora with bat wings, a crown of gold thorns and a masquerade mask; Mossback with a hill and a tree growing on his back, a crown of stolen swords and a tree for a club; Ashmaw, obsidian and crystal, with a furnace full of teeth for a belly. Wings, club and belly jaw move.
- **Countess Velmora: find the real one.** She dives three times down lanes across the hall (Bat Swoop), steps to whoever stands furthest away, rains blood, and hides among three false Velmoras (The Masquerade). Only the real one's jewels glow. Find her and she is helpless for 5 s; break a false one and it bursts.
- **Mossback: let him run into the wall.** Royal Charge crosses the whole hall. If it hits nobody he is dazed for 4.5 s. Earthbreaker sends a ring over the floor to jump or roll through, two when he rages. He throws rocks, and goblins, who get up and fight.
- **Ashmaw: use what stands in the hall.** Eruption leaves lava for 5 s. Furnace Breath sweeps the hall; run ahead of it, or stand behind a pillar or crystal. Crystal Shell stops most damage until its crystals are broken, and then his belly hangs open for 6 s.
- **Being helpless is the reward:** the boss glows gold, does nothing, and takes 75% more damage. What a player does well shows on the boss's body, not only in a number.
- **Every move is shown first** (circle, lane, ring, line) with a short piece of advice under the health bar, and can be avoided by every class with walking, jumping or a roll. Blows that land hard knock people down.
- **Parties:** for each extra player in the last 20 s the boss lasts 60% longer, and Ashmaw grows one more crystal. Four players are still quicker than one.
- **What stays:** names, loot, halls, the 15 s reset, and that nothing outside the hall can hurt a boss.
**How:** `Data/Enemies/boss_moves.csv` (kinds rush, wave, mirror, toss, beam, shell), the `boss_` rows of `ai_rules.csv`, `Core/Boss`, `Core/BossHazard`, `Services/BossService`, `client/BossUi`, `client/BossLimbs`, `tools/models/{velmora,mossback,ashmaw}.py`. Until the models are uploaded the old bodies are used.
**Status:** The Lead's proposal; looks, moves and every number are open to change. Rules tested in CI, never run in Studio: T-080

## D-090 · Phones and tablets get their own controls and window layouts (2026-12-30)
**Asked by the Creative Director:** controls that work on phones and tablets are the next step after build 1.6. Keyboard and mouse stay as they were.
**What was wrong:** the fight buttons, the hotbar and Roblox's own buttons shared the same corner, several were smaller than a fingertip, prompts for doors and chests floated behind the buttons, and most windows were cut off on a phone.
**Decision:**
- **One arc round Roblox's jump button:** Attack is the biggest, then Block, Roll, Sprint, the four abilities and the ultimate. The belt stands beside it; Bag, View and Emote at the top right. Attack and Block are hidden in the village.
- **Attack and look with one thumb:** a finger that starts on a fight button and slides turns the camera, while the button stays held.
- **Sprint is a switch.** It goes off by itself when the player stops or is out of breath.
- **Prompts are big buttons beside the right thumb,** at most a few at once, and fill while held. Only on touch.
- **In the bag a tap asks first:** it shows the item with Equip, To belt, Take off and Drop. Holding a finger on anything reads it. In a chest a tap takes.
- **Windows have a phone layout** (720 x 400, with tabs where the PC shows columns), clear of the notch and of Roblox's menu button. All touch buttons go away while a window is open.
- **Boss advice on a phone** takes the place of the move's name, because there is one line of room.
**How:** `client/TouchControls`, `TouchLayout`, `TouchPrompts`, `Look`, `Screen`. `tests/specs/TouchUi` runs the real UI code on a stand-in engine (`tests/FakeRoblox`) at six screen sizes; `lune run tools/touch/shots <folder>` draws every screen without Studio.
**Status:** The Lead's proposal, open to change. Tested on the stand-in only, not in Studio or on a real phone: T-090

## D-100 · Raids are first person only; third person is for the village (2026-12-30)
**Asked by the Creative Director:** "This game will require being locked into first person with decent graphic for the arm rendering. I think we should be able to pull back into third person in town only." Replaces D-006.
**Decision:**
- **Raids are locked to first person,** the beginner dungeon included. In the village V, the touch View button or scrolling back goes to third person (5 to 14 studs, by scrolling); a raid sets that choice aside until you are home.
- **The game starts in first person,** also in the village.
- **Emotes** are seen from outside in the village only. In a raid others see yours, you don't.
- **Watching a teammate after you fall** is through their eyes, so the fallen can't look round corners for the living.
- **A hit marker** round the crosshair points to where a blow came from: red for a blow, blue for one you blocked. It keeps to that spot and doesn't follow the attacker.
- **Two arms of our own models,** in the gloves and sleeves you wear: bare (in your avatar's skin colour), linen wraps, leather or steel, with a sleeve for each kind of chest armour. Both hands hold two-handed weapons and staffs, a hand crossbow is held level in one; on a bow one hand draws the string. New poses for rolling, being knocked down, the rope, and using a potion or bandage.
- **Boss warnings:** marked circles and lanes have a low wall of light round them, the edges of the screen glow while you stand in one, and a yellow marker points to a boss that begins a move out of your view, or appears behind you. An arrow round the crosshair shows the shortest way out of a marked place, lava or the Furnace Breath, and the word "JUMP" comes up just before an Earthbreaker ring arrives. Within 10 studs, where a boss fills the view and its arms are out of sight, the yellow marker also announces its blows from in front. Damage, sizes and times are unchanged.
- **Shields and spell tomes** are in the left hand, for you and for others. A shield rests low on the left; raised, its rim stays under the crosshair, and the weapon waits beside it. With a weapon that takes both hands, or on the rope, it hangs on the back. With neither, a burning torch or lantern from the belt is in that hand; it is not drawn while both hands are busy, but still gives light.
**How:** `client/Camera`, `client/HitMarker`, `client/FallenUi`, `client/ViewModel`, `client/ArmPose`, `client/BossUi`; `tools/models/arms.py` (sets `arms_bare`, `arms_wraps`, `arms_leather`, `arms_plate`, `arms_sleeves`), `tools/models/arms_view` draws the arms as a player sees them; `tests/specs/FirstPerson`.
**Status:** Accepted (Creative Director); the details are the Lead's and open to change. First tried in Studio with build 1.9; what is left: T-100

## D-110 · Monsters move with bodies of their own (2026-12-30)
**Asked by the Creative Director:** all enemy movement looks stiff; make it natural and fluid.
**What caused it:** every monster played Roblox's zombie idle and walk and nearly all the same sword slash, whatever its shape or speed; the walk had a top speed below what most run at, so feet slid; the server turns a monster at once when it strikes or waits its turn.
**Decision:**
- **Motion is worked out in code from each body's own joints,** with a style for each kind. The goblin (quick, nervous, bouncing), the werewolf (a low lope, claws from either hand) and the troll (heavy, rolling from foot to foot, a slam from over the head) came first. The Creative Director liked them, so every monster, servant and boss has one now: some float, the oozes and the mimic hop.
- **Feet stay where they stand:** steps follow the ground really covered. Above a walk it runs, with both feet off the ground between steps.
- **Turns are smoothed on the screen only,** head first, then chest, then hips. When it winds up it turns nearly twice as quickly, so a warning still points at whoever it is meant for.
- **Blows** are drawn back early, held, and let go so that the arm is out when the hit lands. Hits, timing, reach and speed did not change. The server only tells the screens which attack it is (the attribute `Blow`), so that a charge or a burst looks like one. Boss moves use the same poses as before, blended in and out.
- **Cheap:** full motion within 60 studs, 12 times a second beyond, nothing for monsters off the screen.
- **Not chosen now:** models with skin that bends at the joints. They need every monster remade and uploaded again; to be decided after this step has been seen.
**How:** `client/GaitStyles` (a style for each kind), `client/Gait` (the poses), `client/MonsterMotion` (all monsters and servants; Roblox's zombie walk and sword slash are no longer used for them), `tests/specs/Gait`; `tools/motion/play.luau` and `draw.py` draw a motion with the real models, without Studio.
**Status:** The Lead's proposal, open to change. Rules tested in CI and seen in rendered pictures, never run in Studio: T-110

## D-120 · Monsters nobody can see or hear stand still (2026-12-30)
**Why:** the Troll King's hall ran at about 23 frames a second in Studio on the test PC. Measured with build 1.13: the server spent about 21 ms of every step on physics there, 9 ms on the first floor of the mansion and 0.7 ms in the village. Nearly all of it was the bodies of some 210 monsters, most of them rooms away from any player. A Roblox server has the same work to do however fast the players' devices are.
**Decision:** a monster with nothing to do stands still, unless a player or servant is within 14 m, or within 40 m with a clear line to it. It wakes at the next thought (five a second) when somebody comes near, when it hears something or is after someone. Its brain never stops, so what it notices has not changed. What did change: monsters no longer wander in rooms nobody can look into.
**Also:** only lamps within 90 studs of the camera flicker.
**How:** `Core/Slumber`, the `still_` rows of `ai_rules.csv`, `MonsterService`, `client/Flicker`. `tools/perf/probe.luau` (client) and `tools/perf/server.luau` (server) measure in a play test.
**Result** (build 1.14 against 1.13, same layout): 22.5 to 8.1 ms a step in the hall, 9.1 to 3.7 ms in a mansion room; frames in Studio 22.7 to 25.1 and 26.0 to 27.5.
**Good to know when measuring:** Studio on the test PC doesn't get past about 31 frames a second even with an empty view, and below 50 the shadow budget switches all shadows off, so the cost of graphics can't be measured there. That needs the Roblox player, or a phone. Look at the milliseconds, not only the frames.
**Status:** The Lead's proposal, open to change: T-120
