--!strict
-- What the Town Square windows show and do (K-23): merchants, the crafter, the smith and the party board.
-- Pure: no Roblox services. The server keeps one Town per player, runs the actions and sends the views;
-- the windows only draw a view and send back what was clicked.
--
-- Every action returns a changed copy, or nil and why not. TownModel.explain turns that into a sentence.
-- Anything that costs or pays gold takes the price the player saw (`expect`), so nobody confirms one
-- price and gets another. The rules themselves are in Core/Merchant, Crafting, Upgrade and Party (K-17).
local Contracts = require("./Contracts")
local Crafting = require("./Crafting")
local HubModel = require("./HubModel")
local Merchant = require("./Merchant")
local Party = require("./Party")
local Profile = require("./Profile")
local RaidLedger = require("./RaidLedger")
local Upgrade = require("./Upgrade")

local TownModel = {}

export type Town = { profile: Profile.Profile, bought: Merchant.Bought }

export type Db = { hub: HubModel.Db, merchant: Merchant.Db, crafting: Crafting.Db }

-- Uids the player has equipped in a loadout, to warn before selling them. Leave out if unknown.
export type InUse = { [string]: boolean }

export type ItemView = {
	templateId: string, -- for the picture
	name: string,
	rarity: number,
	color: string, -- hex
	quantity: number,
	stats: string,
	tooltip: string,
}

export type OfferView = ItemView & {
	index: number,
	price: number, -- for one
	most: number, -- how many the player could buy now
	blocked: string?, -- why none
	rank: number?, -- only sold once the merchant trusts the player this far
}

export type SellView = ItemView & {
	uid: string,
	price: number, -- for the whole stack
	inUse: boolean,
}

export type MerchantView = {
	id: string,
	name: string,
	title: string,
	description: string,
	gold: number,
	period: number, -- send this back with a purchase
	restockIn: number, -- seconds
	offers: { OfferView },
	sell: { SellView }, -- best paid first
	coins: number, -- loose coins that can be banked
}

export type RecipeView = ItemView & {
	id: string,
	gold: number,
	inputs: { { name: string, have: number, need: number, enough: boolean } },
	most: number, -- how many times it can be made now
	blocked: string?,
}

export type SmithOption = {
	kind: string,
	affix: string?,
	label: string,
	cost: number,
	affordable: boolean,
}

export type SmithItem = ItemView & {
	uid: string,
	condition: number, -- 1 as new, 0 worn out
	inUse: boolean,
	options: { SmithOption },
}

export type PartyRow = { id: string, leader: number, members: { number }, open: boolean }

export type PartyView = {
	mine: PartyRow?,
	leading: boolean,
	max: number,
	invites: { PartyRow },
	board: { PartyRow }, -- open parties with room, not the player's own
	check: string, -- "none" | "waiting" | "ready" | "expired"
	ready: { [number]: boolean }, -- who said yes
	checkLeft: number, -- seconds
}

function TownModel.new(profile: Profile.Profile, bought: Merchant.Bought?): Town
	return { profile = profile, bought = bought or Merchant.nothingBought() }
end

-- Sentences ----------------------------------------------------------------------------------------

local WHY: { [string]: string } = {
	in_raid = "That is still in a raid.",
	not_enough_gold = "You don't have enough gold.",
	no_space = "Your stash is full.",
	not_owned = "You no longer have that.",
	bad_quantity = "Choose how many first.",
	sold_out = "That is sold out.",
	not_trusted = "Do their quests to unlock this.",
	not_learned = "You don't know that recipe yet. Do quests to learn it.",
	restocked = "The stock has just changed. Have another look.",
	price_changed = "The price has changed. Check it and confirm again.",
	not_interested = "This merchant doesn't buy that.",
	worthless = "Nobody would pay for that.",
	nothing = "Choose something first.",
	missing_materials = "You are missing materials.",
	not_possible = "The smith can't do that to this item.",
	in_party = "That player is already in a party.",
	already_member = "They are already in your party.",
	no_party = "That party is gone.",
	not_leader = "Only the party leader can do that.",
	full = "The party is full.",
	no_invite = "That invitation has run out.",
	not_open = "That party isn't open to everyone.",
	not_member = "They aren't in your party.",
	yourself = "That is you.",
	already_checking = "A ready check is already running.",
	no_check = "There is no ready check.",
	not_ready = "Not everyone is ready.",
}

-- For the player. Anything unexpected gets a general sentence, never a code.
function TownModel.explain(why: string?): string
	return why and WHY[why] or "That didn't work. Please try again."
end

-- Items ------------------------------------------------------------------------------------------

local function itemView(item: RaidLedger.Item, db: Db): any
	return {
		templateId = item.templateId,
		name = HubModel.itemName(item, db.hub),
		rarity = item.rarity,
		color = db.hub.rarities[item.rarity].color_hex,
		quantity = item.quantity,
		stats = HubModel.statsText(item, db.hub),
		tooltip = HubModel.tooltip(item, db.hub),
	}
end

-- An item that doesn't exist yet, to show what a purchase or recipe gives.
local function sample(
	templateId: string,
	rarity: number,
	quantity: number,
	affixes: { [string]: number }?
): RaidLedger.Item
	return { uid = "", templateId = templateId, rarity = rarity, quantity = quantity, affixes = affixes }
end

-- Merchants ----------------------------------------------------------------------------------------

function TownModel.merchantView(
	town: Town,
	merchantId: string,
	now: number,
	inUse: InUse?,
	db: Db
): MerchantView?
	local m = db.merchant.byId[merchantId]
	if m == nil then
		return nil
	end
	local profile = town.profile
	local view: MerchantView = {
		id = m.id,
		name = m.name,
		title = m.title,
		description = m.description,
		gold = profile.gold,
		period = Merchant.period(now, db.merchant),
		restockIn = Merchant.restockIn(now, db.merchant),
		offers = {},
		sell = {},
		coins = 0,
	}
	for _, offer in Merchant.offers(merchantId, profile.userId, town.bought, now, db.merchant) do
		local row: any = itemView(sample(offer.templateId, offer.rarity, offer.quantity, offer.affixes), db)
		row.index, row.price = offer.index, offer.price
		row.most = math.min(offer.quantity, math.floor(profile.gold / offer.price))
		if offer.rank > Merchant.rank(merchantId, profile, db.merchant) then
			row.blocked, row.rank, row.most = "not_trusted", offer.rank, 0
		elseif offer.quantity == 0 then
			row.blocked = "sold_out"
		elseif row.most == 0 then
			row.blocked = "not_enough_gold"
		end
		table.insert(view.offers, row)
	end
	for uid, item in profile.items do
		if item.raid == nil then
			if db.hub.profile.items.templates[item.templateId].family == "currency" then
				view.coins += item.quantity
			else
				local price = Merchant.sellPrice(merchantId, item, item.quantity, db.merchant)
				if price and price > 0 then
					local row: any = itemView(item, db)
					row.uid, row.price = uid, price
					row.inUse = inUse ~= nil and inUse[uid] == true
					table.insert(view.sell, row)
				end
			end
		end
	end
	table.sort(view.sell, function(a: SellView, b: SellView): boolean
		return if a.price == b.price then a.uid < b.uid else a.price > b.price
	end)
	return view
end

-- `period` and `expect` (the total) come from the view the player confirmed.
function TownModel.buy(
	town: Town,
	merchantId: string,
	period: number,
	index: number,
	quantity: number,
	expect: number,
	now: number,
	db: Db,
	newUid: () -> string
): (Town?, string?)
	local profile, bought, why =
		Merchant.buy(town.profile, town.bought, merchantId, period, index, quantity, now, db.merchant, newUid)
	if profile == nil or bought == nil then
		return nil, why
	elseif town.profile.gold - profile.gold ~= expect then
		return nil, "price_changed"
	end
	return { profile = profile, bought = bought }, nil
end

-- What a merchant pays for several things together, for the confirm window. `chosen`: uid -> units.
function TownModel.sellTotal(
	town: Town,
	merchantId: string,
	chosen: { [string]: number },
	db: Db
): (number?, string?)
	local after, why = TownModel.sell(town, merchantId, chosen, nil, db)
	if after == nil then
		return nil, why
	end
	return after.profile.gold - town.profile.gold, nil
end

-- Sell all of it or none.
function TownModel.sell(
	town: Town,
	merchantId: string,
	chosen: { [string]: number },
	expect: number?,
	db: Db
): (Town?, string?)
	if next(chosen) == nil then
		return nil, "nothing"
	end
	local profile = town.profile
	for uid, quantity in chosen do
		local after, why = Merchant.sell(profile, merchantId, uid, quantity, db.merchant)
		if after == nil then
			return nil, why
		end
		profile = after
	end
	if expect and profile.gold - town.profile.gold ~= expect then
		return nil, "price_changed"
	end
	return { profile = profile, bought = town.bought }, nil
end

function TownModel.bankCoins(town: Town, db: Db): (Town?, string?)
	local profile, why = Merchant.bankCoins(town.profile, db.merchant)
	if profile == nil then
		return nil, why
	end
	return { profile = profile, bought = town.bought }, nil
end

-- The crafter --------------------------------------------------------------------------------------

-- Recipes in menu order, without the ones a player hasn't learned yet (guild recipes, K-21).
function TownModel.crafterView(town: Town, db: Db): { RecipeView }
	local owned = Crafting.owned(town.profile)
	local out: { RecipeView } = {}
	for _, recipe in db.crafting.list do
		if Contracts.knowsRecipe(town.profile.contracts, recipe.id, db.merchant.contracts) then
			local row: any = itemView(sample(recipe.output, 1, recipe.quantity), db)
			row.id, row.gold, row.inputs = recipe.id, recipe.gold, {}
			row.most = Crafting.most(town.profile, recipe)
			for _, input in recipe.inputs do
				local have = owned[input.templateId] or 0
				table.insert(row.inputs, {
					name = db.hub.profile.items.templates[input.templateId].name,
					have = have,
					need = input.quantity,
					enough = have >= input.quantity,
				})
				if have < input.quantity then
					row.blocked = "missing_materials"
				end
			end
			if row.blocked == nil and town.profile.gold < recipe.gold then
				row.blocked = "not_enough_gold"
			end
			table.insert(out, row)
		end
	end
	return out
end

function TownModel.craft(
	town: Town,
	recipeId: string,
	times: number,
	db: Db,
	newUid: () -> string
): (Town?, string?)
	if not Contracts.knowsRecipe(town.profile.contracts, recipeId, db.merchant.contracts) then
		return nil, "not_learned"
	end
	local profile, why = Crafting.craft(town.profile, recipeId, times, db.crafting, newUid)
	if profile == nil then
		return nil, why
	end
	return { profile = profile, bought = town.bought }, nil
end

-- The smith ----------------------------------------------------------------------------------------

local function optionLabel(o: Upgrade.Option, db: Db): string
	if o.kind == "repair" then
		return "Repair"
	elseif o.kind == "refit" then
		return "Refit to Common"
	elseif o.kind == "add" then
		return "Add a property"
	end
	local a = db.hub.affixes[o.affix :: string]
	local unit = if a.unit == "pct" then "%" else ""
	return `Improve {a.name} from {o.from}{unit} to {o.to}{unit}`
end

-- Everything the smith can work on, most worn first, then by name.
function TownModel.smithView(town: Town, inUse: InUse?, db: Db): { SmithItem }
	local out: { SmithItem } = {}
	for uid, item in town.profile.items do
		local options = if item.raid == nil then Upgrade.options(item, db.merchant) else {}
		if #options > 0 then
			local row: any = itemView(item, db)
			row.uid = uid
			row.condition = Upgrade.condition(item, db.merchant)
			row.inUse = inUse ~= nil and inUse[uid] == true
			row.options = {}
			for _, o in options do
				table.insert(row.options, {
					kind = o.kind,
					affix = o.affix,
					label = optionLabel(o, db),
					cost = o.cost,
					affordable = town.profile.gold >= o.cost,
				})
			end
			table.insert(out, row)
		end
	end
	table.sort(out, function(a: SmithItem, b: SmithItem): boolean
		if a.condition ~= b.condition then
			return a.condition < b.condition
		end
		return if a.name == b.name then a.uid < b.uid else a.name < b.name
	end)
	return out
end

-- `rng`: a Core/Rng the player can't predict; "add" rolls with it.
function TownModel.smith(
	town: Town,
	uid: string,
	kind: string,
	affix: string?,
	expect: number,
	db: Db,
	rng: any
): (Town?, string?)
	local profile, why = Upgrade.apply(town.profile, uid, kind, affix, db.merchant, rng)
	if profile == nil then
		return nil, why
	elseif town.profile.gold - profile.gold ~= expect then
		return nil, "price_changed"
	end
	return { profile = profile, bought = town.bought }, nil
end

-- What repairing everything costs, for one button. Nothing worn: 0.
function TownModel.repairAllCost(town: Town, db: Db): number
	local total = 0
	for _, item in town.profile.items do
		if item.raid == nil and item.wear ~= nil then
			total += math.max(1, Merchant.repairCost(item, db.merchant))
		end
	end
	return total
end

-- Repair everything or nothing.
function TownModel.repairAll(town: Town, expect: number, db: Db): (Town?, string?)
	local cost = TownModel.repairAllCost(town, db)
	if cost == 0 then
		return nil, "nothing"
	elseif cost ~= expect then
		return nil, "price_changed"
	end
	local change: { RaidLedger.Item } = {}
	for _, item in town.profile.items do
		if item.raid == nil and item.wear ~= nil then
			local new = table.clone(item)
			new.wear = nil
			table.insert(change, new)
		end
	end
	local profile, why = Profile.trade(town.profile, db.hub.profile, { gold = -cost, change = change })
	if profile == nil then
		return nil, why
	end
	return { profile = profile, bought = town.bought }, nil
end

-- The party board ----------------------------------------------------------------------------------

local function partyRow(p: Party.Party): PartyRow
	return { id = p.id, leader = p.leader, members = table.clone(p.members), open = p.open }
end

-- One player's view of the shared party state. The buttons call Core/Party on the server directly; its
-- reasons work with TownModel.explain.
function TownModel.partyView(s: Party.State, userId: number, now: number): PartyView
	local mine = Party.get(s, userId)
	local view: PartyView = {
		mine = if mine then partyRow(mine) else nil,
		leading = mine ~= nil and mine.leader == userId,
		max = s.max,
		invites = {},
		board = {},
		check = if mine then Party.checkState(mine, now) else "none",
		ready = {},
		checkLeft = 0,
	}
	if mine and mine.check then
		view.ready = table.clone(mine.check.ready)
		view.checkLeft = math.max(0, mine.check.ends - now)
	end
	for _, p in Party.invitesFor(s, userId, now) do
		table.insert(view.invites, partyRow(p))
	end
	for _, p in Party.board(s) do
		if mine == nil or p.id ~= mine.id then
			table.insert(view.board, partyRow(p))
		end
	end
	return view
end

return TownModel
