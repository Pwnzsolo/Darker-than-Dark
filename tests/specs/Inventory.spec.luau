local Inventory = require("../../src/shared/Core/Inventory")
local G = "../../src/shared/Data/Generated/"
local classes = require(G .. "Classes/Classes")
local db = Inventory.db(
	require(G .. "Items/ItemTemplates"),
	require(G .. "Items/Bags"),
	require(G .. "Items/CarryRules")
)

local function class(id: string): any
	for _, c in classes do
		if c.id == id then
			return c
		end
	end
	error(id)
end

local n = 0
local function item(templateId: string, qty: number?): any
	n += 1
	return { uid = "u" .. n, templateId = templateId, rarity = 1, quantity = qty or 1 }
end

return function(T)
	T.test("class and slot rules: Mage cannot wear plate, Warrior can; wrong slot refused", function()
		local mage = Inventory.new(db, class("mage"))
		T.eq((Inventory.equip(mage, item("arm_breastplate"), "chest")), false)
		local war = Inventory.new(db, class("warrior"))
		T.eq((Inventory.equip(war, item("arm_breastplate"), "chest")), true)
		local ok, err = Inventory.equip(war, item("arm_barbute"), "chest")
		T.eq(ok, false)
		T.eq(err, "wrong slot")
		T.eq((Inventory.equip(war, item("use_torch"), "utility2")), true)
	end)

	T.test("equipping into a filled slot hands back the previous item", function()
		local war = Inventory.new(db, class("warrior"))
		local first = item("wpn_arming_sword")
		Inventory.equip(war, first, "primary")
		local _, _, prev = Inventory.equip(war, item("wpn_arming_sword"), "primary")
		T.eq(prev, first)
	end)

	T.test("grid: items take their footprint, rotate to fit, and refuse overlaps", function()
		local inv = Inventory.new(db, class("warrior")) -- 4x2 pockets
		T.ok(Inventory.addToBag(inv, item("wpn_arming_sword")), "1x3 sword rotates into a 4x2 grid")
		T.eq(inv.bag.placed[("u" .. n)].rotated, true)
		T.eq((Inventory.placeInBag(inv, item("val_saints_bone"), 1, 1, false)), false, "cell taken")
		T.ok(Inventory.placeInBag(inv, item("val_saints_bone"), 4, 1, false))
		T.ok(Inventory.moveInBag(inv, "u" .. n, 4, 2, false), "move to a free cell")
		T.eq((Inventory.moveInBag(inv, "u" .. n, 5, 1, false)), false, "outside the grid")
	end)

	T.test("stacks merge up to stack_max before taking new cells", function()
		local inv = Inventory.new(db, class("ranger"))
		T.ok(Inventory.addToBag(inv, item("use_arrows", 20)))
		local extra = item("use_arrows", 15)
		T.ok(Inventory.addToBag(inv, extra))
		local total, stacks = 0, 0
		for _, it in Inventory.bagItems(inv) do
			total += it.quantity
			stacks += 1
		end
		T.eq(total, 35)
		T.eq(stacks, 2)
	end)

	T.test("a full bag rejects items and leaves the remainder with the caller", function()
		local inv = Inventory.new(db, class("warrior"))
		for _ = 1, 8 do
			T.ok(Inventory.addToBag(inv, item("val_saints_bone")))
		end
		T.eq(Inventory.addToBag(inv, item("val_saints_bone")), false)
	end)

	T.test("bags grow the grid; unequipping fails if contents don't fit in pockets", function()
		local inv = Inventory.new(db, class("warrior"))
		T.ok((Inventory.equip(inv, item("bag_pack"), "back")))
		T.eq(inv.bag.w * inv.bag.h, 36)
		for _ = 1, 10 do
			T.ok(Inventory.addToBag(inv, item("val_reliquary")) or true)
		end
		local count = #Inventory.bagItems(inv)
		T.ok(count >= 9, "pack holds 9 reliquaries (2x2)")
		local got, err = Inventory.unequip(inv, "back")
		T.eq(got, nil)
		T.ok(err ~= nil)
		T.eq(#Inventory.bagItems(inv), count, "nothing lost on a refused swap")
	end)

	T.test("equip from bag swaps the worn item into the bag", function()
		local inv = Inventory.new(db, class("warrior"))
		Inventory.equip(inv, item("bag_satchel"), "back")
		local old, new = item("wpn_arming_sword"), item("wpn_flanged_mace")
		Inventory.equip(inv, old, "primary")
		T.ok(Inventory.addToBag(inv, new))
		T.ok((Inventory.equipFromBag(inv, new.uid)))
		T.eq(inv.equipped.primary, new)
		T.ok(inv.bag.placed[old.uid] ~= nil, "old sword is in the bag")
		T.eq(inv.bag.placed[new.uid], nil)
	end)

	T.test("equip from bag picks a free slot, and refuses loot and other classes' gear", function()
		local inv = Inventory.new(db, class("warrior"))
		local a, b = item("jwl_iron_band"), item("jwl_signet")
		local coins, dirk = item("val_gold_coins", 5), item("wpn_dirk")
		for _, it in { a, b, coins, dirk } do
			T.ok(Inventory.addToBag(inv, it))
		end
		T.ok((Inventory.equipFromBag(inv, a.uid)))
		T.ok((Inventory.equipFromBag(inv, b.uid)))
		T.eq(inv.equipped.ring1, a)
		T.eq(inv.equipped.ring2, b)
		T.eq((Inventory.equipFromBag(inv, coins.uid)), false)
		T.eq((Inventory.equipFromBag(inv, dirk.uid)), false)
		T.eq((Inventory.equipFromBag(inv, "nope")), false)
		T.eq(#Inventory.bagItems(inv), 2, "refused items stay in the bag")
	end)

	T.test("a swap that does not fit changes nothing", function()
		local inv = Inventory.new(db, class("warrior")) -- 4x2 pockets
		local maul, sword = item("wpn_war_maul"), item("wpn_arming_sword")
		Inventory.equip(inv, maul, "primary")
		T.ok(Inventory.addToBag(inv, sword))
		T.ok(Inventory.addToBag(inv, item("val_saints_bone")))
		local at = table.clone(inv.bag.placed[sword.uid])
		T.eq((Inventory.equipFromBag(inv, sword.uid)), false, "2x4 maul needs the whole grid")
		T.eq(inv.equipped.primary, maul)
		T.eq(inv.bag.placed[sword.uid].x, at.x)
		T.eq(inv.bag.placed[sword.uid].y, at.y)
		T.eq(#Inventory.allItems(inv), 3)
	end)

	T.test("unequip to bag: chosen cell, first fit, and refusal without loss", function()
		local inv = Inventory.new(db, class("warrior")) -- 4x2 pockets
		local ring, cap, coif = item("jwl_iron_band"), item("arm_leather_cap"), item("arm_mail_coif")
		Inventory.equip(inv, ring, "ring1")
		Inventory.equip(inv, cap, "head")
		T.ok((Inventory.unequipToBag(inv, "ring1", 4, 2, false)))
		T.eq(inv.bag.placed[ring.uid].x, 4)
		T.ok((Inventory.unequipToBag(inv, "head")))
		Inventory.equip(inv, coif, "head")
		T.eq((Inventory.unequipToBag(inv, "head")), false, "no 2x2 space left")
		T.eq(inv.equipped.head, coif)
		T.eq((Inventory.unequipToBag(inv, "feet")), false, "empty slot")
		T.eq(#Inventory.allItems(inv), 3)
	end)

	T.test("changing to a bigger bag keeps the contents and stows the old bag", function()
		local inv = Inventory.new(db, class("warrior"))
		local satchel, pack = item("bag_satchel"), item("bag_pack")
		Inventory.equip(inv, satchel, "back")
		T.ok(Inventory.addToBag(inv, pack))
		T.ok(Inventory.addToBag(inv, item("arm_gambeson")))
		T.ok((Inventory.equipFromBag(inv, pack.uid)))
		T.eq(inv.bag.w * inv.bag.h, 36)
		T.ok(inv.bag.placed[satchel.uid] ~= nil)
		T.eq(#Inventory.allItems(inv), 3)
	end)

	T.test("stats: plate armour, weight slows you, never below the floor", function()
		local inv = Inventory.new(db, class("warrior"))
		for slot, id in
			{
				head = "arm_barbute",
				chest = "arm_breastplate",
				hands = "arm_gauntlets",
				legs = "arm_greaves",
				feet = "arm_sabatons",
			}
		do
			assert(Inventory.equip(inv, item(id), slot))
		end
		assert(Inventory.equip(inv, item("wpn_arming_sword"), "primary"))
		local s = Inventory.stats(inv)
		T.eq(s.armorPhys, 83)
		T.eq(s.plate, true)
		T.eq(s.weaponDamage, 18)
		T.ok(s.speed < 300 and s.speed >= 300 * 0.55, "plate slows the warrior: " .. s.speed)
		Inventory.equip(inv, item("bag_pack"), "back")
		for _ = 1, 30 do
			Inventory.addToBag(inv, item("val_gold_coins", 50))
		end
		local heavy = Inventory.stats(inv)
		T.ok(heavy.weightKg > s.weightKg)
		T.ok(heavy.speed >= 300 * 0.55 - 1e-9, "speed floor")
	end)

	T.test("rope climb limit: an over-30 kg pack is detectable from stats", function()
		local inv = Inventory.new(db, class("warrior"))
		Inventory.equip(inv, item("bag_pack"), "back")
		for _ = 1, 9 do
			Inventory.addToBag(inv, item("val_reliquary"))
		end
		Inventory.equip(inv, item("arm_breastplate"), "chest")
		Inventory.equip(inv, item("wpn_war_maul"), "primary")
		T.ok(Inventory.stats(inv).weightKg > 30)
	end)

	T.test("death and looting move items without creating or losing any", function()
		local victim = Inventory.new(db, class("warrior"))
		Inventory.equip(victim, item("arm_breastplate"), "chest")
		Inventory.addToBag(victim, item("val_candlestick"))
		Inventory.addToBag(victim, item("use_bandage", 3))
		local uids = {}
		for _, it in Inventory.allItems(victim) do
			uids[it.uid] = true
		end
		local body = Inventory.toBody(victim)
		T.eq(#Inventory.allItems(victim), 0)
		T.eq(#body.items, 3)
		local looter = Inventory.new(db, class("rogue"))
		Inventory.equip(looter, item("bag_satchel"), "back")
		local taken = 0
		for _, it in table.clone(body.items) do
			if Inventory.lootFrom(looter, body, it.uid) then
				taken += 1
				T.ok(uids[it.uid])
			end
		end
		T.eq(taken + #body.items, 3, "every item is in the body or the looter's bag")
		local floor = { items = {} }
		local candle = body.items[1] or Inventory.bagItems(looter)[1]
		if looter.bag.placed[candle.uid] then
			T.ok(Inventory.dropTo(looter, floor, candle.uid))
			T.eq(#floor.items, 1)
		end
	end)
end
