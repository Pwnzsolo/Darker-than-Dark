# Town economy balance

Numbers are in `Data/Town/*.csv`, rules in `Core/Merchant`, `Core/Crafting` and `Core/Upgrade`. These are starting values for playtests.

## Prices

An item's value is its base value times its rarity's multiplier. Affixes don't change it.

| Merchant | Buys from players | Pays | Charges |
|---|---|---|---|
| Oda Marrick, Provisioner | Consumables, materials | 40% | 125% |
| Harl Brannock, Outfitter | Weapons, armour, bags | 40% | 125% |
| Tamsin Vey, Curios | Valuables, jewellery, keys | 60% | 150% |

- **Coins** are worth exactly their number.
- **Merchants never sell better than Fine gear.** Rare and up only comes from the dungeon.
- **Stock** changes every 30 minutes and is each player's own.

## Trust levels

Quests make a merchant trust a player (SPEC_CONTRACTS). Levels need 40, 120, 300 and 650 trust.

| Level | Oda | Harl | Tamsin |
|---|---|---|---|
| 1 | Stamina Draughts, Antidotes | A Fine weapon and a Fine piece of armour, always | Door keys |
| 2 | More Healing Draughts; recipe: Stamina Draught | Fine Satchel; recipe: Expedition Frame | Chest keys; recipe: Antidote |
| 3 | Fine Lantern | Fine Delver's Pack, two more Fine pieces of armour | Another Fine jewel |
| 4 | Many Healing Draughts | Two more Fine weapons | Two more Fine jewels |

## Crafting

| Makes | Uses | Gold | All bought | Bought ready-made |
|---|---|---|---|---|
| 2 Bandages | 2 linen | 3 | 11 | 16 |
| Healing Draught | 3 gravewort, 1 vial | 8 | 32 | 38 |
| 10 Arrows | 1 iron | 3 | 10 | 20 |
| Satchel | 1 linen, 1 leather | 3 | 12 | 13 |
| Delver's Pack | 4 leather, 3 linen, 1 iron | 10 | 48 | Not sold |
| Stamina Draught (trust 2) | 2 gravewort, 1 vial | 3 | 21 | 25 |
| Antidote (trust 2) | 1 gravewort, 1 vial, 1 linen | 3 | 19 | 23 |
| Expedition Frame (trust 2) | 10 leather, 6 linen, 6 iron | 10 | 124 | Not sold |

Crafting always beats buying, most of all with materials found in the dungeon. It never pays to craft something just to sell it.

## The smith

Costs are shares of the item's value, so better gear costs more to keep. For a Rare Arming Sword, worth 240 gold:

| Work | Share | Gold |
|---|---|---|
| Full repair, from worn out | 25% | 60 |
| Add a missing affix | 60% | 144 |
| One step of improving an affix (4 steps at most) | 30% | 72 |

- **Worn gear can become Common** for the difference in value. No other rarity can be raised.
- **The budget:** an item never has more affixes than its rarity allows, or a higher value than a found one can roll. Taking a badly rolled Rare item to the top costs about 580 gold, so it is a goal over several raids.

## No free gold

Datacheck and the tests hold these rules:

- Every merchant pays less than they charge.
- A crafted item sells for less than its materials and gold were worth.
- Smith work never raises what an item sells for by more than it costs.

## Watch in playtests

- One team clearing layer 1 finds about 2,400 gold in value, so a player in a team of three sells for roughly 350. If players can buy everything after two raids, lower the sell cuts first.
- Potions cost about a tenth of that. If everyone always carries full stacks, raise their price before lowering how much they heal.
