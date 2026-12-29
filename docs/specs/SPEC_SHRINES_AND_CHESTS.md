# Spec: shrines, fallen teammates and risky chests (D-050)

Numbers live in `Data/Raid/shrines.csv` and `Data/Raid/chest_perils.csv`. Rules: `Core/Perils`, `Core/Souls`. In the game: `ShrineService`, `SoulService`, `ChestService` on the server, `FallenUi` and `PerilFx` on the client.

## 1. Shrines
Seven on every floor, in the middle of combat, loot and shrine rooms, at least two rooms from an entrance. Hold **F** to use one.

| Shrine | On a floor | Gives |
|---|---|---|
| Mending | 2 | 60% of full health over 6 s; ends burning, poison and bleeding |
| the Wind | 1 | 15% faster for 90 s |
| the Ward | 1 | a shell that soaks the next 35 damage, for up to 120 s |
| Embers | 1 | for 60 s every hit you land sets enemies alight (5 a second for 3 s) |
| Return | 2 | stands a fallen teammate up again |

- The first four take 1.5 s, once for each player and 4 times in total. Then the shrine goes dark.
- One blessing at a time: a new one takes the old one's place.
- Everyone can see what a player is blessed with.

## 2. A fallen teammate
1. Someone dies while a party mate still stands in the dungeon. Their body and everything on it stays where it is, for anyone to loot.
2. Their **soul** lies above the body. Only their party sees its name and can pick it up (hold **G**). They watch a teammate meanwhile.
3. The carrier walks with a bright light behind them that everyone can see. It goes down the stairs with them. If the carrier dies, leaves or extracts, the soul stays where they were.
4. At a **Shrine of Return** the carrier holds **F** for 8 s. It is heard 30 m away, and being hurt breaks it off. The shrine works once.
5. The teammate stands up beside it with half their health and **empty hands**. Their things are still on their body and still theirs.

- They may give up at any time and go to the village; the button asks twice. When nobody of their party stands any more, they go by themselves. Either way it counts as an ordinary death.
- The time spent fallen earns no XP. Playing alone, nothing changes.
- Items follow the rules of SPEC_ITEM_LEDGER: what a returned player doesn't carry out is lost, and what a teammate carries out is the teammate's.
- The downed state of D-020 (60 s on the ground, a mate helps you up) is still not built. It can come before this one.

## 3. Risky chests
Decided on the server for each chest, and never sent to clients. Chests in entrance rooms are always safe.

| | Small | Large | What happens | What gives it away |
|---|---|---|---|---|
| Ordinary | 72% | 52% | | |
| Darts | 7% | 10% | from the front: 12 damage, then poison | a row of small holes under the lock |
| Fire | 7% | 12% | all round: 14 damage, then burning | soot along the lid |
| Bell | 7% | 8% | rings four times; monsters within 45 m come to look | a brass bell on the side |
| Mimic | 7% | 18% | bites whoever opens it, then fights | the lid lifts a little now and then |

- **The click.** Darts and fire come 0.6 to 0.7 s after it: roll, or step away. A raised guard stops darts. Monsters and rivals in reach are hurt too.
- **Worth it.** A trapped chest holds loot from one floor deeper. A mimic drops its own.
- **Look it over.** Hold **G** for 3 s: a trap is taken apart, and a mimic is caught unawares and reels.
- **Hit it** or shoot it: the trap goes off, or the mimic wakes without its first bite.

## 4. To try in Studio (nothing here has been seen in the game yet)
With one player:
- [ ] Every shrine: how it looks on all three floors, how it feels, that it goes dark after its last use
- [ ] Each blessing: the look, the time beside the health bar, a second blessing taking over; Embers with a sword, a bow and spells
- [ ] Each trap: the click, rolling away, stepping aside, blocking darts, a monster caught in the fire, monsters coming to the bell
- [ ] The marks: can a careful player see them, and are they too easy?
- [ ] A mimic woken by opening, by looking it over, by a sword and by an arrow; its jaw, its walk, its loot
- [ ] Look it over: the prompt sits well below the other one, also on touch
- [ ] Solo death is as before
With two or more:
- [ ] Fall, watch, soul picked up, down the stairs, brought back, own things picked up again and carried out
- [ ] The carrier dies, extracts by rope and by lift, or leaves the game
- [ ] The fallen player goes to the village, or leaves; the whole party dies
- [ ] A rival can't take the soul, but can loot the body
- [ ] A hit breaks off the return
- [ ] Watching with a third player: "Watch another", and a mate on another floor
Also: frame rate on a busy floor. Sounds are borrowed for now (lock, lift bell, parry); a chest creak, trap click, mimic growl, shrine hum and soul chime are wanted.
