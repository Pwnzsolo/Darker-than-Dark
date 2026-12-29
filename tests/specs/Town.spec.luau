local Contracts = require("../../src/shared/Core/Contracts")
local Affixes = require("../../src/shared/Core/Affixes")
local Crafting = require("../../src/shared/Core/Crafting")
local Inventory = require("../../src/shared/Core/Inventory")
local Merchant = require("../../src/shared/Core/Merchant")
local Profile = require("../../src/shared/Core/Profile")
local Rng = require("../../src/shared/Core/Rng")
local Upgrade = require("../../src/shared/Core/Upgrade")

local templates: any = require("../../src/shared/Data/Generated/Items/ItemTemplates")
local rarities: any = require("../../src/shared/Data/Generated/Items/Rarities")
local pdb = Profile.db(
	Inventory.db(
		templates,
		require("../../src/shared/Data/Generated/Items/Bags") :: any,
		require("../../src/shared/Data/Generated/Items/CarryRules") :: any
	),
	require("../../src/shared/Data/Generated/Profile/Rules") :: any,
	require("../../src/shared/Data/Generated/Classes/Classes") :: any,
	rarities
)
local adb = Affixes.db(require("../../src/shared/Data/Generated/Items/Affixes") :: any, rarities)
local db = Merchant.db(
	pdb,
	adb,
	templates,
	require("../../src/shared/Data/Generated/Loot/Families") :: any,
	require("../../src/shared/Data/Generated/Town/Merchants") :: any,
	require("../../src/shared/Data/Generated/Town/Stock") :: any,
	require("../../src/shared/Data/Generated/Town/TownRules") :: any,
	Contracts.db(
		require("../../src/shared/Data/Generated/Town/Contracts") :: any,
		require("../../src/shared/Data/Generated/Town/Guilds") :: any,
		require("../../src/shared/Data/Generated/Town/GuildRanks") :: any,
		require("../../src/shared/Data/Generated/Town/Quests") :: any
	)
)
local cdb = Crafting.db(pdb, require("../../src/shared/Data/Generated/Town/Recipes") :: any)
local T0 = 1000 * db.rules.restock_s

local made = 0
local function uid(): string
	made += 1
	return "n" .. made
end

local function player(gold: number, ...: any): any
	local give = {}
	for _, item in { ... } do
		table.insert(
			give,
			{ templateId = item[1], quantity = item[2], rarity = item[3] or 1, affixes = item[4] }
		)
	end
	return assert(Profile.trade(Profile.new(1, pdb), pdb, { gold = gold, give = give }, uid))
end

local function find(p: any, templateId: string): any
	for _, item in p.items do
		if item.templateId == templateId then
			return item
		end
	end
	return nil
end

local function valid(p: any)
	local ok, why = Profile.validate(p, pdb)
	assert(ok, why)
end

-- Gold plus what everything would sell for at the best merchant, without rounding.
local function wealth(p: any): number
	local total = p.gold
	for _, item in p.items do
		local family = pdb.items.templates[item.templateId].family
		local cut = if family == "currency" then 1 else db.bestCut[family]
		total += Merchant.value(item.templateId, item.rarity, db) * item.quantity * cut
	end
	return total
end

return function(T)
	T.test("trade: all or nothing, and the original is left alone", function()
		local p = player(100, { "use_bandage", 5 })
		local b = find(p, "use_bandage")
		local function why(trade: any): string?
			return (select(2, Profile.trade(p, pdb, trade, uid)))
		end
		T.eq(why({ gold = -101 }), "not_enough_gold")
		T.eq(why({ gold = 0.5 }), "bad_gold")
		T.eq(why({ gold = 1, take = { [b.uid] = 6 } }), "bad_quantity")
		T.eq(why({ gold = 1, take = { [b.uid] = -1 } }), "bad_quantity")
		T.eq(why({ gold = 1, take = { nope = 1 } }), "not_owned")
		T.eq(why({ gold = 0, give = { { templateId = "nope", rarity = 1, quantity = 1 } } }), "bad_item")
		T.eq(
			why({
				gold = 0,
				change = { { uid = b.uid, templateId = "use_bandage", rarity = 1, quantity = 9 } },
			}),
			"bad_change"
		)
		T.eq(p.gold, 100)
		T.eq(b.quantity, 5)
		p.activeRaid = "r"
		T.eq(why({ gold = 1 }), "in_raid")
	end)

	T.test("trade: new units top up stacks first; a full stash refuses", function()
		local p = player(0, { "use_bandage", 3 })
		local q: any = Profile.trade(p, pdb, {
			gold = 0,
			give = { { templateId = "use_bandage", rarity = 1, quantity = 9 } },
		}, uid)
		T.eq(find(p, "use_bandage").quantity, 3)
		local sizes = {}
		for _, item in q.items do
			table.insert(sizes, item.quantity)
		end
		table.sort(sizes)
		T.eq(table.concat(sizes, ","), "2,5,5")
		local cells = pdb.p.stash_w * pdb.p.stash_h
		local full = player(0, { "jwl_signet", cells })
		T.eq(#full.overflow, 0)
		T.eq(
			select(
				2,
				Profile.trade(full, pdb, {
					gold = 0,
					give = { { templateId = "jwl_signet", rarity = 1, quantity = 1 } },
				}, uid)
			),
			"no_space"
		)
	end)

	T.test("merchant: prices", function()
		T.eq(Merchant.buyPrice("provisioner", "use_healing_draught", 1, db), 38) -- 30 x 1.25, rounded up
		local p = player(0, { "wpn_arming_sword", 1, 3 }, { "val_candlestick", 1 }, { "val_gold_coins", 30 })
		T.eq(Merchant.sellPrice("outfitter", find(p, "wpn_arming_sword"), 1, db), 96) -- 40 x 6 x 0.4
		T.eq(Merchant.sellPrice("curios", find(p, "val_candlestick"), 1, db), 21) -- 35 x 0.6
		T.eq(Merchant.sellPrice("provisioner", find(p, "val_candlestick"), 1, db), nil)
		T.eq(Merchant.sellPrice("curios", find(p, "val_gold_coins"), 30, db), 30, "coins are gold")
	end)

	T.test("merchant: stock is the same every time until it changes, and differs by player", function()
		local none = Merchant.nothingBought()
		local function text(user: number, now: number): string
			local out = {}
			for _, o in Merchant.offers("outfitter", user, none, now, db) do
				table.insert(out, `{o.templateId}/{o.rarity}/{o.quantity}/{next(o.affixes or {})}`)
			end
			return table.concat(out, " ")
		end
		T.eq(text(1, T0), text(1, T0 + db.rules.restock_s - 1))
		T.ok(text(1, T0) ~= text(1, T0 + db.rules.restock_s))
		T.ok(text(1, T0) ~= text(2, T0))
		T.eq(Merchant.restockIn(T0 + 100, db), db.rules.restock_s - 100)
		for user = 1, 300 do
			for _, m in db.merchants do
				local offers = Merchant.offers(m.id, user, none, T0, db)
				T.ok(#offers > 0)
				for _, o in offers do
					local t = pdb.items.templates[o.templateId]
					T.eq(Affixes.check(t, o.rarity, o.affixes, adb), nil)
					T.ok(o.rarity <= 2 and o.quantity > 0)
				end
			end
		end
	end)

	T.test("merchant: buying takes gold and stock", function()
		local p, bought = player(1000), Merchant.nothingBought()
		local period = Merchant.period(T0, db)
		local offer = Merchant.offers("provisioner", 1, bought, T0, db)[1]
		T.eq(offer.templateId, "use_bandage")
		local q: any, b2: any = Merchant.buy(p, bought, "provisioner", period, 1, offer.quantity, T0, db, uid)
		valid(q)
		T.eq(q.gold, 1000 - offer.price * offer.quantity)
		T.eq(Merchant.offers("provisioner", 1, b2, T0, db)[1].quantity, 0)
		local function why(
			profile: any,
			bb: any,
			merchant: string,
			per: number,
			i: number,
			n: number,
			now: number
		): any
			return (select(3, Merchant.buy(profile, bb, merchant, per, i, n, now, db, uid)))
		end
		T.eq(why(q, b2, "provisioner", period, 1, 1, T0), "sold_out")
		T.eq(why(p, bought, "provisioner", period, 1, 1, T0 + db.rules.restock_s), "restocked")
		T.eq(why(player(1), bought, "provisioner", period, 1, 1, T0), "not_enough_gold")
		T.eq(why(p, bought, "provisioner", period, 1, 0.5, T0), "bad_quantity")
		T.eq(why(p, bought, "provisioner", period, 1, 0 / 0, T0), "bad_quantity")
		T.eq(why(p, bought, "provisioner", period, 99, 1, T0), "unknown_offer")
		T.eq(why(p, bought, "baker", period, 1, 1, T0), "unknown_merchant")
		local later = T0 + db.rules.restock_s
		T.ok(Merchant.offers("provisioner", 1, b2, later, db)[1].quantity > 0, "new stock")
	end)

	T.test("merchant: selling, part of a stack, and coins", function()
		local p = player(0, { "use_healing_draught", 3 }, { "val_gold_coins", 120 }, { "use_arrows", 1 })
		local d = find(p, "use_healing_draught")
		local q: any = Merchant.sell(p, "provisioner", d.uid, 2, db)
		T.eq(q.gold, 24)
		T.eq(q.items[d.uid].quantity, 1)
		T.eq(select(2, Merchant.sell(p, "outfitter", d.uid, 1, db)), "not_interested")
		T.eq(select(2, Merchant.sell(p, "provisioner", d.uid, 4, db)), "bad_quantity")
		T.eq(select(2, Merchant.sell(p, "provisioner", find(p, "use_arrows").uid, 1, db)), "worthless")
		q = Merchant.bankCoins(p, db)
		T.eq(q.gold, 120)
		T.eq(find(q, "val_gold_coins"), nil)
		valid(q)
	end)

	T.test("crafting: uses materials and gold, or tells what is missing", function()
		local p = player(100, { "mat_herbs", 12 }, { "mat_vial", 2 })
		local r = cdb.byId.craft_healing_draught
		T.eq(Crafting.most(p, r), 2)
		local q: any = Crafting.craft(p, r.id, 2, cdb, uid)
		valid(q)
		T.eq(find(q, "use_healing_draught").quantity, 2)
		T.eq(Crafting.owned(q).mat_herbs, 6)
		T.eq(Crafting.owned(q).mat_vial, nil)
		T.eq(q.gold, 84)
		T.eq(select(2, Crafting.craft(p, r.id, 3, cdb, uid)), "missing_materials")
		T.eq(Crafting.missing(p, r, 3).mat_vial, 1)
		T.eq(
			select(2, Crafting.craft(player(3, { "mat_herbs", 9 }, { "mat_vial", 2 }), r.id, 1, cdb, uid)),
			"not_enough_gold"
		)
		T.eq(select(2, Crafting.craft(p, "craft_moon", 1, cdb, uid)), "unknown_recipe")
		T.eq(select(2, Crafting.craft(p, r.id, -1, cdb, uid)), "bad_quantity")
	end)

	T.test("affixes: 20,000 rolls stay within the budget and pools", function()
		local rng = Rng.new(5)
		local gear = {}
		for _, t in templates do
			if Affixes.isGear(t) then
				table.insert(gear, t)
			end
		end
		for _ = 1, 20000 do
			local t, rarity = gear[rng:int(1, #gear)], rng:int(0, 5)
			local set, n = Affixes.roll(rng, t, rarity, adb), 0
			for _ in set or {} do
				n += 1
			end
			assert(Affixes.check(t, rarity, set, adb) == nil)
			assert(n >= math.min(rarities[rarity + 1].affixes_min, 3), `{t.id} {rarity}: {n}`)
		end
		local sword = pdb.items.templates.wpn_arming_sword
		T.eq(Affixes.check(sword, 2, { afx_might = 2, afx_max_health = 5 }, adb), "over_budget")
		T.eq(Affixes.check(sword, 3, { afx_might = 2, afx_agility = 2 }, adb), "exclusive")
		T.eq(Affixes.check(sword, 2, { afx_might = 4 }, adb), "bad_roll")
		T.eq(Affixes.check(sword, 2, { afx_backstab = 8 }, adb), "wrong_affix")
		T.eq(Affixes.check(pdb.items.templates.bag_pack, 1, { afx_carry = 3 }, adb), "wrong_affix")
	end)

	T.test("smith: repair", function()
		local p = player(1000, { "wpn_arming_sword", 1 })
		local sword = find(p, "wpn_arming_sword")
		T.eq(#Upgrade.options(sword, db), 0)
		T.eq(select(2, Upgrade.apply(p, sword.uid, "repair", nil, db, Rng.new(1))), "not_possible")
		Upgrade.wear(sword, 60, db)
		T.eq(Upgrade.condition(sword, db), 0.5)
		T.eq(Merchant.sellPrice("outfitter", sword, 1, db), 11) -- 16 less a repair of 5
		local q: any = Upgrade.apply(p, sword.uid, "repair", nil, db, Rng.new(1))
		T.eq(q.gold, 995)
		T.eq(q.items[sword.uid].wear, nil)
		Upgrade.wear(sword, 999, db)
		T.eq(Upgrade.condition(sword, db), 0)
		valid(p)
		sword.wear = 121
		T.eq((Profile.validate(p, pdb)), false)
	end)

	T.test("smith: wear from a raid is saved", function()
		local p = player(0, { "wpn_arming_sword", 1 })
		local id = find(p, "wpn_arming_sword").uid
		p.activeRaid, p.items[id].raid = "r", "r"
		local before = Profile.snapshot(p)
		local after = Profile.snapshot(p)
		Upgrade.wear(after.items[id], 7, db)
		after.items[id].raid, after.activeRaid = nil, nil
		local q: any = Profile.applyRaidResult(p, Profile.raidResult("r", before, after), pdb)
		T.eq(q.items[id].wear, 7)
	end)

	T.test("smith: Worn becomes Common, and no further", function()
		local p = player(1000, { "wpn_arming_sword", 1, 0 })
		local id = find(p, "wpn_arming_sword").uid
		local q: any = Upgrade.apply(p, id, "refit", nil, db, Rng.new(1))
		T.eq(q.items[id].rarity, 1)
		T.eq(q.gold, 980)
		T.eq(#Upgrade.options(q.items[id], db), 0)
	end)

	T.test("smith: fully upgraded gear is within what can be found", function()
		local rng = Rng.new(3)
		for _, t in templates do
			if Affixes.isGear(t) then
				for rarity = 0, 5 do
					local p = player(1e8, { t.id, 1, rarity })
					local id = find(p, t.id).uid
					for step = 1, 200 do
						local options = Upgrade.options(p.items[id], db)
						if #options == 0 then
							break
						end
						assert(step < 200, "never finishes")
						local o = options[rng:int(1, #options)]
						local q: any, why = Upgrade.apply(p, id, o.kind, o.affix, db, rng)
						assert(q, why)
						assert(q.gold == p.gold - o.cost and o.cost > 0)
						p = q
					end
					local item = p.items[id]
					assert(item.rarity == math.max(1, rarity))
					assert(Affixes.check(t, item.rarity, item.affixes, adb) == nil)
				end
			end
		end
	end)

	T.test("town: 4,000 random actions never make wealth out of nothing", function()
		local rng = Rng.new(99)
		local done: { [string]: number } = {}
		for round = 1, 40 do
			local p = player(
				rng:int(50, 3000),
				{ "mat_herbs", 8 },
				{ "mat_iron", 3 },
				{ "wpn_dirk", 1, 0 },
				{ "arm_barbute", 1, 3 }
			)
			local bought, now = Merchant.nothingBought(), T0 + round * 7
			for _ = 1, 100 do
				now += rng:int(1, 200)
				local before = wealth(p)
				local uids = {}
				for id in p.items do
					table.insert(uids, id)
				end
				table.sort(uids)
				local id = uids[rng:int(1, math.max(1, #uids))]
				local m = db.merchants[rng:int(1, 3)].id
				local roll = rng:int(1, 5)
				local q: any, b2: any, kind = nil, nil, "none"
				if roll <= 2 then
					kind = "buy"
					q, b2 = Merchant.buy(
						p,
						bought,
						m,
						Merchant.period(now, db),
						rng:int(1, 14),
						rng:int(1, 4),
						now,
						db,
						uid
					)
					bought = b2 or bought
				elseif roll == 3 and id then
					kind = "sell"
					q = Merchant.sell(p, m, id, rng:int(1, p.items[id].quantity), db)
				elseif roll == 4 then
					kind = "craft"
					q = Crafting.craft(p, cdb.list[rng:int(1, #cdb.list)].id, rng:int(1, 2), cdb, uid)
				elseif id then
					kind = "smith"
					Upgrade.wear(p.items[id], rng:int(0, 5), db)
					local options = Upgrade.options(p.items[id], db)
					local o = options[rng:int(1, math.max(1, #options))]
					if o then
						q = Upgrade.apply(p, id, o.kind, o.affix, db, rng)
					end
				end
				if q then
					valid(q)
					assert(wealth(q) <= before + 1e-6, `{kind} made {wealth(q) - before}`)
					done[kind] = (done[kind] or 0) + 1
					p = q
				end
			end
		end
		for _, kind in { "buy", "sell", "craft", "smith" } do
			T.ok((done[kind] or 0) > 50, `{kind}: {done[kind]}`)
		end
	end)
end
