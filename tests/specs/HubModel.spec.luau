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
	require(G .. "Classes/Perks"),
	require(G .. "Classes/ClassRules"),
	Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
)
local progressionDb = Progression.db(
	require(G .. "Classes/XpRules"),
	require(G .. "Classes/XpCurve"),
	require(G .. "Classes/Unlocks"),
	classRows,
	require(G .. "Enemies/Enemies"),
	rules
)
local db = Hub.db(profileDb, progressionDb, classRows, rarityRows, require(G .. "Items/Affixes"))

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
			T.eq(#mine.perks, class.perk_slots)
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
		for _, to in { { 5, 5 }, { 0, 1 }, { 10, 16 }, { 1.5, 8 }, { 0 / 0, 1 } } do
			T.eq((select(2, Hub.move(moved, b.uid, to[1], to[2], false, db))), "does_not_fit")
		end
		T.eq((select(2, Hub.move(hub, "nope", 1, 1, false, db))), "not_owned")
	end)

	T.test("each class keeps its own gear and picks", function()
		local sword = item("wpn_arming_sword")
		local hub = ok(Hub.equip(Hub.open(owning({ sword }), db), sword.uid, nil, db))
		hub = ok(Hub.pick(hub, { "war_cleave" }, {}, "war_standfast", db))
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
		T.eq((select(2, Hub.pick(hub, { "war_bloodrush" }, {}, nil, db))), "locked war_bloodrush")
		T.eq((select(2, Hub.pick(hub, { "mag_ward" }, {}, nil, db))), "mag_ward belongs to another class")
		p.classes.warrior.level = 5
		hub = Hub.withProfile(hub, p, db)
		local mine = { "war_bloodrush" }
		hub = ok(Hub.pick(hub, mine, {}, nil, db))
		table.insert(mine, "war_brace")
		T.eq(#hub.loadouts.warrior.abilities, 1, "the caller's list is not shared")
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
		p.classes.warrior = { level = 3, xp = 175 }
		p.classes.rogue = { level = 15, xp = 0 }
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
		T.eq(#v.classes, 4)
		T.eq(v.classes[1].selected, true)
		T.eq(v.classes[1].progress, 175 / v.classes[1].xpToNext)
		for _, c in v.classes do
			if c.id == "rogue" then
				T.eq(c.progress, 1, "full bar at the cap")
			elseif c.id == "ranger" then
				T.eq(c.level, 1)
			end
		end
		T.eq(#v.abilities, 6)
		T.eq(#v.perks, 8)
		T.eq(#v.ultimates, 2)
		T.eq(v.ultimates[1].picked, true)
		T.eq(v.ultimates[2].unlocked, false)
		T.eq(v.perks[5].id, "war_unbreakable")
		T.eq(v.perks[5].unlocked, true)
		T.eq(v.perks[6].unlocked, false)
		T.eq(v.perks[6].level, 7)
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
		for id in rules.perks do
			table.insert(picks, id)
		end
		table.sort(picks)
		local function some(class: string, rows: any, most: number): { string }
			local out = {}
			for _ = 1, rng:int(0, most) do
				local id = any(picks)
				-- Mostly plausible picks, or nothing would ever be accepted.
				if rng:int(1, 20) == 1 or (rows[id] and rows[id].class == class) then
					table.insert(out, id)
				end
			end
			return out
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
			if roll <= 30 then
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
				local ultimate = some(c, rules.abilities, 1)[1]
				return "pick",
					Hub.pick(hub, some(c, rules.abilities, 12), some(c, rules.perks, 12), ultimate, db)
			end
			-- Something happens outside the hub: loot, losses, items stuck in a raid or freed, a level.
			local p = table.clone(hub.profile)
			local loot = {}
			for _ = 1, rng:int(0, 5) do
				table.insert(loot, item(any(templates).id, rng:int(0, 5)))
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
			p.classes[hub.classId] = { level = rng:int(1, 15), xp = 0 }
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
				local level = hub.profile.classes[classId].level
				assert(
					Progression.validLoadout(classId, level, l.abilities, l.perks, l.ultimate, progressionDb)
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
		for _, name in { "move", "equip", "unequip", "class", "pick", "profile" } do
			assert((done[name] or 0) > 200, name .. " hardly ever worked")
			assert(name == "profile" or (refused[name] or 0) > 200, name .. " was hardly ever refused")
		end
		print(string.format("      fuzz: ready to queue in %d of %d looks", ready, 2000))
		assert(ready > 200, "hardly ever ready to queue")
	end)
end
