local Contracts = require("../../src/shared/Core/Contracts")
local Affixes = require("../../src/shared/Core/Affixes")
local Belt = require("../../src/shared/Core/Belt")
local Carry = require("../../src/shared/Core/Carry")
local Abilities = require("../../src/shared/Core/Abilities")
local Combat = require("../../src/shared/Core/Combat")
local Hub = require("../../src/shared/Core/HubModel")
local Inventory = require("../../src/shared/Core/Inventory")
local Merchant = require("../../src/shared/Core/Merchant")
local Profile = require("../../src/shared/Core/Profile")
local Progression = require("../../src/shared/Core/Progression")
local G = "../../src/shared/Data/Generated/"
local classRows: any = require(G .. "Classes/Classes")
local rarityRows: any = require(G .. "Items/Rarities")
local affixRows: any = require(G .. "Items/Affixes")
local templates: any = require(G .. "Items/ItemTemplates")
local items = Inventory.db(
	templates,
	require(G .. "Items/Bags") :: any,
	require(G .. "Items/CarryRules") :: any,
	rarityRows,
	affixRows
)
local pdb = Profile.db(items, require(G .. "Profile/Rules") :: any, classRows, rarityRows)
local rules = Abilities.rules(
	require(G .. "Classes/Abilities") :: any,
	require(G .. "Classes/Effects") :: any,
	require(G .. "Classes/Talents") :: any,
	require(G .. "Classes/TalentEffects") :: any,
	require(G .. "Classes/ClassRules") :: any,
	Combat.rules(require(G .. "Combat/CombatRules") :: any, require(G .. "Combat/Attacks") :: any)
)
local db: any = Hub.db(
	pdb,
	Progression.db(
		require(G .. "Classes/XpRules") :: any,
		require(G .. "Classes/XpCurve") :: any,
		classRows,
		require(G .. "Enemies/Enemies") :: any,
		rules
	),
	classRows,
	rarityRows,
	affixRows,
	require(G .. "Town/TownRules") :: any
)
local shop = Merchant.db(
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
)
local KIT = {
	{ slot = "chest", template = "arm_gambeson" },
	{ slot = "primary", template = "wpn_arming_sword" },
	{ template = "use_bandage", quantity = 3 },
}

local made = 0
local function uid(): string
	made += 1
	return "c" .. made
end

local function item(templateId: string, quantity: number?, rarity: number?): any
	return { uid = uid(), templateId = templateId, rarity = rarity or 1, quantity = quantity or 1 }
end

-- A warrior with these things at home; `give` is a list of { template, quantity, rarity }.
local function owning(userId: number, ...: any): any
	local hub = Carry.new(userId, "warrior", db)
	local give = {}
	for _, g in { ... } do
		table.insert(give, { templateId = g[1], quantity = g[2] or 1, rarity = g[3] or 1 })
	end
	return Hub.withProfile(hub, assert(Profile.trade(hub.profile, pdb, { gold = 0, give = give }, uid)), db)
end

local function find(hub: any, templateId: string): any
	for _, it in hub.profile.items do
		if it.templateId == templateId then
			return it
		end
	end
	return nil
end

local function wear(hub: any, templateId: string): any
	return assert(Hub.equip(hub, find(hub, templateId).uid, nil, db))
end

local function valid(T: any, hub: any)
	T.eq(select(2, Profile.validate(Hub.save(hub), pdb)), nil)
end

return function(T)
	T.test("carry: a newcomer is lent the kit and owns it only after carrying it out", function()
		local hub: any, inv: any = Carry.enter(Carry.new(1, "warrior", db), "r1", KIT, db, uid)
		T.eq(inv.equipped.primary.templateId, "wpn_arming_sword")
		T.eq(inv.belt[1].quantity, 3)
		T.eq(next(hub.profile.items), nil)
		local dead: any = Carry.leave(hub, nil, db, shop)
		T.eq(next(dead.profile.items), nil)
		T.eq(dead.profile.activeRaid, nil)
		local home: any = Carry.leave(hub, inv, db, shop)
		T.eq(home.loadouts.warrior.equipped.primary, inv.equipped.primary.uid)
		T.eq(home.loadouts.warrior.belt["1"], inv.belt[1].uid)
		T.eq(find(home, "wpn_arming_sword").rarity, 0)
		T.eq(Carry.needsKit(home), false)
		valid(T, home)
	end)

	T.test("carry: own gear goes in, the rest of the stash stays home", function()
		local hub = owning(1, { "wpn_longsword" }, { "arm_hauberk" }, { "use_bandage", 5 })
		hub = wear(hub, "wpn_longsword")
		local inside: any, inv: any = Carry.enter(hub, "r1", KIT, db, uid)
		T.eq(inv.equipped.primary.templateId, "wpn_longsword")
		T.eq(inv.equipped.chest, nil, "no kit for someone with a weapon")
		T.eq(select(3, Carry.enter(inside, "r2", KIT, db, uid)), "already_in_raid")
		local dead: any = Carry.leave(inside, nil, db, shop)
		T.eq(find(dead, "wpn_longsword"), nil)
		T.ok(find(dead, "arm_hauberk"), "left at home, so safe")
		T.eq(find(dead, "use_bandage").quantity, 5)
		T.eq(select(3, Carry.leave(dead, nil, db, shop)), "not_in_raid")
		valid(T, dead)
	end)

	T.test("carry: loot, wear, used potions and coins come home", function()
		local hub = owning(1, { "wpn_longsword" }, { "use_bandage", 3 })
		hub = wear(hub, "wpn_longsword")
		hub = assert(Hub.toBelt(hub, find(hub, "use_bandage").uid, 2, uid(), db))
		local inside: any, inv: any = Carry.enter(hub, "r1", KIT, db, uid)
		inv.equipped.primary.wear = 7
		T.eq(find(inside, "wpn_longsword").wear, nil, "the raid plays with copies")
		Belt.use(inv, 2)
		T.ok(Inventory.addToBag(inv, item("val_gold_coins", 40)))
		T.ok(Inventory.addToBag(inv, item("arm_barbute", 1, 3)))
		local home: any, gold = Carry.leave(inside, inv, db, shop)
		T.eq(gold, 40)
		T.eq(home.profile.gold, 40)
		T.eq(find(home, "val_gold_coins"), nil)
		T.eq(find(home, "wpn_longsword").wear, 7)
		T.eq(find(home, "use_bandage").quantity, 2)
		T.eq(find(home, "arm_barbute").rarity, 3)
		valid(T, home)
		Belt.use(inv, 2)
		Belt.use(inv, 2)
		T.eq(find(Carry.leave(inside, inv, db, shop), "use_bandage"), nil, "the last one was used up")
	end)

	T.test(
		"carry: a hoard bigger than a stack comes home whole, and one bad item doesn't cost the rest",
		function()
			local hub = wear(owning(1, { "wpn_longsword" }), "wpn_longsword")
			local inside: any, inv: any = Carry.enter(hub, "r1", KIT, db, uid)
			T.ok(Inventory.addToBag(inv, item("val_gold_coins", 140)))
			T.ok(Inventory.addToBag(inv, item("arm_barbute", 1, 3)))
			local broken = item("arm_hauberk")
			T.ok(Inventory.addToBag(inv, broken))
			broken.rarity = 99
			local home: any, gold, why, faults = Carry.leave(inside, inv, db, shop)
			T.eq(why, nil)
			T.eq(gold, 140)
			T.eq(#faults, 1)
			T.ok(find(home, "arm_barbute"))
			T.ok(find(home, "wpn_longsword"))
			T.eq(find(home, "arm_hauberk"), nil)
			valid(T, home)
		end
	)

	T.test("carry: a looted sword belongs to one player only, in either order", function()
		for _, victimFirst in { true, false } do
			local a: any, invA: any =
				Carry.enter(wear(owning(1, { "wpn_longsword" }), "wpn_longsword"), "r1", KIT, db, uid)
			local b: any, invB: any = Carry.enter(Carry.new(2, "warrior", db), "r1", KIT, db, uid)
			local body = Inventory.toBody(invA)
			local sword = body.items[1]
			T.ok(Inventory.lootFrom(invB, body, sword.uid))
			local homeA, homeB
			if victimFirst then
				homeA = Carry.leave(a, nil, db, shop)
				homeB = Carry.leave(b, invB, db, shop)
			else
				homeB = Carry.leave(b, invB, db, shop)
				homeA = Carry.leave(a, invA, db, shop)
			end
			T.eq(find(homeA, "wpn_longsword"), nil)
			T.eq(find(homeB, "wpn_longsword").uid, sword.uid)
			valid(T, homeA)
			valid(T, homeB)
		end
	end)

	T.test(
		"carry: brought back from the dead, they keep only what they or a teammate pick up again",
		function()
			for _, who in { "self", "mate", "nobody" } do
				local a: any, invA: any =
					Carry.enter(wear(owning(1, { "wpn_longsword" }), "wpn_longsword"), "r1", KIT, db, uid)
				local b: any, invB: any = Carry.enter(Carry.new(2, "warrior", db), "r1", KIT, db, uid)
				local body = Inventory.toBody(invA)
				local sword = body.items[1]
				local back = Inventory.new(items, pdb.classes.warrior) -- they stand up with empty hands
				if who == "self" then
					T.ok(Inventory.lootFrom(back, body, sword.uid))
				elseif who == "mate" then
					T.ok(Inventory.lootFrom(invB, body, sword.uid))
				end
				local homeA: any = Carry.leave(a, back, db, shop)
				local homeB: any = Carry.leave(b, invB, db, shop)
				T.eq(find(homeA, "wpn_longsword") ~= nil, who == "self")
				T.eq(find(homeB, "wpn_longsword") ~= nil, who == "mate")
				valid(T, homeA)
				valid(T, homeB)
			end
		end
	)

	T.test("carry: what doesn't fit in the stash waits in the overflow, nothing is lost", function()
		local hub = Carry.new(1, "warrior", db)
		local full = {}
		for _ = 1, pdb.p.stash_w * pdb.p.stash_h do
			table.insert(full, { templateId = "jwl_signet", rarity = 1, quantity = 1 })
		end
		hub =
			Hub.withProfile(hub, assert(Profile.trade(hub.profile, pdb, { gold = 0, give = full }, uid)), db)
		local inside: any, inv: any = Carry.enter(hub, "r1", KIT, db, uid)
		local home: any = Carry.leave(inside, inv, db, shop)
		T.eq(#home.profile.overflow, 3)
		T.eq(Profile.canQueue(home.profile), false)
		valid(T, home)
	end)

	T.test("carry: in the beginners' dungeon nothing of your own is at risk", function()
		local hub = wear(owning(1, { "wpn_longsword" }, { "use_bandage", 5 }), "wpn_longsword")
		local inside: any, inv: any = Carry.enter(hub, "r1", KIT, db, uid, true)
		T.eq(inv.equipped.primary.templateId, "wpn_arming_sword", "lent, whatever they own")
		T.eq(inv.equipped.primary.rarity, 1)
		T.eq(find(inside, "wpn_longsword").raid, nil, "stays at home")
		local dead: any = Carry.leave(inside, nil, db, shop, true)
		T.eq(dead.loadouts.warrior.equipped.primary, find(dead, "wpn_longsword").uid, "still worn")
		valid(T, dead)

		-- found things come home, lent ones don't, and they never share a stack
		T.ok(Inventory.addToBag(inv, item("use_bandage", 2)))
		T.eq(Belt.fromBag(inv, inv.bag.placed[next(inv.bag.placed)].item.uid, 1, uid()), false)
		T.ok(Belt.toBag(inv, 1))
		T.eq(#Inventory.bagItems(inv), 2)
		local cap = item("arm_leather_cap", 1, 2)
		Inventory.equip(inv, cap, "head")
		T.ok(Inventory.addToBag(inv, item("val_gold_coins", 12)))
		local home: any, gold = Carry.leave(inside, inv, db, shop, true)
		T.eq(gold, 12)
		T.eq(find(home, "wpn_arming_sword"), nil)
		T.eq(find(home, "arm_gambeson"), nil)
		T.eq(home.loadouts.warrior.equipped.primary, find(home, "wpn_longsword").uid)
		T.eq(home.loadouts.warrior.equipped.head, cap.uid, "an empty place at home is filled")
		local bandages = 0
		for _, it in home.profile.items do
			T.eq(it.lent, nil)
			bandages += if it.templateId == "use_bandage" then it.quantity else 0
		end
		T.eq(bandages, 7)
		valid(T, home)
	end)

	T.test("gear: rarity, affixes and wear change what an item does", function()
		local sword = item("wpn_arming_sword")
		T.eq((Inventory.power(items, sword)), 18)
		sword.affixes = { afx_phys_dmg = 4 }
		T.eq((Inventory.power(items, sword)), 22)
		sword.wear = items.templates.wpn_arming_sword.durability
		T.eq((Inventory.power(items, sword)), 11, "worn out")
		T.ok(Inventory.power(items, item("wpn_arming_sword", 1, 0)) < 18, "Worn rarity is weaker")
		local inv = Inventory.new(items, pdb.classes.warrior)
		local chest = item("arm_gambeson", 1, 2)
		chest.affixes = { afx_max_health = 8, afx_armor = 3 }
		Inventory.equip(inv, chest, "chest")
		local s = Inventory.stats(inv)
		T.eq(s.maxHealth, 8)
		T.eq(s.armorPhys, 12)
	end)
end
