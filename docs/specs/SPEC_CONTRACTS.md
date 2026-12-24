# Spec: Contracts and Guild Reputation

K-21 · Rules in `Core/Contracts.luau` · Data in `Data/Town/contracts.csv`, `guilds.csv`, `guild_ranks.csv`
Depends on: GDD section 10.

## 1. The three guilds
They all came when the dungeon was found, and each wants something different from it.

- **The Wickwardens** ("Leave one burning."): lamp-keepers. They believe every light carried below pushes the Murk back an inch. They pay for oil and torches, and for killing whatever snuffs them.
- **The Patient Sextons** ("Everyone gets a grave."): gravediggers whose dead won't stay put. They pay for each one laid down again.
- **The Ropewright Company** ("What goes down comes up."): climbers, hauliers and honest thieves. They pay for opened doors and heavy finds.

## 2. How contracts work
- Each player gets **5 offers a day**, at least one from every guild, and may hold **2**. A new day replaces the offers but never the held ones.
- A contract is done **in one raid**, and only counts if the player **gets out alive**. Dying loses the progress, not the contract.
- Handing one back frees the place, but it doesn't return to the board.
- Kinds: kill monsters, open things, bring things back, or leave a certain way. Things a player brought in themselves don't count.
- Nobody is offered something their map doesn't have (`needs_layer`), or that their rank doesn't allow (`min_rank`).

## 3. Rewards
**Never power.** Contracts give gold, reputation, cosmetic titles and recipes. A recipe opens another way to get an item that can also be found.

- Easy contracts pay 60 to 110 gold, about a tenth of what a cleared first layer sells for. The hardest pays 400.
- Each guild has 4 ranks, at 40, 120, 300 and 650 reputation. Rank 1 takes about 3 contracts, rank 4 about 30.
- Every rank gives a title. Rank 2 teaches a recipe.
