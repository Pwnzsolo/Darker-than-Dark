# Spec: additions from Michael's first playtest (R2) v0.1

2026-12-24 · Lead. Source: Michael's playtest notes (2026-12-24). Decisions D-028 to D-034.
This spec records **what** we are building. Numbers live in `Data/` CSVs, rules in pure `Core/`
modules (mostly partner tasks K-12 to K-17), and the Lead wires them into the game.

## 1. Fixes to the current build (Lead)

| Problem seen | Fix |
|---|---|
| Monsters hit through walls | A hit only lands if nothing solid is between the attacker and the part it hits (applies to players too). |
| Monsters track you from other rooms | Walls muffle noise: a noise heard through a wall counts for less (`wall_muffle` in `ai_rules.csv`). "Very close" notice needs line of sight. |
| Climbing the rope does nothing | The climb is visible: the character is lifted up the rope during the channel, with a progress bar. On reaching the top you arrive in the **Town Square** (§6), not back in the dungeon. |
| Exit should close windows first | Roblox reserves Esc for its own menu and won't let a game block it. When the menu opens, every game window (inventory, loot) closes, so after leaving the menu the screen is clear. Tab and the window's close button close windows without the menu. |
| Item tooltip | Shows in a small window next to the cursor (or above the finger on touch), kept on screen. |
| Parry isn't noticeable | Perfect block (§3). |

## 2. Controls (D-029)

PC defaults. **Every key can be rebound** in a Controls menu (PC only; settings saved with the
profile). Gamepad has its own defaults; mobile uses on-screen buttons and needs no binding.

| Action | Key | Notes |
|---|---|---|
| Move / jump | WASD / Space | Roblox defaults |
| Attack / block | Left / right mouse | Block pressed just before a hit is a perfect block |
| Sprint | Left Shift | |
| **Dodge roll** | C | New (§3) |
| **Abilities 1-4** | Q, E, R, Z | 4 class abilities |
| **Ultimate** | X | Charges up (§4) |
| **Potion belt 1-5** | 1, 2, 3, 4, 5 | §5 |
| Interact (loot, doors, chests) | F | Was E; E is now an ability |
| Extract (lift, rope) | G | Was F; kept apart from looting so a body on the platform can't steal the prompt |
| Inventory | Tab | |
| Camera (first / over the shoulder, village only: D-100) | V | |
| Close windows | Tab, or the window's close button | Esc opens the Roblox menu and closes windows too |

Rules for rebinding: one key per action per device; binding a key that is in use asks to swap;
Esc, the Roblox menu keys and the chat key can't be bound. `Core/Keybinds.luau` (K-15).

## 3. Combat additions

- **Dodge roll (D-030).** A short roll in the movement direction (backwards if standing still), with
  a brief window of invulnerability, a stamina cost and a short cooldown. Heavier armour rolls
  shorter and slower. Can't roll while attacking, casting or staggered. Rolling makes noise like a
  sprint step. Rules in `Core/Dodge.luau` (K-13); numbers in `combat_rules.csv`.
- **Perfect block.** The existing parry (block raised within `parry_window_ms` of the hit) becomes
  obvious and rewarding: a distinct sound, a bright flash and camera kick for both sides, the
  attacker is staggered long enough for one free counter, and a counter swing started within the
  riposte window strikes faster. Projectiles can still only be blocked, never parried.

## 4. Abilities: four plus an ultimate (D-031)

Each class has **4 ability slots (Q, E, R, Z) and 1 ultimate (X)**. A new character starts with a
full set of 4 abilities and 1 ultimate unlocked and equipped, so it is never weaker than a levelled
one. Levels unlock more abilities and ultimates to swap in (sidegrades, as in D-027). The signature
ability that ties each class to the Light & Dark system stays one of the starting 4.

Ultimates charge from dealing and taking damage, and slowly over time; full charge lets you use it
once. Charge is lost on death and doesn't carry between raids. Rules in `Core/Abilities.luau`
(K-12), content in `abilities.csv` and `effects.csv`. Replaces "6 abilities per class, 3 equipped"
in SPEC_CLASSES.

## 5. Inventory additions (D-032)

- **Potion belt.** A belt slot holds consumables (potions, bandages, and other belt-flagged items) in
  5 slots used with keys 1-5. The belt is a real container: items on it are not in your bag, are
  part of what you carry (weight), and drop with your body like everything else. One kind of item per
  slot, stacking up to that item's belt stack size. Drag items on and off in the inventory.
- **Keyring.** Keys (chest keys, door keys, the key to a lower level) go on the keyring, not in the
  bag grid, so they don't use space. A locked chest, door or descent uses the right key from the
  keyring automatically when you interact. Keys on the keyring drop on death.
- **Bags.** Bags expand the raid inventory (`bags.csv`) from 7x5 to at most 14x6; a rarer bag is wider (D-039). They
  can be found in the dungeon, crafted in town, or bought from a merchant. Only one bag is worn.

## 6. Town Square (D-033)

Where players arrive after extracting (lift or rope) and leave from for the next raid.

**Setting (Michael, 2026-12-24):** not a dungeon space. A small, quaint village that sprang up when the
dungeon was discovered: an outdoor square in daylight with a fountain, market stalls and nice-looking
timber-framed houses, an inn, trees and lamp posts, with the old stone dungeon entrance (scaffolding,
excavators' tents) at the end of the road just outside the village. Lighting switches per player:
daylight in the village, darkness in the dungeon.

Activities:

- **Stash** (your saved items), **merchants** to buy and sell loot, a **crafter** (bags, potions,
  belt items), a **smith** for repairs and upgrades (upgrades stay inside the affix budget, so they
  never create raw power beyond found gear), a **party board** to form parties of up to 4, and the
  **raid gate** to queue.
- First version: built from parts in the same Roblox place as the dungeon, so it works unpublished.
  Separate places for town and raids (TeleportService) and saving between sessions (DataStores) only
  work in a published experience, which waits on the Roblox group (D-023).
- Rules for prices, recipes, upgrades and parties in `Core/Merchant`, `Core/Crafting`,
  `Core/Upgrade`, `Core/Party` (K-17).

## 7. Ancestry replaces races (D-034)

Players play as their own Roblox avatar, so there are no races. Instead each character has an
**ancestry**: a lineage of up to three ancestries with shares (for example 50/25/25). Each ancestry
gives a **small** bonus scaled by its share and unlocks appearance options from that lineage (ears,
horns, markings, eyes and similar accessories layered on the avatar).

- Bonuses are modest sidegrades (a few percent, never damage multipliers on their own) and are
  **free for everyone**. Lineage can be changed in town.
- **Money never affects gameplay (Michael, 2026-12-24):** ancestry bonuses are never sold. Every
  ancestry has free baseline appearance options. Later, around publishing, we may sell extra
  **unique appearance options** only. No monetization is built now.
- Draft ancestries (original names, to be balanced in K-16): Ashkin (embers, resist burning),
  Fenwalker (marsh folk, quieter footsteps), Stoneblood (sturdy, small stagger resistance),
  Veilborn (spirit-touched, see slightly further in the dark), Thornfolk (wild, faster bandaging),
  Hearthkin (plain folk, a little more carry weight).
- Rules in `Core/Ancestry.luau`, data in `Data/Classes/ancestries.csv` (K-16).

## 8. Who does what

| Work | Owner |
|---|---|
| §1 fixes, perfect block feel, dodge wiring, visible worn gear, ability and belt UI, hotbar and mobile buttons, Controls menu, Town Square build | Lead (Studio) |
| K-12 abilities v2 · K-13 dodge rules · K-14 belt, keyring, bags · K-15 keybinds · K-16 ancestry · K-17 town economy and parties · then K-10 profile v2 · K-11 elite brains | Partner (no Studio) |
