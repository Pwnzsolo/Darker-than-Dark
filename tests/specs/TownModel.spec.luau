local Abilities = require("../../src/shared/Core/Abilities")
local Contracts = require("../../src/shared/Core/Contracts")
local Affixes = require("../../src/shared/Core/Affixes")
local Combat = require("../../src/shared/Core/Combat")
local Crafting = require("../../src/shared/Core/Crafting")
local Hub = require("../../src/shared/Core/HubModel")
local Inventory = require("../../src/shared/Core/Inventory")
local Merchant = require("../../src/shared/Core/Merchant")
local Party = require("../../src/shared/Core/Party")
local Profile = require("../../src/shared/Core/Profile")
local Progression = require("../../src/shared/Core/Progression")
local Rng = require("../../src/shared/Core/Rng")
local Town = require("../../src/shared/Core/TownModel")
local G = "../../src/shared/Data/Generated/"
local classRows: any = require(G .. "Classes/Classes")
local rarityRows: any = require(G .. "Items/Rarities")
local affixRows: any = require(G .. "Items/Affixes")
local templates: any = require(G .. "Items/ItemTemplates")
local pdb = Profile.db(
	Inventory.db(templates, require(G .. "Items/Bags") :: any, require(G .. "Items/CarryRules") :: any),
	require(G .. "Profile/Rules") :: any,
	classRows,
	rarityRows
)
local rules = Abilities.rules(
	require(G .. "Classes/Abilities") :: any,
	require(G .. "Classes/Effects") :: any,
	require(G .. "Classes/Talents") :: any,
	require(G .. "Classes/TalentEffects") :: any,
	require(G .. "Classes/ClassRules") :: any,
	Combat.rules(require(G .. "Combat/CombatRules") :: any, require(G .. "Combat/Attacks") :: any)
)
local progression = Progression.db(
	require(G .. "Classes/XpRules") :: any,
	require(G .. "Classes/XpCurve") :: any,
	classRows,
	require(G .. "Enemies/Enemies") :: any,
	rules
)
local db: any = {
	hub = Hub.db(pdb, progression, classRows, rarityRows, affixRows, require(G .. "Town/TownRules") :: any),
	merchant = Merchant.db(
		pdb,
		Affixes.db(affixRows, rarityRows),
		templates,
		require(G .. "Loot/Families") :: any,
		require(G .. "Town/Merchants") :: any,
		require(G .. "Town/Stock") :: any,
		require(G .. "Town/TownRules") :: any,
		Contracts.db(
			require(G .. "Town/Contracts") :: any,
			require(G .. "Town/Guilds") :: any,
			require(G .. "Town/GuildRanks") :: any,
			require(G .. "Town/Quests") :: any
		)
	),
	crafting = Crafting.db(pdb, require(G .. "Town/Recipes") :: any),
}
local NOW = 5000 * db.merchant.rules.restock_s + 60

local made = 0
local function uid(): string
	made += 1
	return "t" .. made
end

local function town(gold: number, ...: any): any
	local give = {}
	for _, i in { ... } do
		table.insert(give, { templateId = i[1], quantity = i[2], rarity = i[3] or 1, affixes = i[4] })
	end
	return Town.new(assert(Profile.trade(Profile.new(1, pdb), pdb, { gold = gold, give = give }, uid)))
end

local function find(t: any, templateId: string): any
	for _, item in t.profile.items do
		if item.templateId == templateId then
			return item
		end
	end
	return nil
end

return function(T)
	T.test("town model: a merchant window lists offers, prices and what sells", function()
		local t = town(
			40,
			{ "use_bandage", 5 },
			{ "wpn_dirk", 1 },
			{ "val_gold_coins", 30 },
			{ "use_arrows", 1 }
		)
		local v: any = Town.merchantView(t, "provisioner", NOW, nil, db)
		T.eq(v.name, "Oda Marrick")
		T.eq(v.gold, 40)
		T.eq(v.restockIn, db.merchant.rules.restock_s - 60)
		T.eq(v.coins, 30)
		T.eq(v.offers[1].name, "Bandage")
		T.eq(v.offers[1].most, math.min(v.offers[1].quantity, 40 // v.offers[1].price))
		T.eq(#v.sell, 1, "no dirk here, and one arrow is worth nothing")
		T.eq(v.sell[1].price, 12)
		T.eq(Town.merchantView(town(0), "provisioner", NOW, nil, db).offers[1].blocked, "not_enough_gold")
		T.eq(Town.merchantView(t, "baker", NOW, nil, db), nil)
	end)

	T.test("town model: things in use are marked, dearest first", function()
		local t = town(0, { "wpn_dirk", 1 }, { "arm_barbute", 1, 3 })
		local dirk = find(t, "wpn_dirk").uid
		local v: any = Town.merchantView(t, "outfitter", NOW, { [dirk] = true }, db)
		T.eq(v.sell[1].name, "Rare Barbute")
		T.eq(v.sell[1].inUse, false)
		T.eq(v.sell[2].inUse, true)
	end)

	T.test("town model: buying what the window shows, at the price it shows", function()
		local t = town(500)
		local v: any = Town.merchantView(t, "provisioner", NOW, nil, db)
		local o = v.offers[1]
		local function buy(from: any, n: number, expect: number, now: number): (any, any)
			return Town.buy(from, "provisioner", v.period, o.index, n, expect, now, db, uid)
		end
		local after = buy(t, 2, o.price * 2, NOW)
		T.eq(after.profile.gold, 500 - o.price * 2)
		T.eq(Town.merchantView(after, "provisioner", NOW, nil, db).offers[1].quantity, o.quantity - 2)
		T.eq(select(2, buy(t, 2, o.price, NOW)), "price_changed")
		T.eq(select(2, buy(t, 2, o.price * 2, NOW + db.merchant.rules.restock_s)), "restocked")
		local gone = buy(t, o.quantity, o.price * o.quantity, NOW)
		T.eq(Town.merchantView(gone, "provisioner", NOW, nil, db).offers[1].blocked, "sold_out")
	end)

	T.test("town model: trust opens shelves, and the rest of the stock stays the same", function()
		local t = town(5000)
		local function offers(): { any }
			return (Town.merchantView(t, "provisioner", NOW, nil, db) :: any).offers
		end
		local before = offers()
		local locked = 0
		for i, o in before do
			if o.rank then
				locked += 1
				T.eq(o.blocked, "not_trusted")
				local _, why =
					Town.buy(t, "provisioner", Merchant.period(NOW, db.merchant), i, 1, o.price, NOW, db, uid)
				T.eq(why, "not_trusted")
			end
		end
		T.eq(locked, 5)
		t.profile.contracts.rep.wickwardens = 40
		local after = offers()
		T.eq(#after, #before)
		local open: any
		for i, o in after do
			T.eq(o.templateId, before[i].templateId)
			T.eq(o.quantity, before[i].quantity)
			if before[i].rank and not o.rank then
				open = o
			end
		end
		T.ok(open, "rank 1 opened something")
		local p = Merchant.period(NOW, db.merchant)
		T.ok(Town.buy(t, "provisioner", p, open.index, 1, open.price, NOW, db, uid))
	end)

	T.test("town model: selling several things is all or nothing", function()
		local t = town(0, { "wpn_dirk", 1 }, { "arm_barbute", 1 }, { "use_bandage", 5 })
		local dirk, helm, rag =
			find(t, "wpn_dirk").uid, find(t, "arm_barbute").uid, find(t, "use_bandage").uid
		local chosen = { [dirk] = 1, [helm] = 1 }
		T.eq(Town.sellTotal(t, "outfitter", chosen, db), 12 + 18)
		T.eq(select(2, Town.sell(t, "outfitter", chosen, 31, db)), "price_changed")
		T.eq((Town.sell(t, "outfitter", chosen, 30, db) :: any).profile.gold, 30)
		T.eq(select(2, Town.sell(t, "outfitter", { [dirk] = 1, [rag] = 1 }, nil, db)), "not_interested")
		T.ok(t.profile.items[dirk], "nothing was sold")
		T.eq(select(2, Town.sell(t, "outfitter", {}, 0, db)), "nothing")
	end)

	T.test("town model: banking coins", function()
		local t: any = Town.bankCoins(town(5, { "val_gold_coins", 60 }), db)
		T.eq(t.profile.gold, 65)
		T.eq(Town.merchantView(t, "curios", NOW, nil, db).coins, 0)
	end)

	T.test("town model: recipes show what is there and what is missing", function()
		local t = town(100, { "mat_herbs", 7 }, { "mat_linen", 1 })
		local by = {}
		for _, row in Town.crafterView(t, db) do
			by[row.id] = row
		end
		local draught = by.craft_healing_draught
		T.eq(draught.name, "Healing Draught")
		T.eq(draught.blocked, "missing_materials")
		T.eq(draught.inputs[1].enough, true)
		T.eq(draught.inputs[2].name, "Glass Vial")
		T.eq(draught.inputs[2].have, 0)
		T.eq(select(2, Town.craft(t, "craft_healing_draught", 1, db, uid)), "missing_materials")
		t = town(3, { "mat_linen", 5 })
		local after: any = Town.craft(t, "craft_bandage", 1, db, uid)
		T.eq(find(after, "use_bandage").quantity, 2)
		for _, row in Town.crafterView(after, db) do
			if row.id == "craft_bandage" then
				T.eq(row.blocked, "not_enough_gold")
				T.eq(row.most, 0)
			end
		end
	end)

	T.test("town model: recipes not learned yet are left out", function()
		local t = town(100, { "mat_herbs", 5 }, { "mat_vial", 5 }, { "mat_linen", 5 })
		local function lists(id: string): boolean
			for _, row in Town.crafterView(t, db) do
				if row.id == id then
					return true
				end
			end
			return false
		end
		T.eq(lists("craft_bandage"), true)
		T.eq(lists("craft_antidote"), false)
		T.eq(select(2, Town.craft(t, "craft_antidote", 1, db, uid)), "not_learned")
		t.profile.contracts.rep.sextons = 120
		T.eq(lists("craft_antidote"), true)
		T.ok(Town.craft(t, "craft_antidote", 1, db, uid))
	end)

	T.test("town model: the smith lists work with labels and costs, most worn first", function()
		local t = town(
			100,
			{ "wpn_dirk", 1 },
			{ "wpn_arming_sword", 1, 2, { afx_might = 1 } },
			{ "arm_barbute", 1, 0 }
		)
		find(t, "wpn_arming_sword").wear = 60
		local list = Town.smithView(t, nil, db)
		T.eq(#list, 2, "a Common dirk as new needs nothing")
		T.eq(list[1].condition, 0.5)
		T.eq(list[1].options[1].label, "Repair")
		T.eq(list[1].options[2].label, "Improve of Might from 1 to 2")
		T.eq(list[2].options[1].label, "Refit to Common")
		local sword, improve = list[1].uid, list[1].options[2]
		local after: any = Town.smith(t, sword, "improve", "afx_might", improve.cost, db, Rng.new(1))
		T.eq(after.profile.items[sword].affixes.afx_might, 2)
		T.eq(select(2, Town.smith(t, sword, "improve", "afx_might", 1, db, Rng.new(1))), "price_changed")
		T.eq(select(2, Town.smith(t, sword, "refit", nil, 1, db, Rng.new(1))), "not_possible")
	end)

	T.test("town model: repair everything with one button", function()
		local t = town(100, { "wpn_dirk", 1 }, { "wpn_arming_sword", 1 }, { "arm_barbute", 1 })
		T.eq(select(2, Town.repairAll(t, 0, db)), "nothing")
		find(t, "wpn_arming_sword").wear = 120
		find(t, "arm_barbute").wear = 1
		local cost = Town.repairAllCost(t, db)
		T.eq(cost, 10 + 1)
		T.eq(select(2, Town.repairAll(t, 5, db)), "price_changed")
		local after: any = Town.repairAll(t, cost, db)
		T.eq(after.profile.gold, 89)
		T.eq(#Town.smithView(after, nil, db), 0)
		t.profile.gold = 10
		T.eq(select(2, Town.repairAll(t, cost, db)), "not_enough_gold")
	end)

	T.test("town model: the party board from each side", function()
		local s = Party.new(db.merchant.rules)
		Party.create(s, 1)
		Party.setOpen(s, 1, true)
		Party.invite(s, 1, 2, 0)
		local v = Town.partyView(s, 2, 1)
		T.eq(v.mine, nil)
		T.eq(#v.invites, 1)
		T.eq(#v.board, 1)
		T.eq(v.check, "none")
		Party.accept(s, 2, v.invites[1].id, 1)
		Party.startCheck(s, 1, 2)
		v = Town.partyView(s, 2, 12)
		T.eq(table.concat((v.mine :: any).members, ","), "1,2")
		T.eq(v.leading, false)
		T.eq(#v.board, 0, "not their own")
		T.eq(v.check, "waiting")
		T.eq(v.ready[1], true)
		T.eq(v.checkLeft, db.merchant.rules.ready_check_s - 10)
		table.insert((v.mine :: any).members, 99)
		T.eq(#(Party.get(s, 1) :: any).members, 2, "a view can't change the party")
	end)

	T.test("town model: every reason the rules give has a sentence", function()
		local fs = require("@lune/fs")
		local general = Town.explain(nil)
		-- reasons a normal player can't cause: broken data or a tampered client
		local internal = {
			unknown_merchant = true,
			unknown_offer = true,
			unknown_recipe = true,
			over_budget = true,
			exclusive = true,
			bad_roll = true,
			wrong_affix = true,
		}
		for _, name in { "Merchant", "Crafting", "Upgrade", "Party", "TownModel" } do
			local source = fs.readFile("src/shared/Core/" .. name .. ".luau")
			for line in string.gmatch(source, "[^\n]+") do
				local why = string.match(line, 'return nil, "([%l_]+)"')
					or string.match(line, 'return nil, nil, "([%l_]+)"')
					or (name == "Party" and string.match(line, '^%s+return "([%l_]+)"'))
				if why and not internal[why] and why ~= "none" and why ~= "ready" then
					T.ok(Town.explain(why) ~= general, `{name}: {why}`)
				end
			end
		end
	end)
end
