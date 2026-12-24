--!strict
-- The town smith (K-17): repairs and upgrades. Pure: no Roblox services. An upgrade never leaves the
-- item's affix budget (Core/Affixes): the smith fills in what a found item of the same rarity could have
-- had, and never raises rarity above Common. Nothing here changes what an item sells for by more than
-- it costs.
local Affixes = require("./Affixes")
local Merchant = require("./Merchant")
local Profile = require("./Profile")
local RaidLedger = require("./RaidLedger")

local Upgrade = {}

export type Option = {
	kind: string, -- "repair" | "refit" | "add" | "improve"
	cost: number,
	affix: string?, -- improve: which one
	from: number?, -- improve: the value now and after
	to: number?,
}

local WORN, COMMON = 0, 1

local function template(item: RaidLedger.Item, db: Merchant.Db): any
	return db.profile.items.templates[item.templateId]
end

-- Wear -------------------------------------------------------------------------------------------

-- Use an item up a little, in a raid. Items without durability never wear. Changes the item.
function Upgrade.wear(item: RaidLedger.Item, points: number, db: Merchant.Db)
	local most = template(item, db).durability
	if most > 0 and points > 0 then
		item.wear = math.min(most, (item.wear or 0) + math.ceil(points))
	end
end

-- From 1 (as new) to 0 (worn out).
function Upgrade.condition(item: RaidLedger.Item, db: Merchant.Db): number
	local most = template(item, db).durability
	return if most > 0 then 1 - (item.wear or 0) / most else 1
end

-- The smith ----------------------------------------------------------------------------------------

local function count(set: { [string]: any }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local function share(value: number, part: number): number
	return math.max(1, math.ceil(value * part - 1e-9))
end

-- Everything the smith can do for an item, with costs.
function Upgrade.options(item: RaidLedger.Item, db: Merchant.Db): { Option }
	local out: { Option } = {}
	local t = template(item, db)
	local value = Merchant.value(item.templateId, item.rarity, db)
	if item.wear ~= nil then
		table.insert(out, { kind = "repair", cost = math.max(1, Merchant.repairCost(item, db)) })
	end
	if not Affixes.isGear(t) then
		return out
	end
	if item.rarity == WORN then
		local gain = Merchant.value(item.templateId, COMMON, db) - value
		table.insert(out, { kind = "refit", cost = share(gain, db.rules.refit_share) })
	end
	local have = item.affixes or {}
	if count(have) < Affixes.most(t, item.rarity, db.affixes) and #Affixes.pool(t, have, db.affixes) > 0 then
		table.insert(out, { kind = "add", cost = share(value, db.rules.add_affix_share) })
	end
	for _, a in db.affixes.list do
		local now = have[a.id]
		if now ~= nil and now < a.max then
			local step = math.max(1, math.ceil((a.max - a.min) / db.rules.improve_steps))
			table.insert(out, {
				kind = "improve",
				cost = share(value, db.rules.improve_share),
				affix = a.id,
				from = now,
				to = math.min(a.max, now + step),
			})
		end
	end
	return out
end

-- Have the smith do one of the options. "add" rolls a random affix, so it needs an rng (Core/Rng) that
-- the player can't predict.
function Upgrade.apply(
	profile: Profile.Profile,
	uid: string,
	kind: string,
	affix: string?,
	db: Merchant.Db,
	rng: any
): (Profile.Profile?, string?)
	local item = profile.items[uid]
	if item == nil then
		return nil, "not_owned"
	end
	local option: Option? = nil
	for _, o in Upgrade.options(item, db) do
		if o.kind == kind and o.affix == affix then
			option = o
		end
	end
	if option == nil then
		return nil, "not_possible"
	end
	local new = table.clone(item)
	new.affixes = if item.affixes then table.clone(item.affixes) else nil
	if kind == "repair" then
		new.wear = nil
	elseif kind == "refit" then
		new.rarity = COMMON
	elseif kind == "add" then
		local have = new.affixes or {}
		Affixes.addOne(rng, template(item, db), item.rarity, have, db.affixes)
		new.affixes = have
	else
		(new.affixes :: any)[option.affix] = option.to
	end
	-- The options never leave the budget; this makes sure of it.
	local why = Affixes.check(template(new, db), new.rarity, new.affixes, db.affixes)
	if why then
		return nil, why
	end
	return Profile.trade(profile, db.profile, { gold = -option.cost, change = { new } })
end

return Upgrade
