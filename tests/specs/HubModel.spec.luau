local serde = require("@lune/serde")
local Abilities = require("../../src/shared/Core/Abilities")
local Combat = require("../../src/shared/Core/Combat")
local Hub = require("../../src/shared/Core/HubModel")
local Inventory = require("../../src/shared/Core/Inventory")
local Ledger = require("../../src/shared/Core/RaidLedger")
local Profile = require("../../src/shared/Core/Profile")
local Progression = require("../../src/shared/Core/Progression")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/"
local classRows = require(G .. "Classes/Classes")
local rarityRows = require(G .. "Items/Rarities")
local templates = require(G .. "Items/ItemTemplates")
local profileDb = Profile.db(
	Inventory.db(templates, require(G .. "Items/Bags"), require(G .. "Items/CarryRules")),
	require(G .. "Profile/Rules"),
	classRows,
	rarityRows
)
local rules = Abilities.rules(
	require(G .. "Classes/Abilities"),
	require(G .. "Classes/Effects"),
	require(G .. "Classes/Talents"),
	require(G .. "Classes/TalentEffects"),
	require(G .. "Classes/ClassRules"),
	Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
)
local progressionDb = Progression.db(
	require(G .. "Classes/XpRules"),
	require(G .. "Classes/XpCurve"),
	classRows,
	require(G .. "Enemies/Enemies"),
	rules
)
local db = Hub.db(
	profileDb,
	progressionDb,
	classRows,
	rarityRows,
	require(G .. "Items/Affixes"),
	require(G .. "Town/TownRules")
)

local nextUid = 0
local function item(templateId: string, rarity: number?, quantity: number?): any
	nextUid += 1
	return { uid = "u" .. nextUid, templateId = templateId, rarity = rarity or 1, quantity = quantity or 1 }
end

-- A profile owning these items, put in the way a raid would.
local function owning(items: { any }, profile: any?): any
	local p = table.clone(profile or Profile.new(1, profileDb))
	p.activeRaid = "setup"
	local r = { raidId = "setup", userId = 1, ended = true, kept = {}, gained = items, lost = {} }
	local out, err = Profile.applyRaidResult(p, r, profileDb)
	assert(out, err)
	return out
end

local function ok(hub: any, err: string?): any
	assert(hub, err)
	return hub
end

local function dump(v: any): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local out = {}
	for k, x in v do
		table.insert(out, tostring(k) .. "=" .. dump(x))
	end
	table.sort(out)
	return "{" .. table.concat(out, ",") .. "}"
end

-- Leave these items behind in a raid that is still running.
local function leaveBehind(p: any, uids: { string }): any
	p = table.clone(p)
	p.items = table.clone(p.items)
	for _, uid in uids do
		p.items[uid] = table.clone(p.items[uid])
		p.items[uid].raid = "old"
	end
	return p
end

return function(T)
	T.test("a fresh player can queue with every class", function()
		local hub = Hub.open(Profile.new(1, profileDb), db)
		for _, class in classRows do
			hub = ok(Hub.pickClass(hub, class.id))
			T.eq((select(2, Hub.canQueue(hub, db))), nil)
			local mine = hub.loadouts[class.id]
			T.eq(#mine.abilities, class.ability_slots)
			T.eq(#mine.talents, 0)
			T.ok(mine.ultimate)
		end
		T.eq(#Hub.raidItems(hub), 0)
	end)

	T.test("equip points at the stash item, and unequip lets go of it", function()
		local sword = item("wpn_arming_sword")
		local before = Hub.open(owning({ sword }), db)
		local hub = ok(Hub.equip(before, sword.uid, nil, db))
		T.eq(hub.loadouts.warrior.equipped.primary, sword.uid)
		T.eq(before.loadouts.warrior.equipped.primary, nil, "the original is left alone")
		T.ok(hub.profile.stash[sword.uid], "it keeps its place")
		T.eq(Hub.raidItems(hub)[1], sword.uid)
		local off = ok(Hub.unequip(hub, "primary"))
		T.eq(off.loadouts.warrior.equipped.primary, nil)
		T.eq(hub.loadouts.warrior.equipped.primary, sword.uid)
		T.eq((select(2, Hub.unequip(off, "primary"))), "empty_slot")
	end)

	T.test("rings fill both slots, then replace the first; one ring is never worn twice", function()
		local a, b, c = item("jwl_iron_band"), item("jwl_iron_band"), item("jwl_iron_band")
		local hub = Hub.open(owning({ a, b, c }), db)
		hub = ok(Hub.equip(hub, a.uid, nil, db))
		hub = ok(Hub.equip(hub, a.uid, nil, db)) -- again: nothing changes
		T.eq(hub.loadouts.warrior.equipped.ring2, nil)
		hub = ok(Hub.equip(hub, b.uid, nil, db))
		T.eq(hub.loadouts.warrior.equipped.ring2, b.uid)
		hub = ok(Hub.equip(hub, c.uid, nil, db))
		T.eq(hub.loadouts.warrior.equipped.ring1, c.uid)
		hub = ok(Hub.equip(hub, c.uid, "ring2", db))
		T.eq(hub.loadouts.warrior.equipped.ring1, nil, "moved over")
		T.eq(hub.loadouts.warrior.equipped.ring2, c.uid)
	end)

	T.test("equip refuses what the class, the slot or the item's state does not allow", function()
		local staff, sword, coins = item("wpn_ash_staff"), item("wpn_arming_sword"), item("val_gold_coins")
		local p = owning({ staff, sword, coins })
		local hub = Hub.open(p, db)
		T.eq((select(2, Hub.equip(hub, staff.uid, nil, db))), "class_cannot_use")
		T.eq((select(2, Hub.equip(hub, sword.uid, "head", db))), "wrong_slot")
		T.eq((select(2, Hub.equip(hub, sword.uid, "tail", db))), "wrong_slot")
		T.eq((select(2, Hub.equip(hub, coins.uid, nil, db))), "wrong_slot")
		T.eq((select(2, Hub.equip(hub, "nope", nil, db))), "not_owned")
		hub = Hub.open(leaveBehind(p, { sword.uid }), db)
		T.eq((select(2, Hub.equip(hub, sword.uid, nil, db))), "in_raid")
		T.eq((select(2, Hub.move(hub, sword.uid, 5, 5, false, db))), "in_raid")
	end)

	T.test("moving works in the stash and refuses overlaps, edges and half cells", function()
		local a, b = item("wpn_arming_sword"), item("wpn_arming_sword")
		local hub = Hub.open(owning({ a, b }), db)
		local moved = ok(Hub.move(hub, a.uid, 5, 5, true, db))
		T.eq(moved.profile.stash[a.uid].x, 5)
		T.eq(moved.profile.stash[a.uid].rotated, true)
		T.ok(hub.profile.stash[a.uid].x ~= 5)
		for _, to in { { 5, 5 }, { 0, 1 }, { 16, 10 }, { 1.5, 8 }, { 0 / 0, 1 } } do
			T.eq((select(2, Hub.move(moved, b.uid, to[1], to[2], false, db))), "does_not_fit")
		end
		T.eq((select(2, Hub.move(hub, "nope", 1, 1, false, db))), "not_owned")
	end)

	T.test("each class keeps its own gear and picks", function()
		local sword = item("wpn_arming_sword")
		local hub = ok(Hub.equip(Hub.open(owning({ sword }), db), sword.uid, nil, db))
		hub = ok(Hub.pick(hub, { "war_cleave" }, "war_groundbreaker", db))
		hub = ok(Hub.pickClass(hub, "mage"))
		T.eq(#Hub.raidItems(hub), 0)
		hub = ok(Hub.pickClass(hub, "warrior"))
		T.eq(Hub.raidItems(hub)[1], sword.uid)
		T.eq(#hub.loadouts.warrior.abilities, 1)
		T.eq((select(2, Hub.pickClass(hub, "bard"))), "unknown_class")
	end)

	T.test("picks follow Progression.validLoadout and the class's level", function()
		local p = Profile.new(1, profileDb)
		local hub = Hub.open(p, db)
		T.eq((select(2, Hub.pick(hub, { "war_war_cry" }, nil, db))), "locked war_war_cry")
		T.eq((select(2, Hub.pick(hub, { "mag_ward" }, nil, db))), "mag_ward belongs to another class")
		p.classes.warrior.level = 5
		p.classes.warrior.learned = { "war_war_cry" }
		hub = Hub.withProfile(hub, p, db)
		local mine = { "war_war_cry" }
		hub = ok(Hub.pick(hub, mine, nil, db))
		table.insert(mine, "war_brace")
		T.eq(#hub.loadouts.warrior.abilities, 1, "the caller's list is not shared")
	end)

	T.test("a chosen ability is there for good, can go on the bar, and only at the right level", function()
		local p = Profile.new(1, profileDb)
		local hub = Hub.open(p, db)
		T.eq((select(2, Hub.learn(hub, "war_hook", db))), "no_choice_left")
		p.classes.warrior.level = 3
		hub = Hub.open(p, db)
		T.eq(Hub.build(hub, db).choices, 1)
		local after = ok(Hub.learn(hub, "war_hook", db))
		T.eq(#p.classes.warrior.learned, 0, "the original is left alone")
		T.eq((select(2, Hub.learn(after, "war_leap", db))), "no_choice_left")
		after = ok(Hub.pick(after, { "war_hook", "war_cleave" }, "war_groundbreaker", db))
		assert(Profile.validate(Hub.save(after), profileDb))
		local back = Hub.open(Hub.save(after), db)
		T.eq(back.loadouts.warrior.abilities[1], "war_hook")
		T.eq(Hub.build(back, db).choices, 0)
		T.eq(#back.profile.classes.mage.learned, 0, "other classes choose for themselves")
	end)

	T.test("talents: points are free to spend, and taking one back costs gold from the stash", function()
		local p = Profile.new(1, profileDb)
		p.classes.warrior.level, p.gold = 4, 30
		local hub = Hub.open(p, db)
		local each = db.talentGold * 4
		T.eq(each, 12)
		hub = ok(Hub.setTalents(hub, { "war_blood_rush", "war_cleave_reap", "war_heavy_hands" }, 0, db))
		T.eq(hub.profile.gold, 30, "new points are free")
		T.eq((select(2, Hub.setTalents(hub, { "war_blood_rush" }, 0, db))), "price_changed")
		T.eq((select(2, Hub.setTalents(hub, {}, 3 * each, db))), "not_enough_gold")
		local swapped =
			ok(Hub.setTalents(hub, { "war_blood_rush", "war_cleave_whirl", "war_heavy_hands" }, each, db))
		T.eq(swapped.profile.gold, 30 - each, "one taken back, one put in")
		T.eq(hub.profile.gold, 30, "the original is left alone")
		T.eq((select(2, Hub.setTalents(hub, { "war_hook_long" }, 0, db))), "locked war_hook_long")
		local build = Hub.build(swapped, db)
		T.eq(build.points, 4)
		T.eq(build.talentGold, each)
		local back = Hub.open(Hub.save(swapped), db)
		T.eq(dump(back.loadouts.warrior.talents), dump(swapped.loadouts.warrior.talents))
	end)

	T.test("what was learned and the talents come back from a raid unchanged", function()
		local p = Profile.new(1, profileDb)
		p.classes.warrior.level = 9
		local hub = Hub.open(p, db)
		for _, id in { "war_hook", "war_brace", "war_standfast" } do
			hub = ok(Hub.learn(hub, id, db))
		end
		hub = ok(Hub.pick(hub, { "war_hook", "war_brace", "war_cleave", "war_crush" }, "war_standfast", db))
		hub = ok(Hub.setTalents(hub, { "war_cleave_whirl", "war_crush_aftershock" }, 0, db))
		local before = Hub.build(hub, db)
		local after = Hub.build(Hub.open(owning({ item("val_gold_coins") }, Hub.save(hub)), db), db)
		T.eq(dump(after), dump(before))
	end)

	T.test("nothing about a build can change during a raid", function()
		local p = Profile.new(1, profileDb)
		p.classes.warrior.level = 6
		local hub = Hub.open(p, db)
		hub.profile = table.clone(hub.profile)
		hub.profile.activeRaid = "r1"
		T.eq((select(2, Hub.learn(hub, "war_hook", db))), "in_raid")
		T.eq((select(2, Hub.pick(hub, { "war_cleave" }, nil, db))), "in_raid")
		T.eq((select(2, Hub.setTalents(hub, { "war_blood_rush" }, 0, db))), "in_raid")
	end)

	T.test("the build window lists the class's 10 abilities with 2 talents each, and 6 passives", function()
		local hub = Hub.open(Profile.new(1, profileDb), db)
		for _, class in classRows do
			hub = ok(Hub.pickClass(hub, class.id))
			local b = Hub.build(hub, db)
			T.eq(#b.abilities, 10)
			T.eq(#b.passives, 6)
			T.eq(b.nextChoice, 3)
			T.eq(b.points, 1)
			for i, a in b.abilities do
				T.eq(#a.talents, 2, a.id)
				T.eq(a.ultimate, i > 8, a.id)
				T.eq(a.slot, if i <= 4 then i elseif i == 9 then 5 else nil, a.id)
				T.eq(a.known, a.slot ~= nil, a.id)
			end
		end
	end)

	T.test("queueing waits for the overflow, and for a raid the player is already in", function()
		local many = {}
		for _ = 1, 30 do
			table.insert(many, item("arm_breastplate"))
		end
		local p = owning(many)
		local hub = Hub.open(p, db)
		T.eq((select(2, Hub.canQueue(hub, db))), "overflow_not_empty")
		T.eq((select(2, Hub.equip(hub, p.overflow[1], nil, db))), "in_overflow")
		p = Profile.new(1, profileDb)
		p.activeRaid = "r1"
		T.eq((select(2, Hub.canQueue(Hub.open(p, db), db))), "already_in_raid")
	end)

	T.test("a changed profile takes off what is gone or still in a raid", function()
		local sword, cap, ring = item("wpn_arming_sword"), item("arm_leather_cap"), item("jwl_iron_band")
		local p = owning({ sword, cap, ring })
		local hub = Hub.open(p, db)
		for _, it in { sword, cap, ring } do
			hub = ok(Hub.equip(hub, it.uid, nil, db))
		end
		local after = leaveBehind(p, { cap.uid })
		after.items[sword.uid] = nil
		after.stash = table.clone(p.stash)
		after.stash[sword.uid] = nil
		local stale = { profile = after, classId = "warrior", loadouts = hub.loadouts }
		T.ok(not Hub.canQueue(stale, db), "the old equipment is not accepted")
		hub = Hub.withProfile(hub, after, db)
		T.eq(dump(hub.loadouts.warrior.equipped), dump({ ring1 = ring.uid }))
		T.ok(Hub.canQueue(hub, db))
	end)

	-- What the server does between sessions: save, and load again later.
	local function reload(hub: any): any
		local saved = Hub.save(hub)
		assert(Profile.validate(saved, profileDb))
		local back = assert(Profile.migrate(serde.decode("json", serde.encode("json", saved))))
		assert(Profile.validate(back, profileDb))
		return Hub.open(back :: any, db)
	end

	T.test("a saved loadout comes back: class, gear, belt, keys and picks of every class", function()
		local sword, bow, potion, key =
			item("wpn_arming_sword"),
			item("wpn_short_bow"),
			item("use_healing_draught", 1, 2),
			item("use_door_key")
		local hub = Hub.open(owning({ sword, bow, potion, key }), db)
		hub = ok(Hub.equip(hub, sword.uid, nil, db))
		hub = ok(Hub.pick(hub, { "war_cleave" }, nil, db))
		hub = ok(Hub.pickClass(hub, "ranger"))
		hub = ok(Hub.equip(hub, bow.uid, nil, db))
		hub = ok(Hub.toBelt(hub, potion.uid, 4, "x", db))
		hub = ok(Hub.takeKey(hub, key.uid, db))
		T.eq(hub.profile.classId, nil, "nothing is saved until HubModel.save")
		local back = reload(hub)
		T.eq(back.classId, "ranger")
		T.eq(dump(back.loadouts), dump(hub.loadouts))
		T.eq(#back.loadouts.warrior.abilities, 1, "slots left empty stay empty")
		T.eq(back.loadouts.warrior.ultimate, nil)
	end)

	T.test("after a raid the loadout is back, less what was lost", function()
		local sword, cap, potion =
			item("wpn_arming_sword"), item("arm_leather_cap"), item("use_bandage", 1, 3)
		local hub = Hub.open(owning({ sword, cap, potion }), db)
		hub = ok(Hub.equip(hub, sword.uid, nil, db))
		hub = ok(Hub.equip(hub, cap.uid, nil, db))
		hub = ok(Hub.toBelt(hub, potion.uid, 1, "x", db))
		local saved: any = serde.decode("json", serde.encode("json", Hub.save(hub)))
		assert(Ledger.escrow(saved, "r1", Hub.raidItems(hub)))
		local home: any = assert(Profile.applyRaidResult(saved, {
			raidId = "r1",
			userId = 1,
			ended = true,
			kept = { { uid = sword.uid, quantity = 1 }, { uid = potion.uid, quantity = 1 } },
			gained = {},
			lost = { cap.uid },
		}, profileDb))
		local mine = Hub.open(home, db).loadouts.warrior
		T.eq(dump(mine.equipped), dump({ primary = sword.uid }))
		T.eq(dump(mine.belt), dump({ ["1"] = potion.uid }))
	end)

	T.test("opening leaves out saved gear and picks that can't be used", function()
		local sword, staff, cap, stack, key =
			item("wpn_arming_sword"),
			item("wpn_ash_staff"),
			item("arm_leather_cap"),
			item("use_bandage", 1, 5),
			item("use_door_key")
		local p = leaveBehind(owning({ sword, staff, cap, stack, key }), { cap.uid })
		p.classId = "bard" -- a class that is no longer there
		p.classes.warrior.level = 1
		p.loadouts = {
			warrior = {
				equipped = { primary = staff.uid, secondary = sword.uid, head = cap.uid, chest = "gone" },
				belt = { ["1"] = stack.uid, ["2"] = sword.uid },
				keys = { key.uid, key.uid, sword.uid, "gone" },
				abilities = { "war_war_cry", "war_cleave", "gone" },
				talents = { "gone", "war_blood_rush", "war_hook_long", "war_heavy_hands" },
				ultimate = "gone",
			},
		}
		assert(Profile.validate(p, profileDb))
		local hub = Hub.open(p, db)
		local mine, first = hub.loadouts.warrior, Hub.open(Profile.new(1, profileDb), db).loadouts.warrior
		T.eq(hub.classId, classRows[1].id)
		T.eq(dump(mine.equipped), "{}")
		T.eq(dump(mine.belt), "{}", "more than the belt holds, and not a belt item")
		T.eq(dump(mine.keys), dump({ key.uid }))
		T.eq(#mine.abilities, 3, "as many as were picked")
		T.eq(mine.abilities[1], "war_cleave", "the allowed one stays")
		T.eq(dump(mine.talents), dump({ "war_blood_rush" }), "one point, and only for what it has")
		T.eq(mine.ultimate, first.ultimate)
		T.ok(Hub.canQueue(hub, db))
	end)

	T.test("belt: splits big stacks, swaps places, and an item is only ever in one place", function()
		local a, b, sword = item("use_bandage", 1, 5), item("use_healing_draught"), item("wpn_arming_sword")
		local before = Hub.open(owning({ a, b, sword }), db)
		local hub = ok(Hub.toBelt(before, a.uid, 1, "three", db))
		T.eq(hub.profile.items.three.quantity, 3)
		T.eq(hub.profile.items[a.uid].quantity, 2)
		T.eq(before.profile.items[a.uid].quantity, 5, "the original is left alone")
		T.eq(hub.loadouts.warrior.belt["1"], "three")
		hub = ok(Hub.toBelt(hub, b.uid, 2, "x", db))
		hub = ok(Hub.toBelt(hub, b.uid, 1, "x", db))
		T.eq(dump(hub.loadouts.warrior.belt), dump({ ["1"] = b.uid, ["2"] = "three" }), "swapped")
		local v = Hub.view(hub, db)
		T.eq(v.belt[1].uid, b.uid)
		T.eq(v.belt[2].slot, "belt2")
		hub = ok(Hub.equip(hub, b.uid, "utility1", db))
		T.eq(dump(hub.loadouts.warrior.belt), dump({ ["2"] = "three" }), "worn instead")
		hub = ok(Hub.toBelt(hub, b.uid, 5, "x", db))
		T.eq(hub.loadouts.warrior.equipped.utility1, nil)
		hub = ok(Hub.offBelt(hub, 5))
		T.eq((select(2, Hub.offBelt(hub, 5))), "empty_slot")
		T.eq((select(2, Hub.toBelt(hub, sword.uid, 1, "x", db))), "not_a_belt_item")
		T.eq((select(2, Hub.toBelt(hub, b.uid, 6, "x", db))), "unknown_slot")
		T.eq((select(2, Hub.toBelt(hub, b.uid, 0 / 0, "x", db))), "unknown_slot")
		T.eq((select(2, Hub.toBelt(hub, "nope", 1, "x", db))), "not_owned")
	end)

	T.test("keys: only the ones picked come along", function()
		local keys = {}
		for _ = 1, Profile.MAX_KEYS + 1 do
			table.insert(keys, item("use_chest_key"))
		end
		local sword = item("wpn_arming_sword")
		local hub = Hub.open(owning({ sword, table.unpack(keys) }), db)
		T.eq(#Hub.raidItems(hub), 0)
		for i = 1, Profile.MAX_KEYS do
			hub = ok(Hub.takeKey(hub, keys[i].uid, db))
		end
		hub = ok(Hub.takeKey(hub, keys[1].uid, db)) -- again: nothing changes
		T.eq(#Hub.raidItems(hub), Profile.MAX_KEYS)
		T.eq((select(2, Hub.takeKey(hub, keys[Profile.MAX_KEYS + 1].uid, db))), "keyring_full")
		T.eq((select(2, Hub.takeKey(hub, sword.uid, db))), "not_a_key")
		T.eq(Hub.view(hub, db).keys[1].slot, "keys")
		hub = ok(Hub.leaveKey(hub, keys[1].uid))
		T.eq((select(2, Hub.leaveKey(hub, keys[1].uid))), "not_on_keyring")
	end)

	T.test("what the hub says is ready, the ledger accepts", function()
		local sword, left = item("wpn_arming_sword"), item("arm_leather_cap")
		local hub = Hub.open(leaveBehind(owning({ sword, left }), { left.uid }), db)
		hub = ok(Hub.equip(hub, sword.uid, nil, db))
		T.ok(Hub.canQueue(hub, db))
		local saved = table.clone(hub.profile)
		saved.items = table.clone(saved.items)
		T.ok(Ledger.escrow(saved, "r9", Hub.raidItems(hub)))
	end)

	T.test("view: items, classes, choices and readiness", function()
		local sword, cap = item("wpn_arming_sword", 3), item("arm_leather_cap")
		local p = leaveBehind(owning({ sword, cap }), { cap.uid })
		p.gold = 42
		p.classes.warrior = { level = 3, xp = 175, learned = {} }
		p.classes.rogue = { level = 15, xp = 0, learned = {} }
		p.classes.ranger = nil -- added to the game after this profile was saved
		local hub = ok(Hub.equip(Hub.open(p, db), sword.uid, nil, db))
		hub = ok(Hub.move(hub, sword.uid, 4, 2, true, db))
		local v = Hub.view(hub, db)
		T.eq(v.gold, 42)
		T.eq(v.stash.w * v.stash.h, 160)
		T.eq(#v.stash.items, 2)
		local shown, stuck = v.stash.items[2], v.stash.items[1]
		T.eq(shown.name, "Rare Arming Sword")
		T.eq(shown.color, "4F86C6")
		T.eq(`{shown.x},{shown.y} {shown.w}x{shown.h}`, "4,2 3x1", "rotated")
		T.eq(shown.slot, "primary")
		T.eq(shown.stats, "Damage 18  \u{B7}  1.4 kg")
		T.eq(shown.tooltip, Hub.tooltip(p.items[sword.uid], db))
		T.eq(stuck.inRaid, true)
		T.ok(string.find(stuck.tooltip, "Still in a raid"))
		T.eq(v.equipped.primary.uid, sword.uid)
		T.eq(#v.classes, 8)
		T.eq(v.classes[1].selected, true)
		T.eq(v.classes[1].progress, 175 / v.classes[1].xpToNext)
		for _, c in v.classes do
			if c.id == "rogue" then
				T.eq(c.progress, 1, "full bar at the cap")
			elseif c.id == "ranger" then
				T.eq(c.level, 1)
			end
		end
		T.eq(v.ready, true)
		T.eq(v.blocked, nil)
	end)

	T.test("tooltips list stack size, affixes and classes", function()
		local bow = item("wpn_short_bow")
		bow.affixes = { afx_attack_speed = 3, afx_agility = 2, afx_from_the_future = 1 }
		T.eq(
			Hub.tooltip(bow, db),
			"Short Bow\nDamage 22  \u{B7}  0.9 kg\n+2 agility\n+3% attack speed\nClasses: Ranger"
		)
		T.eq(string.split(Hub.tooltip(item("use_arrows", 1, 20), db), "\n")[1], "Arrows x20")
		for _, t in templates do
			for rarity = 0, 5 do
				local it = item(t.id, rarity)
				T.ok(string.find(Hub.tooltip(it, db), Hub.statsText(it, db), 1, true))
			end
		end
	end)

	T.test("fuzz 20,000 random actions: the state is always valid", function()
		local rng = Rng.new(77)
		local function any(list: { any }): any
			return list[rng:int(1, #list)]
		end
		local slots = table.clone(Hub.SLOT_ORDER)
		table.insert(slots, "tail")
		local classes, picks = { "bard" }, { "nonsense" }
		for _, c in classRows do
			table.insert(classes, c.id)
		end
		for id in rules.abilities do
			table.insert(picks, id)
		end
		for id in rules.talents do
			table.insert(picks, id)
		end
		table.sort(picks)
		local function some(class: string, rows: any, most: number): { string }
			local out = {}
			for _ = 1, rng:int(0, most * 2) do -- most of what it picks belongs to another class
				local id = any(picks)
				-- Mostly plausible picks, or nothing would ever be accepted.
				if rng:int(1, 20) == 1 or (rows[id] and rows[id].class == class) then
					table.insert(out, id)
				end
			end
			return out
		end

		local small = {} -- belt items and keys, which are rare among all the others
		for _, t in templates do
			if t.belt_stack > 0 or t.family == "key" then
				table.insert(small, t)
			end
		end

		local hub = Hub.open(Profile.new(1, profileDb), db)
		local done: { [string]: number } = {}
		local refused: { [string]: number } = {}
		local function uid(): string
			local uids = { "nope" }
			for u in hub.profile.items do
				table.insert(uids, u)
			end
			table.sort(uids)
			return any(uids)
		end
		local function step(): (string, any, string?)
			local roll = rng:int(1, 100)
			if roll <= 12 then
				nextUid += 1
				return "belt", Hub.toBelt(hub, uid(), rng:int(0, 6), "u" .. nextUid, db)
			elseif roll <= 15 then
				return "off belt", Hub.offBelt(hub, rng:int(1, 5))
			elseif roll <= 20 then
				local key = uid()
				for u, it in hub.profile.items do -- mostly a real key
					if string.sub(it.templateId, -4) == "_key" and rng:int(1, 3) == 1 then
						key = u
					end
				end
				return "key", Hub.takeKey(hub, key, db)
			elseif roll <= 22 then
				return "leave key", Hub.leaveKey(hub, uid())
			elseif roll <= 36 then
				local x, y = rng:int(-1, 12), rng:int(-1, 18)
				if rng:int(1, 10) == 1 then
					x += 0.5
				end
				return "move", Hub.move(hub, uid(), x, y, rng:int(1, 2) == 1, db)
			elseif roll <= 60 then
				local slot = if rng:int(1, 2) == 1 then any(slots) else nil
				return "equip", Hub.equip(hub, uid(), slot, db)
			elseif roll <= 70 then
				return "unequip", Hub.unequip(hub, any(slots))
			elseif roll <= 77 then
				return "class", Hub.pickClass(hub, any(classes))
			elseif roll <= 97 then
				local c = hub.classId
				local what = rng:int(1, 6)
				if what <= 2 then
					return "learn",
						Hub.learn(hub, some(hub.classId, rules.abilities, 12)[1] or "nonsense", db)
				elseif what <= 4 then
					local talents = some(c, rules.talents, 8)
					return "talents", Hub.setTalents(hub, talents, Hub.talentCost(hub, talents, db), db)
				end
				local ultimate = some(c, rules.abilities, 1)[1]
				return "pick", Hub.pick(hub, some(c, rules.abilities, 12), ultimate, db)
			end
			-- Something happens outside the hub: loot, losses, items stuck in a raid or freed, a level.
			local p = table.clone(hub.profile)
			local loot = {}
			for _ = 1, rng:int(0, 5) do
				local t = any(if rng:int(1, 3) == 1 then small else templates)
				table.insert(loot, item(t.id, rng:int(0, 5), rng:int(1, t.stack_max)))
			end
			p = owning(loot, p)
			for u, it in table.clone(p.items) do
				local what = rng:int(1, 24)
				if what <= 2 then
					p.items[u] = nil
					p.stash[u] = nil
				elseif what == 3 then
					it.raid = "old"
				elseif what <= 12 then
					it.raid = nil
				end
			end
			p = owning({}, p) -- settle again
			p.classes = table.clone(p.classes)
			p.gold = math.min(p.gold + 20, 500)
			p.classes[hub.classId] = { level = rng:int(1, 15), xp = 0, learned = {} }
			return "profile", Hub.withProfile(hub, p, db), nil
		end

		local ready = 0
		for n = 1, 20000 do
			local before = if n % 20 == 0 then dump(hub) else ""
			local name, new, err = step()
			if n % 20 == 0 then
				assert(dump(hub) == before, name .. " changed the state it was given")
			end
			if new == nil then
				assert(err, "refused without a reason")
				refused[name] = (refused[name] or 0) + 1
				continue
			end
			done[name] = (done[name] or 0) + 1
			hub = new
			local valid, why = Profile.validate(hub.profile, profileDb)
			assert(valid, why)
			for classId, l in hub.loadouts do
				local now = hub.profile.classes[classId]
				assert(
					Progression.validLoadout(
						classId,
						now.level,
						now.learned,
						l.abilities,
						l.talents,
						l.ultimate,
						progressionDb
					)
				)
				local seen = {}
				for slot, u in l.equipped do
					assert(not seen[u], "one item in two slots")
					seen[u] = true
					local it = hub.profile.items[u]
					assert(it and it.raid == nil, "equipped an item that is not here")
					local t = profileDb.items.templates[it.templateId]
					assert(Inventory.SLOTS[slot] == t.slot, "wrong slot")
					assert(Inventory.canClassUse(profileDb.classes[classId], t), "wrong class")
				end
				for _, list in { l.belt, l.keys } :: { any } do
					for _, u in list do
						assert(not seen[u], "one item in two places")
						seen[u] = true
						local it = hub.profile.items[u]
						assert(it and it.raid == nil, "took an item that is not here")
						local t = profileDb.items.templates[it.templateId]
						if list == l.keys then
							assert(t.family == "key", "not a key")
						else
							assert(it.quantity <= t.belt_stack, "too much for the belt")
						end
					end
				end
			end
			if n % 50 == 0 then
				local back = reload(hub)
				assert(back.classId == hub.classId and dump(back.loadouts) == dump(hub.loadouts))
			end
			if n % 10 == 0 then
				local v = Hub.view(hub, db)
				if v.ready then
					ready += 1
					local saved: any = Profile.snapshot(hub.profile)
					assert(Ledger.escrow(saved, "next", Hub.raidItems(hub)))
				end
			end
		end
		for _, name in
			{ "move", "equip", "unequip", "class", "pick", "learn", "talents", "profile", "belt", "key" }
		do
			assert((done[name] or 0) > 100, `{name} hardly ever worked: {done[name]}`)
			-- a class is refused only when it is an unknown one, or theirs already
			local least = if name == "class" then 100 else 200
			assert(name == "profile" or (refused[name] or 0) > least, name .. " was hardly ever refused")
		end
		print(string.format("      fuzz: ready to queue in %d of %d looks", ready, 2000))
		assert(ready > 200, "hardly ever ready to queue")
	end)
end
