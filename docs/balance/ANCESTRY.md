# Ancestry balance

Numbers are in `Data/Classes/ancestries.csv`, rules in `Core/Ancestry.luau`. These are starting values for playtests.

## What a full (100%) lineage gives

| Ancestry | Bonus | In play | Same thing from elsewhere |
|---|---|---|---|
| Ashkin | Burns hurt 24% less | A Firebolt burn (4 per second for 4 s) does 12.2 instead of 16 | None |
| Fenwalker | 16% quieter footsteps | Unarmoured walking is heard at 3.4 m instead of 4, sprinting at 8.4 m instead of 10 | Soft Soles perk: 40% |
| Stoneblood | Staggers last 12% less | A heavy sword stagger is 352 ms instead of 400, a parry 792 ms instead of 900 | None |
| Veilborn | +1.2 dark vision | Slightly further in the dark | Gloam-eyed affix: 1 to 2. Cat Eyes perk: 2 |
| Thornfolk | Bandage 20% faster | 2.1 s instead of 2.5 | Deft affix: 5 to 12% on all interactions |
| Hearthkin | +4 kg before slowing | About 5% faster under a full load, nothing under 12 kg | Burdened affix: 2 to 5 kg |

## Why no lineage is a clear best pick

- **Each is worth about one affix or half a perk.** Gear and play matter far more.
- **None helps all the time.** Each covers one situation: fire, being heard, being hit, darkness, healing, hauling.
- **None raises damage or health.** Datacheck refuses any stat outside this list, and any value above its cap.
- **Mixing is neutral.** Bonuses scale straight with the share, so 50/25/25 is worth as much in total as 100. A quarter share still opens all of that ancestry's looks.

## Watch in playtests

- **Stoneblood** is the only one that matters in every fight. If most players pick it, lower it first.
- **Fenwalker on a Rogue** with Soft Soles should add up to 56% quieter, not more. If that is too quiet, lower Fenwalker.
- **Ashkin** depends on how common fire is. Monsters have no fire attacks yet, so for now it only helps against Mages.
- **Hearthkin** gives nothing to players who travel light. That is intended.

## Appearance

Each ancestry has 3 free options and 1 marked `premium`. Premium options are looks only, and nothing sells or gives them yet.
