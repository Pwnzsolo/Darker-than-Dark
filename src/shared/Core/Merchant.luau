--!strict
-- Town merchants (K-17): prices, stock that changes on a timer, buying and selling. Pure: no Roblox
-- services. Every sale goes through Profile.trade, so it happens completely or not at all.
--
-- Stock is worked out from the merchant, the time and the player, not stored: every server shows a player
-- the same shelves, and players never race each other for one. Only what they already bought from
-- this stock has to be remembered (Bought).
local Affixes = require("./Affixes")
local Contracts = require("./Contracts")
local Profile = require("./Profile")
local RaidLedger = require("./RaidLedger")
local Rng = require("./Rng")

local Merchant = {}

export type Db = {
	profile: Profile.Db,
	affixes: Affixes.Db,
	rules: { [string]: number }, -- town_rules.csv
	merchants: { any }, -- merchants.csv, in menu order
	byId: { [string]: any },
	buys: { [string]: { [string]: boolean } }, -- merchant -> template families
	stock: { [string]: { any } },
	members: { [string]: { any } }, -- family group -> templates
	bestCut: { [string]: number }, -- template family -> the best sell cut in town
	contracts: Contracts.Db,
	guildOf: { [string]: string }, -- merchant -> the guild whose reputation is their trust
}

export type Offer = {
	index: number,
	templateId: string,
	rarity: number,
	affixes: Affixes.Set?,
	quantity: number, -- left to buy
	price: number, -- for one
	rank: number, -- how far the merchant must trust the player before they sell it (Merchant.rank)
}

-- What a player bought from the current stock. Starts as Merchant.nothingBought().
export type Bought = { period: number, count: { [string]: number } }

function Merchant.db(
	profile: Profile.Db,
	affixes: Affixes.Db,
	templates: { any },
	familyRows: { any },
	merchantRows: { any },
	stockRows: { any },
	ruleRows: { any },
	contracts: Contracts.Db
): Db
	local db: Db = {
		profile = profile,
		affixes = affixes,
		rules = {},
		merchants = merchantRows,
		byId = {},
		buys = {},
		stock = {},
		members = {},
		bestCut = {},
		contracts = contracts,
		guildOf = {},
	}
	for _, g in contracts.guilds do
		db.guildOf[g.merchant] = g.id
	end
	local groups: { [string]: { string } } = {}
	for _, r in familyRows do
		groups[r.family_group] = r.template_families
		db.members[r.family_group] = {}
		for _, t in templates do
			if table.find(r.template_families, t.family) then
				table.insert(db.members[r.family_group], t)
			end
		end
	end
	for _, r in ruleRows do
		db.rules[r.param] = r.value
	end
	for _, m in merchantRows do
		db.byId[m.id] = m
		db.stock[m.id] = {}
		local buys: { [string]: boolean } = {}
		for _, name in m.buys do -- a family group, or one family
			for _, family in groups[name] or { name } do
				buys[family] = true
				db.bestCut[family] = math.max(db.bestCut[family] or 0, m.sell_cut)
			end
		end
		db.buys[m.id] = buys
	end
	for _, r in stockRows do
		table.insert(db.stock[r.merchant], r)
	end
	return db
end

-- Prices -----------------------------------------------------------------------------------------

-- What one unit is worth: the base value times the rarity's multiplier. Affixes don't change it, so
-- the smith can't be used to make money.
function Merchant.value(templateId: string, rarity: number, db: Db): number
	return db.profile.items.templates[templateId].base_value * db.affixes.rarities[rarity].value_mult
end

function Merchant.buyPrice(merchantId: string, templateId: string, rarity: number, db: Db): number
	return math.ceil(Merchant.value(templateId, rarity, db) * db.byId[merchantId].buy_mult - 1e-9)
end

-- What a full repair costs. 0 if nothing is wrong with it.
function Merchant.repairCost(item: RaidLedger.Item, db: Db): number
	if item.wear == nil then
		return 0
	end
	local t: any = db.profile.items.templates[item.templateId]
	local value = Merchant.value(item.templateId, item.rarity, db)
	return math.ceil(value * db.rules.repair_share * item.wear / t.durability - 1e-9)
end

-- What a merchant pays for some units of an item, or nil if they don't want it. Coins are worth
-- exactly their number everywhere. Worn-down gear pays less by what the repair would cost.
function Merchant.sellPrice(merchantId: string, item: RaidLedger.Item, quantity: number, db: Db): number?
	local family = db.profile.items.templates[item.templateId].family
	if family == "currency" then
		return quantity
	elseif not db.buys[merchantId][family] then
		return nil
	end
	local full = Merchant.value(item.templateId, item.rarity, db) * quantity * db.byId[merchantId].sell_cut
	return math.max(0, math.floor(full + 1e-9) - Merchant.repairCost(item, db))
end

-- Stock ------------------------------------------------------------------------------------------

function Merchant.period(now: number, db: Db): number
	return math.floor(now / db.rules.restock_s)
end

-- Seconds until the shelves change.
function Merchant.restockIn(now: number, db: Db): number
	return (Merchant.period(now, db) + 1) * db.rules.restock_s - now
end

function Merchant.nothingBought(): Bought
	return { period = -1, count = {} }
end

local function hash(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		-- times 16777619, in parts so doubles stay exact
		h = bit32.band(h * 403 + bit32.lshift(bit32.band(h, 0xFF), 24), 0xFFFFFFFF)
	end
	return h
end

local function key(merchantId: string, index: number): string
	return merchantId .. ":" .. index
end

-- How far a merchant trusts this player: 0 to 4, from quests (Core/Contracts).
function Merchant.rank(merchantId: string, profile: Profile.Profile, db: Db): number
	return Contracts.rank(profile.contracts, db.guildOf[merchantId], db.contracts)
end

-- What a merchant has for this player now, with what they don't sell to them yet: see `rank`. `now` is the wall clock (os.time()), the same on all servers.
function Merchant.offers(merchantId: string, userId: number, bought: Bought, now: number, db: Db): { Offer }
	local period = Merchant.period(now, db)
	local rng = Rng.new(hash(`{merchantId}/{period}/{userId}`))
	local out: { Offer } = {}
	for _, row in db.stock[merchantId] do
		for _ = 1, rng:int(row.offers_min, row.offers_max) do
			local t: any
			if row.entry_type == "item" then
				t = db.profile.items.templates[row.ref]
			else
				local list = db.members[row.ref]
				t = list[rng:int(1, #list)]
			end
			local index = #out + 1
			local quantity = rng:int(row.qty_min, row.qty_max)
			if bought.period == period then
				quantity -= bought.count[key(merchantId, index)] or 0
			end
			table.insert(out, {
				index = index,
				templateId = t.id,
				rarity = row.rarity,
				affixes = Affixes.roll(rng, t, row.rarity, db.affixes),
				quantity = math.max(0, quantity),
				price = Merchant.buyPrice(merchantId, t.id, row.rarity, db),
				rank = row.min_rank,
			})
		end
	end
	return out
end

-- Buying and selling -----------------------------------------------------------------------------

-- Buy from offer `index` of the stock the player was looking at (`period`). Save the new profile and
-- the new Bought together.
function Merchant.buy(
	profile: Profile.Profile,
	bought: Bought,
	merchantId: string,
	period: number,
	index: number,
	quantity: number,
	now: number,
	db: Db,
	newUid: () -> string
): (Profile.Profile?, Bought?, string?)
	if db.byId[merchantId] == nil then
		return nil, nil, "unknown_merchant"
	elseif period ~= Merchant.period(now, db) then
		return nil, nil, "restocked"
	end
	local offer = Merchant.offers(merchantId, profile.userId, bought, now, db)[index]
	if offer == nil then
		return nil, nil, "unknown_offer"
	elseif offer.rank > Merchant.rank(merchantId, profile, db) then
		return nil, nil, "not_trusted"
	elseif not (quantity >= 1) or quantity % 1 ~= 0 then
		return nil, nil, "bad_quantity"
	elseif quantity > offer.quantity then
		return nil, nil, "sold_out"
	end
	local p, why = Profile.trade(profile, db.profile, {
		gold = -offer.price * quantity,
		give = {
			{
				templateId = offer.templateId,
				rarity = offer.rarity,
				quantity = quantity,
				affixes = offer.affixes,
			},
		},
	}, newUid)
	if p == nil then
		return nil, nil, why
	end
	local count = if bought.period == period then table.clone(bought.count) else {}
	local k = key(merchantId, index)
	count[k] = (count[k] or 0) + quantity
	return p, { period = period, count = count }, nil
end

-- Sell some units of an item. Refused when it would pay nothing.
function Merchant.sell(
	profile: Profile.Profile,
	merchantId: string,
	uid: string,
	quantity: number,
	db: Db
): (Profile.Profile?, string?)
	if db.byId[merchantId] == nil then
		return nil, "unknown_merchant"
	end
	local item = profile.items[uid]
	if item == nil then
		return nil, "not_owned"
	elseif not (quantity >= 1) or quantity > item.quantity or quantity % 1 ~= 0 then
		return nil, "bad_quantity"
	end
	local price = Merchant.sellPrice(merchantId, item, quantity, db)
	if price == nil then
		return nil, "not_interested"
	elseif price == 0 then
		return nil, "worthless"
	end
	return Profile.trade(profile, db.profile, { gold = price, take = { [uid] = quantity } })
end

-- Put all looted coins in the purse. Returns the same profile when there are none.
function Merchant.bankCoins(profile: Profile.Profile, db: Db): (Profile.Profile?, string?)
	local take: { [string]: number } = {}
	local gold = 0
	for uid, item in profile.items do
		if item.raid == nil and db.profile.items.templates[item.templateId].family == "currency" then
			take[uid] = item.quantity
			gold += item.quantity
		end
	end
	if gold == 0 then
		return profile, nil
	end
	return Profile.trade(profile, db.profile, { gold = gold, take = take })
end

return Merchant
