# Spec: Classes v0.1

Version 0.1 · 2026-12-20 · Owner: Lead
Data (source of truth): `Data/Classes/classes.csv`, `abilities.csv`, `effects.csv`, `talents.csv`, `talent_effects.csv`. Validated in CI by `tools/datacheck/gamedata`.

## 1. Rules that keep classes distinct and fair
- **Same attribute budget** (75 points across Might, Agility, Will, Vigor, Wits). Classes differ in *how* they spend it, not how much they have.
- **Different resources** so each class plays to a different rhythm:
  - Warrior: **Stamina**, which regenerates fast and is spent constantly. Fight in bursts and manage breath.
  - Mage: **Resonance**, 6 charges that come back slowly, and faster by landing staff hits. Every spell is a decision.
  - Rogue: **Focus**, built while hidden (Unlit) and by landing hits, spent on burst or escape.
  - Ranger: **Stamina**, shared with the bow. Ordinary arrows are unlimited for now; rope and flare arrows are items.
  - Cleric: **Devotion**, built by landing hits, spent on healing and holding ground. A Cleric who hangs back runs dry.
  - Necromancer: **Essence**, which comes back slowly and by landing hits, spent on servants.
  - Paladin: **Conviction**, built by landing hits and by blocking them.
  - Shadow Knight: **Malice**, built by landing hits and by losing health. It never comes back by itself.
- **Everyone has stamina** (100, 25 a second) for blocks, rolls and sprinting. The class resource is a separate bar (D-044).
- **4 abilities and 1 ultimate equipped (Q E R Z + X), D-031.** Superseded the earlier "6 abilities per class, 3 equipped". One of the 4 is the *signature* ability that ties the class to the Light & Dark system.
- **Talents** (§6) are sidegrades: they change how an ability plays, not how hard it hits.
- **Equipment rules** come from armour and weapon families: Mage and Necromancer wear cloth only, Rogue cloth/leather, Ranger and Cleric up to mail, Warrior, Paladin and Shadow Knight up to plate. Heavier armour means more noise and slower movement.

## 2. Class identities

| | Warrior | Mage | Rogue | Ranger |
|---|---|---|---|---|
| Team job | Hold space, protect the loud moments | Reshape the fight, control light | Get in first, open locked loot | Know where everyone is, finish from range |
| Signature | **Hold the Line**: a braced shield that blocks the front and throws back whoever strikes it | **Kindle**: create or snuff light anywhere | **Unlit**: near-invisible in darkness | **Read the Signs**: see recent tracks and blood |
| Light & Dark relation | Doesn't care; brings the torch | Controls it | Needs darkness | Lights targets for others (flare) |
| Strong against | Rogues caught in the open, melee monsters | Groups, Warriors in plate (lightning), Gloamstalkers | Mages and Rangers alone in the dark | Warriors at range, anyone they've tracked |
| Weak against | Kiting Rangers, magic | Rogue ambush, rushdown | Light, Warriors who brace | Close quarters, Rogues |
| Paths | Bulwark (control) / Reaver (damage) | Pyre / Frost / Storm (pick 2 per raid) | Assassin / Infiltrator | Marksman / Trapper |

**Cleric** (D-044): front-line healer who holds ground. Signature **Hallowed Ground**: a ring of light that throws enemies out, slows them, shows the hidden and heals the team inside. Strong against groups and Rogues; weak against being kept at range. Paths: Mercy (healing) / Wrath (blows).

**Necromancer** (D-048): crowds the fight with the dead. Signature **Raise Dead**: a body gets up and fights for them. Strong against lone players and archers, who have to deal with several enemies at once; weak against wide blows that clear the servants, and alone once they are gone.

**Paladin** (D-048): protects others and punishes whoever attacks. Signature **Radiance**: light that walks along, shows the hidden and burns whoever stays close. Strong against Rogues, Shadow Knights and monsters; weak against being kept at range and against anyone who refuses to strike the shield.

**Shadow Knight** (D-048): lives off its enemies. Signature **Shroud of Dusk**: darkness that walks along and that nobody sees into, the Paladin's opposite. Strong in the thick of a fight; weak when nobody is near to drain, and to light and range.

## 3. Synergies (designed combos)
1. **The Lift Defence:** Warrior's *Hold the Line* + Mage's *Ward* dome make the loud Lift extraction survivable against a third party.
2. **Light trap:** Ranger's *Flare Arrow* lights a room, revealing enemies; Mage's *Chain Lightning* punishes the plate-wearers inside; Rogue *Snuffs* the area to escape.
3. **Locked vault:** Rogue opens a Sealed Gate cache (*Light Fingers*); Warrior *Braces* the only door while the team loots.
4. **The hunt:** Ranger *Reads the Signs* to find a team; Rogue scouts Unlit; Rogue *Ambush* plus Ranger *Pinning Shot* to start the fight.
5. **Frozen crossing:** Mage *Frost Lance* freezes a flooded crypt into a shortcut; Ranger's *Rope Arrow* opens a private climb that nobody else knows about.
6. **Monster bait:** Warrior *War Cry* holds the Bulwark's attention while the Rogue flanks it (it can only be hurt from the side or back).

## 4. Counter-play guarantees
- Every stealth tool has a light counter (torch, Kindle, Flare Arrow).
- Every control tool has a cooldown long enough that it can't be chained solo (no lock-down longer than 2 s from one player).
- Every burst tool has a tell: Ambush requires positioning, Chain Lightning has a 900 ms cast, heavy attacks have a 600 ms+ wind-up.

## 5. Balance targets (to measure in M3 playtests)
| Matchup (equal gear, Common tier) | Target time-to-kill |
|---|---|
| Any melee vs unarmoured | 4–6 light hits |
| Warrior (plate) vs Warrior (plate) | 8–12 s of trading |
| Rogue Ambush from Unlit vs Mage | Survivable (≤ 70% health) if the Mage reacts |
| Ranger headshot (War Bow) vs leather | ≤ 3 headshots |

Rule: no class should win more than 55% of even 1v1s across all matchups, and each class should beat at least one other class more than 50% of the time.

## 6. Progression: levels, abilities and talents (D-045)
A higher level gives **more options**, not bigger numbers. Rules in `Core/Progression.luau` and `Core/HubModel.luau`; numbers in `xp_curve.csv`, `xp_rules.csv`, `class_rules.csv` and `Town/town_rules.csv`.
- **XP** comes from extracting, from time spent alive in a raid and from monsters. Kills count whether or not the player gets out, and party mates within 40 m share them. Killing players gives none. A crashed raid gives none (D-007).
- **Abilities:** each class has 8 and 2 ultimates. It starts with 4 + 1 (`start` in `abilities.csv`) and chooses one of the other 5 at levels 3, 6, 9, 12 and 15 (`ability_every_levels`), in any order, for good.
- **Slots never grow:** 4 abilities and 1 ultimate. Swapping them is free.
- **Talents:** one point a level (`talent_points_per_level`), 26 talents per class, 208 in all. Each ability has 2, of which one can be active, and only once the ability is known. 6 passives per class are always on. A talent changes what an ability does, and usually takes something in return.
- **Taking a talent back** costs 3 gold x the class's level (`talent_change_gold`) from the stash. Spending a free point costs nothing.
- **Only in the village.** The server refuses every change during a raid. The window (`client/BuildUi`) opens from the Training Board and from the stash window.
- **Earning classes** (D-060): three are open from the start, the others are opened by a deed in `Data/Classes/unlocks.csv`. `Config.AllClasses` opens them all for test builds.
- **Testing:** `Config.StartLevel` starts every class at a higher level, in Studio only.

## 7. Ability rules (`Core/Abilities.luau`)
What each ability does, as numbers, is in `Data/Classes/effects.csv`. Shared rules are in `class_rules.csv`.
- **Casting:** no attacking or blocking until the cast ends. The cost is taken at the start.
- **Letting go early:** full refund, no cooldown.
- **Interrupts:** a stagger or Pinning Shot breaks any cast. Any damaging hit breaks a cast of 500 ms or more; damage fully absorbed by Ward does not. A broken cast is refunded but goes on cooldown.
- **Stances** (Hold the Line, Steady Aim, Unlit) last until pressed again, a stagger, or an empty resource. Their cooldown starts when they end.
- **Stacking:** effects on the same stat don't add up; the strongest counts, and a weaker one that is still running takes over when it ends. One place holds these rules for abilities, potions, ancestry and monsters: `Core/Effects.luau` (K-22).
- **Ultimates** cost a full charge and no other resource. Charge comes from damage dealt to enemies, health lost to them and, slowly, time (`class_rules.csv`). It starts empty each raid and is lost on death. An interrupted ultimate keeps its charge but waits 10 s.
- **Unlit:** hidden only in darkness while moving slowly. Attacking or standing in light ends it. Other abilities don't.

### Blows with weight (D-043)
The Warrior sets the pattern for every class: **an ability must visibly do something to an enemy or to the space.** Plain damage or armour bonuses belong on gear. Rules in `Core/Impact.luau`, `Core/Combat.luau` and `Core/Abilities.luau`; numbers in `effects.csv` and `class_rules.csv`.

| Key | Warrior ability | What it does | Tell |
|---|---|---|---|
| Q | Hold the Line | Blocks the front for 10 stamina a second and throws back whoever strikes it | Braced stance |
| E | Shield Charge | Rams the first enemy, throws them 3 m | The run |
| R | Cleave | Wide sweep in front, throws everyone hit 3 m | 450 ms wind-up |
| Z | Skull Crusher | Overhead blow, breaks a guard, floors the target for 1.2 s | 700 ms wind-up, lit weapon |
| X | Ground Breaker | Floors everyone within 6 m for 1.5 s | 800 ms wind-up |

- **Strikes** (Cleave, Skull Crusher): ordinary hits don't break the wind-up, a stagger does.
- **Walls:** a body thrown into a wall or closed door takes 8 damage and a longer stagger. Someone still inside the 2.5 s of safety takes the damage but isn't staggered again. A thrown body knocks others aside.
- **Size:** elites are thrown half as far and stagger instead of falling. Bosses don't move.
- **Answers for players:** a roll dodges everything; a perfect block parries both strikes; a plain guard cuts the throw to 40% and stops the stagger (Shield Charge too), except against Skull Crusher. After an ability holds a player, others can't hold them for 2.5 s.

### Starting kits (D-044)

| Key | Mage | Rogue | Ranger | Cleric |
|---|---|---|---|---|
| Q | **Kindle**: hang a floating flame; aim at a flame or lamp to burst it, throwing everyone near back on fire | **Unlit**: near-invisible in the dark | **Read the Signs**: footprints glow, blood in red | **Hallowed Ground**: throws enemies out of a ring, slows them, heals the team in it |
| E | **Firebolt**: throws the target back and burns | **Slip Through**: dash through enemies, cutting each | **Snare**: holds whoever steps in it | **Rebuke**: a front of force that throws enemies back |
| R | **Flame Wall**: blocks sight, burns whoever crosses | **Ambush**: from behind or hiding, hits twice as hard and floors | **Pinning Shot**: carries the target back and nails them to a wall | **Lifeline**: heals a teammate and pulls them to you, or heals yourself for less |
| Z | **Frost Lance**: freezes the target's feet, then slows | **Smoke Vial**: a cloud nobody sees through | **Break Away**: kick the enemy and leap back | **Judgement**: a marked spot, then a hammer from above |
| X | **Winter's Hold** | **Nightfall** | **Black Rain** | **Last Light**: for 5 s nobody near you can die |

- **From behind** (`backstab` rows in `effects.csv`): Ambush counts it from hiding as well.
- **Shields** (Ward, Kindred Ward, Standfast) don't add up: the stronger one stays. Someone shielded glows, and what is left shows by their health and over a teammate's head, next to a health bar.
- **Teammates:** ability missiles pass through them and area spells don't hurt them. Weapon hits still do half damage.
- **Fire** never breaks a cast. A roll gets through a Flame Wall unhurt.
- **Smoke and Flame Wall** block monsters' sight as well.
- **Hallowed Ground, Last Light, Binding Chain, Ward, Bar the Door, Standfast and Caltrops** cast in 450 ms, so only a stagger stops them: they are used where the blows land.
- **No starting ability holds a player over 2 s**, and the 2.5 s of safety after a hold counts here too.
- Zones, traps and marks live in `Services/AbilityService`, shapes in `Core/Zone`, looks in `client/Spells`.

### Abilities to choose (D-045)

| Class | |
|---|---|
| Warrior | **Bar the Door**: Slam the nearest door and bar it. **War Cry**: Monsters within 10 m switch their attention to you for 6 s; allies in range regain 20 stamina. **Hook Chain**: Throw a hooked chain. **Crashing Leap**: Jump up to 9 m to where you aim. |
| Mage | **Chain Lightning**: Lightning for 28 damage that jumps to 2 more enemies within 8 m. **Ward**: Wrap a teammate in a shield that soaks up 60 damage for 8 s. **Blink**: Vanish and step out of the air up to 8 m ahead, straight through anyone in the way. **Undertow**: The air folds in on a point: enemies within 5 m of it are dragged to the middle. |
| Rogue | **Caltrops**: Scatter spikes over 2.5 m of floor for 30 s. **Decoy Whistle**: Throw a whistle that clatters where it lands for 3 s. **Trade Places**: Throw a marked knife. **Vault**: Spring over the enemy in front of you and land behind their back. |
| Ranger | **Rope Arrow**: Shoot a line to where you aim, up to 18 m away, and haul yourself along it. **Flare Arrow**: An arrow that burns bright for 20 s. **Split Shot**: Five arrows in a fan. **Powder Arrow**: An arrow with a short fuse. |
| Cleric | **Kindred Ward**: Wrap a teammate, or yourself, in light that soaks up 50 damage for 6 s. **Binding Chain**: A flying chain that holds the first enemy it meets for 1.2 s. **Intercede**: Rush to a teammate's side and throw back the enemies around them. **Wall of Light**: Raise a 6 m wall of light for 6 s. |

- **Places** a talent or ability leaves behind (domes, walls of light, broken ground, smoke) are zones in `Services/AbilityService`; domes and walls stop enemy missiles (`Zone.stops`).
- **A barred door** (Bar the Door) opens for nobody, from either side, until the time is up (`Door.bar`).
- **Nothing is wasted:** an ability with no target or no door in reach refuses to start and costs nothing.
- Looks are in `client/SpellsMore`.

### Necromancer, Paladin and Shadow Knight (D-048)

**Necromancer**

| Key | Ability | What it does |
|---|---|---|
| Q | **Raise Dead** | Aim at a body and it gets up to fight for you for 45 s. With no body near, a weaker skeleton claws its way out of the floor for 25 s. Two servants at a time. |
| E | **Grave Grasp** | Dead hands burst out of the floor: everyone within 3 m of the spot is held for 1.2 s and slowed while they stay among them. |
| R | **Bone Spear** | A spear of bone for 26 damage that throws its target back and breaks into splinters that cut those near. |
| Z | **Burst Bones** | Blow up a body or one of your servants: everyone within 4 m is thrown back and staggered. What the body carried stays. |
| X | **Night of the Dead** | Four of the dead rise round you and fight for 20 s, on top of the servants you have. |
| to choose | **Set Upon** | Your servants leap at the spot you aim at and knock flat whoever is under them. |
| to choose | **Grave Step** | You and the servant nearest your aim change places. |
| to choose | **Grave Mist** | A green mist bursts out of the floor and chokes whoever stands there. For 6 s it poisons and slows enemies inside. Your servants walk through it unharmed. |
| to choose | **Soul Siphon** | Rip at a soul: 16 damage, the enemy is dragged 4 m towards you and you are healed for 16. |
| ultimate, to choose | **Bone Colossus** | A giant of bone climbs out of the floor and fights for you for 25 s. Its fists stagger. |

**Paladin**

| Key | Ability | What it does |
|---|---|---|
| Q | **Radiance** | For 8 s you shine: the light goes where you go, shows anyone hiding within 6 m and burns enemies who stay close. |
| E | **Smite** | A blow that staggers. A second later light falls on the same spot and throws everyone near it back. |
| R | **Flying Aegis** | Throw a shield of light at an enemy. It staggers them and flies on to 2 more within 7 m. |
| Z | **Dawn Banner** | Plant a banner: enemies within 5 m of it are thrown back, monsters turn on you, and for 8 s your team runs faster around it. |
| X | **Wings of Dawn** | Rise on wings of light and come down up to 14 m away: everyone within 5 m is thrown back and knocked flat for 1.3 s. |
| to choose | **Lay on Hands** | Heal a teammate for 45. With no teammate in sight it heals you for 30. |
| to choose | **Lance of Dawn** | Run 9 m behind a lance of light, straight through everyone, throwing each of them aside. |
| to choose | **Blinding Light** | A flash that leaves everyone in front of you within 7 m reeling and shows them, hidden or not, for 6 s. |
| to choose | **Hurled Hammer** | A hammer of light that knocks the first enemy it meets flat. |
| ultimate, to choose | **Sanctum** | A dome of light, 5 m wide each way, stands for 6 s. Enemies are thrown out of it and stay out, and their arrows and spells break on it. |

**Shadow Knight**

| Key | Ability | What it does |
|---|---|---|
| Q | **Shroud of Dusk** | For 7 s a cloud of darkness goes where you go. Lights near you die as it rises, nobody sees into it, and enemies inside are slowed. |
| E | **Reaping Cut** | A wide cut that drags everyone it hits towards you and heals you for 8 for each of them. |
| R | **Stalk** | Melt into shadow and step out behind the enemy ahead of you, up to 9 m away. |
| Z | **Black Spikes** | Shadow gathers on a spot you aim at. A second later spikes burst out of it and knock everyone there flat. |
| X | **Eclipse** | Every light within 25 m dies for 10 s, and enemies within 9 m are dragged to you, staggered and drained. |
| to choose | **Blood Price** | Cut yourself for 15 health: you gain 45 Malice and the blood throws back everyone within 4 m and leaves them bleeding. |
| to choose | **Shadow Lance** | A lance of shadow for 24 damage that knocks its target back and slows them. |
| to choose | **Black Chains** | Chains whip out of the floor and hold everyone within 4.5 m of you for 1.2 s. |
| to choose | **Terror** | Your shadow rears up: everyone in front of you within 6 m is driven 5 m away. |
| ultimate, to choose | **Black Blade** | For 8 s every hit with your weapon throws its target back and heals you for 10. |

- **Servants** (`Core/Servant`, `Services/ServantService`): two at a time from Raise Dead, plus those of the ultimates. They follow, attack the nearest enemy they can see, and give up a chase 15 m from their Necromancer. When their Necromancer is out of sight they follow their footsteps, and they walk on for 2 s to where an enemy was last seen. Lost, stuck or on another floor they come out of the ground beside them. They stand behind their Necromancer, out of the line of aim, and the crosshair looks past them. They can't open doors, and don't hold one open either: it shuts, and they come out of the ground on their Necromancer's side. A new one takes the place of the one with the least left in it, and Raise Dead refuses bare bones that would only replace a better servant. Their Necromancer sees health and time left over each. In the Old Cellars they leave other players alone. Monsters and enemies fight them like anyone else. Their blows give half the ultimate charge, and their kills count for the Necromancer.
- **A body can be used once**, by any Necromancer, a player's too. What it carried stays behind in a shroud.
- **Places that walk along** (Radiance, Shroud of Dusk) end when their caster dies.
- **Life drain** heals only if the blow lands: a guard or a roll gives nothing.
- **Blood Price** never takes the last point of health.
- **Nothing is wasted:** Burst Bones, Set Upon, Grave Step and Flying Aegis refuse to start without a target.
- Looks are in `client/SpellsOaths`.

### Ultimates

| Class | From level 1 | To choose later |
|---|---|---|
| Warrior | **Ground Breaker**: throws everyone around and floors them | **Standfast**: shields the team and draws monsters |
| Mage | **Winter's Hold**: holds, then slows everyone in a circle | **False Dawn**: a small sun that cannot be snuffed |
| Rogue | **Nightfall**: every light nearby dies | **Mirrorwalk**: vanish while three copies run off |
| Ranger | **Black Rain**: denies a circle with falling arrows | **The Long Hunt**: the team sees enemies who hurry |
| Cleric | **Last Light**: nobody near can die for 5 s | **Great Bell**: a toll that floors everyone around |
| Necromancer | **Night of the Dead**: four more servants for 20 s | **Bone Colossus**: one huge servant for 25 s |
| Paladin | **Wings of Dawn**: a leap that floors everyone where it lands | **Sanctum**: a dome enemies can't stay in |
| Shadow Knight | **Eclipse**: lights die, everyone near is dragged in and drained | **Black Blade**: every weapon hit throws and heals |

Counter-play: stand still or walk against The Long Hunt; attack or wait out Mirrorwalk's 3 s; leave the circle for Black Rain and Winter's Hold; relight after Nightfall's 10 s. All but Mirrorwalk and Last Light take 500 ms or more to cast, so a hit stops them.

## 8. Open questions
- Should Mage's Resonance be restorable from potions (convenience vs. tension)? Proposed: no.
- Friendly fire on spells: none for now (D-044); weapon hits do half.
