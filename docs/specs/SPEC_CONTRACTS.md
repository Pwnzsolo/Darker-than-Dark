# Spec: Quests, Contracts and Guild Reputation

K-21, T-066 (D-053) · Rules in `Core/Contracts.luau`, windows in `Core/QuestModel.luau` · Data in `Data/Town/quests.csv`, `contracts.csv`, `guilds.csv`, `guild_ranks.csv`
Players see "quests" and "trust". In the code the daily ones are contracts, and trust is the guild's reputation.
Depends on: GDD section 10.

## 1. The three guilds
They all came when the dungeon was found, and each wants something different from it.

- **The Wickwardens** ("Leave one burning."): lamp-keepers. They believe every light carried below pushes the Murk back an inch. They pay for oil and torches, and for killing whatever snuffs them.
- **The Patient Sextons** ("Everyone gets a grave."): gravediggers whose dead won't stay put. They pay for each one laid down again.
- **The Ropewright Company** ("What goes down comes up."): climbers, hauliers and honest thieves. They pay for opened doors and heavy finds.

Each guild has one merchant who speaks for it (`guilds.csv`): Oda Marrick for the Wickwardens, Tamsin Vey for the Sextons, Harl Brannock for the Ropewrights. Players only ever deal with the merchant.

## 2. The merchants' own quests
- Six per merchant, one after the other, always on: nothing to accept, and they never run out.
- They **add up over many raids**, but only what was done in a raid the player got out of alive. They count beside the daily ones.
- They pay 40 to 400 gold and 20 to 120 trust. All six bring a merchant to trust level 3; daily quests do the rest.
- New quests go at the end of a merchant's list: the save only remembers how many are done.

## 3. Daily quests (contracts)
- Each player gets **5 offers a day**, at least one from every guild, and may hold **2**. A new day replaces the offers but never the held ones.
- A contract is done **in one raid**, and only counts if the player **gets out alive**. Dying loses the progress, not the contract.
- Handing one back frees the place, but it doesn't return to the board.
- Kinds: kill monsters, open things, bring things back, or leave a certain way. Things a player brought in themselves don't count.
- Nobody is offered something their map doesn't have (`needs_layer`), or that their rank doesn't allow (`min_rank`).

- Only monsters, chests and exits that are in the game are asked for: Sealed Gates, the Last Light and the Abbey's monsters come back once they are built.
- What counts as "found below" is worked out by kind: what the player carries out, less what they took in. The lent kit counts as taken in.

## 4. Rewards
**Never power.** Quests give gold, trust, cosmetic titles, recipes and a wider choice at the merchant, never anything better than Fine, and all of it can also be found. A recipe opens another way to get an item that can also be found.

- Easy contracts pay 60 to 110 gold, about a tenth of what a cleared first layer sells for. The hardest pays 400.
- Each guild has 4 ranks, at 40, 120, 300 and 650 reputation. Rank 1 takes about 3 contracts, rank 4 about 30.
- Every rank gives a title. Rank 2 teaches a recipe.
- **Better stock** (`min_rank` in `stock.csv`): potions, more Fine gear, bigger bags and keys at trust levels 1 to 4. The market shows locked offers and the level they need. They come after the other rows, so a new level never reshuffles what is already on the shelves.

## 5. In the game
- **Quest Board** in the village, and a Quests button in the market: one window with the three merchants and the daily quests.
- **In a raid:** a short list at the right edge, with a gold flash when something counts and "Get out!" when it is done.
- **Paid on the way out**, in the same save as the loot, so a crash can't pay twice or take the loot and lose the pay.
- Not built: showing a title next to a player's name.
