# Roblox Migration Plan

Version 1.0 · 2026-12-24 · Owner: Lead (Claude) · Status: **awaiting Creative Director approval** (no building has started)

Decision recorded: **Roblox is the final platform for Lewter, and the game is free to play** (D-021). This replaces Unreal Engine (D-001) and the $10 price (D-010). The company rule from D-010 still stands: **money never affects gameplay.**

---

## 1. What changes, in one paragraph
The game design survives almost entirely: Vael, the Murk, light and dark, the four classes, the extraction types, the Sunken Abbey and its enemies. The technical foundation changes completely. Gameplay is written in **Luau** inside **Roblox Studio**, Roblox runs the servers and stores player data for free, and the custom online backend we built for Unreal is retired. The biggest practical win: **you can start on your laptop now**, and Claude can drive Roblox Studio directly through its built-in MCP connection.

## 2. What happens to everything we have
| Item | Verdict | Notes |
|---|---|---|
| Setting, story, tone (GDD §3) | **Keep** | Gore toned down to fit the age rating (§7) |
| Light & Dark, Rising Murk, extractions (GDD §5–6, raid spec) | **Keep** | Same rules and timings; implemented in Luau |
| Classes, abilities, perks (class spec + `Data/Classes`) | **Keep** | Numbers re-tuned for Roblox movement scale in R3 |
| Items, rarities, affixes, loot tables (`Data/Items`, `Data/Loot`) | **Keep** | CSVs stay the source of truth; a generator turns them into Luau modules |
| Enemies, Sunken Abbey map (specs + `Data/Enemies`) | **Keep, scale down** | Fewer active monsters per server (≈40, not 80); map sizes converted to studs |
| Data validator + loot simulation (Go, in CI) | **Keep** | Still checks the CSVs on every change |
| Melee combat spec | **Rework** | Rebuilt on Roblox Server Authority (prediction + rollback) |
| Camera (1P + 3P switchable) | **Keep** | Roblox supports both natively; anti-peek rule becomes a research item (§6) |
| Item ledger spec (anti-duplication) | **Rework** | Same rules (unique item IDs, escrow on queue, one-time commit on extraction), rebuilt on Roblox DataStores with session locking |
| Technical architecture, roadmap, build instructions, agent directory, risk register | **Rewrite** | Done in step R0 once approved |
| Go item ledger, online service, Nakama module | **Retire (archive)** | Moved to `archive/` in the repo, not deleted. Roblox provides accounts, servers, matchmaking building blocks and saving |
| Hardware recommendations | **Mostly moot** | Studio runs on the laptop. A desktop is nicer but not required |

## 3. Roblox technical stack
| Layer | Choice | Why |
|---|---|---|
| Language | **Luau** (typed) | Roblox's language; strict typing catches agent mistakes |
| Code in Git | **Rojo** syncs text files ↔ Studio | Code lives as plain files in GitHub, so every change is reviewable and agents can work in branches |
| Toolchain | Rokit (tool versions), Wally (packages), StyLua (format), Selene (lint), Luau LSP | Standard, free, all scriptable |
| Player data | **ProfileStore** (session-locked DataStore library) | Prevents the classic two-servers-one-profile duplication bug |
| Movement & physics | **Server Authority** (full release July 2026) | Server owns movement and physics; client prediction with rollback. Blocks speed and teleport hacks |
| Combat | Custom, server-decided, inside `BindToSimulation` | Required for Server Authority rollback to work correctly |
| Networking | Typed RemoteEvent layer (code-generated) | One schema file for every client↔server message |
| Places | **Lanternhold** (hub: stash, merchants, parties, queue) + **Raid** place (Sunken Abbey) | Raids run as reserved servers; players teleport in as a party and back out on extraction |
| Matchmaking | MemoryStore queues + TeleportService reserved servers | Built-in, free; queues sharded by region/mode if traffic grows |
| Tests | Pure logic (loot, ledger rules, damage math) runs in **Lune** in GitHub Actions; in-engine tests via Studio MCP playtests on your laptop; later **Open Cloud Luau Execution** in CI | Fast tests on every commit without needing Studio |
| AI workflow | **Roblox Studio's built-in MCP server**, which supports Claude Code: read/edit scripts, run Luau, start playtests, simulate keyboard and mouse, screenshots | Claude can build and playtest in Studio on your laptop through a Remote Control session |

## 4. How saving and anti-duplication work on Roblox
1. Each player's profile (stash, gold, progression) is **session-locked**: only one server can hold it at a time.
2. **Queue:** the Lanternhold marks the chosen loadout `in_raid:<raidId>` in the profile, saves, releases the lock and teleports the party.
3. **Raid:** the raid server loads the profiles, spawns the loadouts; all raid inventory lives in server memory with unique item IDs.
4. **Extract:** the server writes the player's carried items (including anything looted from others) into their profile, clears the `in_raid` mark and saves before teleporting them out.
5. **Death:** at raid end, items still marked `in_raid` are removed from the dead player's profile.
6. **Crash:** a profile still marked `in_raid` for a raid that no longer exists gets its loadout back and nothing new (D-007 unchanged).
7. Item IDs are checked on every load; a duplicated ID is logged and quarantined.

The pure-logic part of this (who gets what on extract, death, crash) is ported from the Go ledger and tested in CI with the same scenarios, including the 10,000-raid fuzz test.

## 5. Revised roadmap
| Step | Content | Rough time |
|---|---|---|
| **R0 Setup** | You: install Studio, enable its MCP server, create a KnightShyft Studios Roblox group (one-time 100 Robux). Me: Rojo project and toolchain in the repo, CSV→Luau data generator, Lune test harness + CI, rewrite the core docs | ~1 week |
| **R1 First Blood** (first playable) | One raid place, greybox rooms, Warrior with server-authoritative movement, light/heavy attacks, block and parry, Hollowed AI, torch and light levels, chests, raid inventory, lootable bodies, one Lift extraction, 2–4 players | ~3–5 weeks |
| **R2 First Raid** | Lanternhold hub, saved stash with escrow, parties, queue → reserved raid server → back to hub, Abbey layers 1–2 greybox, Rising Murk, Rope Climb, 3 enemy types, loot tables | ~5–7 weeks |
| **R3 Four Paths** | All four classes, full equipment, Sealed Gate, contracts | ~6–8 weeks |
| **R4 Vertical Slice** | Abbey art pass, the Abbess boss, audio, UI, gamepad + touch controls, closed playtest with friends (private experience) | ~8–10 weeks |
| **R5 Launch prep** | Cosmetic shop, season pass (cosmetic only), age rating questionnaire, analytics, moderation tools | ~4 weeks |
| **R6 Public launch** | Soft launch, measure retention, iterate | — |

**R1 is done when:** 4 players in one server can fight, loot, die, be looted and extract; speed and teleport hacks are rejected by Server Authority; melee feels fair at 150 ms simulated latency; and you play it and sign off.

## 6. Risks that changed
| Risk | Level | Plan |
|---|---|---|
| **Wallhacks / ESP.** Roblox has no official way to hide one player's character from another client; a per-player replication API exists only as a feature request. In a stealth game this matters. | High | Research spike in R1: a server-side "proxy" approach (clients only receive positions of players their character can see). Fallback: StreamingEnabled limits distance, server-gated sound cues, and strong reporting/moderation |
| **Server Authority is new for melee.** Player-vs-player contact always mispredicts; 8 animation tracks max; combat must live in the simulation loop. | Med | Prototype melee first in R1 with a two-client latency test before building more on top |
| **Most Roblox players are on phones**, and first-person melee on touch is hard. | Med | PC first (as you asked), but use Roblox's Input Action System from day one so gamepad and touch are a controls pass, not a rewrite (R4) |
| **Server performance.** Roblox servers are shared and limited. | Med | 18 players per raid, about 40 active monsters, simple AI, measured in R2 |
| **Age rating.** Strong violence or realistic blood makes the game 18+ (age-verified only), a small audience. | High (business) | Decision below: target the *Moderate* rating |
| **Laptop RAM.** 5.7 GB usable vs Studio's 8 GB recommendation. | Low–Med | Fine for greybox prototyping; the desktop or an upgrade helps once maps get heavy |
| **Platform dependence.** Roblox can change rules, fees and payouts. | Med | Accepted with the platform choice |
| Retired risks | — | Unreal build bottleneck, server hosting costs, $10 price viability |

## 7. Decisions for you
1. ✅ **Age rating target: Moderate (D-022).** Chosen: **Moderate** (ages 9+ through adults). It means light, non-gory blood (undead enemies help), dread over gore. *Restricted* (18+, age-verified) keeps realistic blood but cuts most of the audience.
2. **Monetization inside the "money never affects gameplay" rule.** My plan includes only:
   - cosmetics: weapon and armour skins, lantern styles, Delver outfits, emotes, kill-free finishers, banners
   - a season pass with a free and a paid track, cosmetics only
   - rewarded video ads that grant cosmetic currency only
   - avatar (UGC) items themed on the game

   Excluded because they would break your rule: extra stash space, XP or loot boosts, gear insurance, revive tokens, gold for Robux, loot boxes. **If you want any of those allowed, that's your call.** Otherwise I'll treat the strict rule as standing.
3. **Platforms at launch.** Recommended: PC and gamepad at R4 playtest, phones added before public launch.

Revenue reference: Roblox creators keep 70% of in-game Robux sales, and DevEx converts earned Robux at $0.0038 each (so a 500-Robux skin earns about $1.33). Roblox also pays engagement-based Creator Rewards. ([revenue share](https://rolearn.dev/insights/roblox-developer-revenue-share-2026/))

## 8. What I need from you to start R0
1. Approve this plan (or tell me what to change).
2. Install [Roblox Studio](https://create.roblox.com/docs/studio/setup) on the laptop (free) and turn on **Assistant → Manage MCP Servers → Enable Studio as MCP server**.
3. Create a Roblox **group** for KnightShyft Studios to own the experience (keeps ownership with the studio, like the GitHub decision). This costs **100 Robux, one time** ([groups](https://create.roblox.com/docs/projects/groups)). Not needed for the first prototype: I can work in an unpublished place file until we publish anything.

Nothing gets published, and no Robux or money is spent without your approval.

Sources: [Server Authority full release](https://devforum.roblox.com/t/full-release-ship-fair-and-competitive-games-with-server-authority/4727993) · [Server Authority reference](https://github.com/MrChickenRocket/Server-Authority-Tutorial-Cakeman/blob/main/docs/reference/server-authority.md) · [Server Authority playbook](https://gamineai.com/blog/roblox-server-authority-prediction-rollback-playbook-creators-2026) · [Studio MCP server](https://create.roblox.com/docs/studio/mcp) · [Open Cloud Luau Execution](https://create.roblox.com/docs/cloud/reference/features/luau-execution) · [Memory stores](https://create.roblox.com/docs/cloud-services/memory-stores) · [Content maturity](https://create.roblox.com/docs/production/promotion/content-maturity) · [Selective replication request](https://devforum.roblox.com/t/selective-instance-replication/4823819) · [ProfileStore](https://devforum.roblox.com/t/profilestore/3190543) · [Revenue share and DevEx](https://rolearn.dev/insights/roblox-developer-revenue-share-2026/) · [Rewarded video ads](https://devforum.roblox.com/t/rewarded-video-ads-are-now-available-to-all-ads-eligible-creators/4063278)

## 9. Working without the group for now (added 2026-12-24)
The KnightShyft Studios group is on hold until Robux are available. Roblox allows transferring an experience from a user to a group later: the game keeps its game ID, place IDs and URL, but user-owned packages may need recreating, Open Cloud API keys may need regenerating, and the game must be re-released after transfer ([ownership transfer](https://create.roblox.com/docs/projects/experience-ownership-transfer)). Reports conflict on whether game passes and badges carry over ([forum](https://devforum.roblox.com/t/does-experience-ownership-transfer-transfer-other-things/3858493)), and uploaded animations and audio are owned by the uploader, so a group game may not be allowed to use ones uploaded by a personal account.

**Rules until the group exists**, so the later move stays trivial:
1. Work in an **unpublished place file**; Studio's local server + multiple clients test is enough for R1.
2. **Upload no assets** (animations, audio, meshes, images) under the personal account; keep source files in the repo (`assets/`) and use Roblox's built-in or free marketplace assets for greybox.
3. **No packages, game passes, developer products, badges or Open Cloud keys** under the personal account.
4. The group is needed **before R2**, because saved player data (DataStores) requires a published experience. Publishing it straight under the group avoids any transfer.
