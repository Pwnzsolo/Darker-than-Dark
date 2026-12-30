local serde = require("@lune/serde")
local Ancestry = require("../../src/shared/Core/Ancestry")
local Contracts = require("../../src/shared/Core/Contracts")
local Inventory = require("../../src/shared/Core/Inventory")
local Keybinds = require("../../src/shared/Core/Keybinds")
local Ledger = require("../../src/shared/Core/RaidLedger")
local Merchant = require("../../src/shared/Core/Merchant")
local Profile = require("../../src/shared/Core/Profile")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/"
local templates = require(G .. "Items/ItemTemplates")
local affixes = require(G .. "Items/Affixes")
local db = Profile.db(
	Inventory.db(templates, require(G .. "Items/Bags"), require(G .. "Items/CarryRules")),
	require(G .. "Profile/Rules"),
	require(G .. "Classes/Classes"),
	require(G .. "Items/Rarities")
)

local BUDGET = { [0] = 1000, [1] = 1000, [2] = 1000, [3] = 1000, [4] = 1000, [5] = 1000 }

local nextUid = 0
local function item(templateId: string?, quantity: number?): any
	nextUid += 1
	return {
		uid = "u" .. nextUid,
		templateId = templateId or "wpn_arming_sword",
		rarity = 1,
		quantity = quantity or 1,
	}
end

-- A profile owning these items, put in the way a raid would.
local function owning(userId: number, items: { any }): any
	local p = Profile.new(userId, db)
	p.activeRaid = "setup"
	local r = { raidId = "setup", userId = userId, ended = true, kept = {}, gained = items, lost = {} }
	local out, err = Profile.applyRaidResult(p, r, db)
	assert(out, err)
	return out
end

local function json(v: any): any
	return serde.decode("json", serde.encode("json", v))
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

local function valid(p: any)
	local ok, err = Profile.validate(p, db)
	if not ok then
		error(err, 2)
	end
end

local function dead(_: string): boolean
	return false
end

return function(T)
	T.test("profile: a new one is valid, starts empty and survives JSON", function()
		local p = Profile.new(42, db)
		valid(p)
		T.eq(p.version, Profile.VERSION)
		T.eq(p.gold, 0)
		T.eq(p.classes.mage.level, 1)
		T.eq(Profile.canQueue(p), true)
		local back = json(p)
		valid(back)
		T.eq(dump(back), dump(p))
	end)

	-- Migration: one saved example per version that has ever been live. Never edit an old one.
	local SAVED = {
		[1] = [[{"version":1,"userId":7,"activeRaid":"r9","gold":120,
			"items":{"a":{"uid":"a","templateId":"wpn_arming_sword","rarity":2,"quantity":1,
				"affixes":{"afx_might":2},"raid":"r9"},
				"b":{"uid":"b","templateId":"use_arrows","rarity":1,"quantity":30}},
			"stash":{"a":{"x":1,"y":1,"rotated":false}},"overflow":["b"],
			"classes":{"ranger":{"level":3,"xp":250}},"cosmetics":{"cos_lantern_brass":true},
			"settings":{"music":0.5,"invert_y":false}}]],
		[2] = [[{"version":2,"userId":7,"gold":120,
			"items":{"a":{"uid":"a","templateId":"wpn_arming_sword","rarity":2,"quantity":1,
				"affixes":{"afx_might":2},"wear":40},
				"b":{"uid":"b","templateId":"use_bandage","rarity":1,"quantity":3},
				"k":{"uid":"k","templateId":"use_chest_key","rarity":1,"quantity":1}},
			"stash":{"a":{"x":1,"y":1,"rotated":false},"b":{"x":3,"y":1,"rotated":false}},
			"overflow":["k"],"classes":{"warrior":{"level":3,"xp":250}},"classId":"warrior",
			"loadouts":{"warrior":{"equipped":{"primary":"a"},"belt":{"2":"b"},"keys":["k"],
				"abilities":["war_cleave"],"perks":[],"ultimate":"war_standfast"}},
			"lineage":"ashkin:50,hearthkin:50","looks":["ash_eyes"],
			"bought":{"period":12,"count":{"provisioner/1":2}},
			"contracts":{"day":20446,"offers":["x"],"held":["y"],"rep":{"g":30}},
			"cosmetics":{"cos_lantern_brass":true},"settings":{"music":0.5,"key_pc_dodge":"V"}}]],
		[3] = [[{"version":3,"userId":7,"gold":120,
			"items":{"a":{"uid":"a","templateId":"wpn_arming_sword","rarity":2,"quantity":1}},
			"stash":{"a":{"x":1,"y":1,"rotated":false}},"overflow":[],
			"classes":{"warrior":{"level":3,"xp":250,"learned":["war_hook"]}},"classId":"warrior",
			"loadouts":{"warrior":{"equipped":{"primary":"a"},"belt":{},"keys":[],
				"abilities":["war_hook","war_cleave"],"talents":["war_blood_rush"],"ultimate":"war_groundbreaker"}},
			"lineage":"hearthkin:100","looks":[],"bought":{"period":-1,"count":{}},
			"contracts":{"day":-1,"offers":[],"held":[],"rep":{}},"cosmetics":{},"settings":{}}]],
		[4] = [[{"version":4,"userId":7,"gold":120,
			"items":{"a":{"uid":"a","templateId":"wpn_arming_sword","rarity":2,"quantity":1}},
			"stash":{"a":{"x":1,"y":1,"rotated":false}},"overflow":[],
			"classes":{"warrior":{"level":3,"xp":250,"learned":["war_hook"]}},"classId":"warrior",
			"loadouts":{},"lineage":"hearthkin:100","looks":[],"bought":{"period":-1,"count":{}},
			"contracts":{"day":20816,"offers":["rope_climb"],"held":["wick_oil"],"rep":{"ropewrights":50},
				"steps":{"ropewrights":2},"part":{"ropewrights":7}},
			"deal":{"id":"d1","give":{"a":1},"gold":-20,
				"get":[{"uid":"z","templateId":"use_bandage","rarity":1,"quantity":2}]},
			"cosmetics":{"cos_title_splicer":true},"settings":{}}]],
		[5] = [[{"version":5,"userId":7,"gold":120,
			"items":{"a":{"uid":"a","templateId":"wpn_arming_sword","rarity":2,"quantity":1}},
			"stash":{"a":{"x":1,"y":1,"rotated":false}},"overflow":[],
			"classes":{"mage":{"level":1,"xp":0,"learned":[]}},"classId":"mage","unlocked":{"mage":true},
			"loadouts":{},"lineage":"hearthkin:100","looks":[],"bought":{"period":-1,"count":{}},
			"contracts":{"day":-1,"offers":[],"held":[],"rep":{},"steps":{},"part":{}},
			"cosmetics":{},"settings":{}}]],
	}

	T.test("profile: every past version migrates to a valid current profile", function()
		for version = 1, Profile.VERSION do
			T.ok(SAVED[version], "add a saved example of version " .. version)
			local raw = serde.decode("json", SAVED[version])
			local before = dump(raw)
			local p, err = Profile.migrate(raw)
			T.ok(p, err)
			valid(p)
			T.eq((p :: any).version, Profile.VERSION)
			T.eq((p :: any).gold, 120)
			T.eq(dump(raw), before, "the saved table is not changed")
		end
	end)

	T.test("profile: a version 1 save keeps everything and starts the new parts like a new player", function()
		local raw = serde.decode("json", SAVED[1])
		local p: any, fresh: any = Profile.migrate(raw), Profile.new(7, db)
		for field, value in raw do
			if field == "classes" then
				T.eq(dump(p.classes.ranger), dump({ level = 3, xp = 250, learned = {} }))
			elseif field ~= "version" then
				T.eq(dump(p[field]), dump(value), field)
			end
		end
		for field, value in fresh do
			if field == "unlocked" then
				T.eq(dump(p.unlocked), dump({ ranger = true }), "a class with progress stays open")
			elseif raw[field] == nil then
				T.eq(dump(p[field]), dump(value), field)
			end
		end
		T.eq(dump(fresh.bought), dump(Merchant.nothingBought()))
		T.eq(dump(fresh.contracts), dump(Contracts.newState()))
		local ancestry =
			Ancestry.db(require(G .. "Classes/Ancestries"), require(G .. "Classes/AncestryLooks"))
		T.eq(dump(Ancestry.decode(p.lineage, ancestry)), dump(Ancestry.default()))
	end)

	T.test("profile: migration steps run in order, and gaps, newer saves and junk are refused", function()
		local steps = {
			[1] = function(p: any)
				p.trail = "a"
				return p
			end,
			[2] = function(p: any)
				p.trail ..= "b"
				return p
			end,
		}
		T.eq(Profile.runMigrations({ version = 1 }, steps, 3).trail, "ab")
		T.eq(Profile.runMigrations({ version = 2, trail = "x" }, steps, 3).trail, "xb")
		T.eq(Profile.runMigrations({ version = 1 }, steps, 3).version, 3)
		T.eq((Profile.runMigrations({ version = 1 }, steps, 4)), nil, "missing step")
		T.eq((select(2, Profile.migrate({ version = Profile.VERSION + 1 }))), "saved by a newer version")
		for _, junk in { {}, { version = "1" }, { version = 0 }, { version = 1.5 }, "text" } :: { any } do
			T.eq((Profile.migrate(junk)), nil)
		end
	end)

	T.test("profile: validate rejects impossible states", function()
		local function broken(name: string, change: (any) -> ())
			local p = owning(1, { item(), item("use_arrows", 30), item("wpn_longsword") })
			valid(p)
			change(p)
			T.eq((Profile.validate(p, db)), false, name)
		end
		local function first(p: any): (string, any)
			local uids = {}
			for uid in p.items do
				table.insert(uids, uid)
			end
			table.sort(uids)
			return uids[1], p.items[uids[1]]
		end
		broken("same item id twice", function(p)
			local _, it = first(p)
			p.items.copy = table.clone(it)
			p.overflow = { "copy" }
		end)
		broken("negative gold", function(p)
			p.gold = -1
		end)
		broken("fractional gold", function(p)
			p.gold = 0.5
		end)
		broken("NaN gold", function(p)
			p.gold = 0 / 0
		end)
		broken("absurd gold", function(p)
			p.gold = db.p.max_gold + 1
		end)
		broken("outside the grid", function(p)
			p.stash[first(p)].x = db.p.stash_w + 1
		end)
		broken("hanging over the edge", function(p)
			local uid = first(p)
			p.stash[uid] = { x = 1, y = db.p.stash_h, rotated = false } -- the sword is 3 tall
		end)
		broken("overlapping", function(p)
			for uid in p.stash do
				p.stash[uid] = { x = 1, y = 1, rotated = false }
			end
		end)
		broken("no place", function(p)
			p.stash[first(p)] = nil
		end)
		broken("place without an item", function(p)
			p.stash.ghost = { x = 9, y = 9, rotated = false }
		end)
		broken("in the stash and the overflow", function(p)
			p.overflow = { (first(p)) }
		end)
		broken("unknown template", function(p)
			select(2, first(p)).templateId = "wpn_nothing"
		end)
		broken("empty stack", function(p)
			select(2, first(p)).quantity = 0
		end)
		broken("overfull stack", function(p)
			select(2, first(p)).quantity = 999
		end)
		broken("bad rarity", function(p)
			select(2, first(p)).rarity = 6
		end)
		broken("level above the cap", function(p)
			p.classes.mage.level = db.p.max_level + 1
		end)
		broken("negative xp", function(p)
			p.classes.mage.xp = -5
		end)
		broken("unknown class", function(p)
			p.classes.bard = { level = 1, xp = 0 }
		end)
		broken("a cosmetic that is really gear", function(p)
			p.cosmetics.wpn_war_bow = true
		end)
		local function loadout(change: (any) -> ()): (any) -> ()
			return function(p)
				local l: any = { equipped = {}, belt = {}, keys = {}, abilities = {}, talents = {} }
				p.loadouts.warrior = l
				valid(p)
				change(l)
			end
		end
		broken("loadout of an unknown class", function(p)
			p.loadouts.bard = { equipped = {}, belt = {}, keys = {}, abilities = {}, talents = {} }
		end)
		broken(
			"unknown slot",
			loadout(function(l)
				l.equipped.tail = "u1"
			end)
		)
		broken(
			"item instead of its uid",
			loadout(function(l)
				l.equipped.primary = item()
			end)
		)
		broken(
			"sixth belt slot",
			loadout(function(l)
				l.belt["6"] = "u1"
			end)
		)
		broken(
			"belt as a list",
			loadout(function(l)
				l.belt[1] = "u1"
			end)
		)
		broken(
			"too many keys",
			loadout(function(l)
				l.keys = table.create(Profile.MAX_KEYS + 1, "u1")
			end)
		)
		broken(
			"too many abilities",
			loadout(function(l)
				l.abilities = table.create(20, "war_cleave")
			end)
		)
		broken(
			"talents with a gap",
			loadout(function(l)
				l.talents = { first = "war_blood_rush" }
			end)
		)
		broken("bad lineage", function(p)
			p.lineage = { "ashkin" }
		end)
		broken("negative purchases", function(p)
			p.bought.count["provisioner/1"] = -1
		end)
		broken("too many contracts held", function(p)
			p.contracts.held = { "a", "b", "c" }
		end)
		broken("negative reputation", function(p)
			p.contracts.rep.guild = -1
		end)
		broken("nested settings", function(p)
			p.settings.hud = { big = true }
		end)
		broken("missing section", function(p)
			p.stash = nil
		end)
		broken("old version", function(p)
			p.version = 0
		end)
	end)

	T.test("profile: items move within the stash, never onto each other or out of a raid", function()
		local a, b = item(), item()
		local p = owning(1, { a, b })
		local moved: any = Profile.move(p, db, a.uid, 5, 5, true)
		valid(moved)
		T.eq(moved.stash[a.uid].x, 5)
		T.ok(p.stash[a.uid].x ~= 5, "the original is untouched")
		T.eq((select(2, Profile.move(moved, db, b.uid, 6, 5, false))), "does_not_fit")
		T.eq((select(2, Profile.move(moved, db, "nope", 1, 1, false))), "not_owned")
		assert(Ledger.escrow(moved, "r1", { a.uid }))
		T.eq((select(2, Profile.move(moved, db, a.uid, 1, 1, false))), "in_raid")
	end)

	T.test("profile: splitting a stack moves units, and needs room for the new stack", function()
		local a = item("use_bandage", 5)
		local p = owning(1, { a })
		local split: any = Profile.split(p, db, a.uid, 3, "new")
		valid(split)
		T.eq(split.items[a.uid].quantity, 2)
		T.eq(split.items.new.quantity, 3)
		T.eq(p.items[a.uid].quantity, 5, "the original is untouched")
		for _, n in { 0, -1, 5, 6, 1.5, 0 / 0 } do
			T.eq((select(2, Profile.split(p, db, a.uid, n, "new"))), "bad_quantity")
		end
		T.eq((select(2, Profile.split(p, db, a.uid, 1, a.uid))), "duplicate_uid")
		T.eq((select(2, Profile.split(p, db, "nope", 1, "new"))), "not_owned")
		assert(Ledger.escrow(split, "r1", { a.uid }))
		T.eq((select(2, Profile.split(split, db, a.uid, 1, "x"))), "in_raid")
		local full = { a }
		for _ = 2, db.p.stash_w * db.p.stash_h do
			table.insert(full, item("jwl_iron_band"))
		end
		T.eq((select(2, Profile.split(owning(1, full), db, a.uid, 1, "new"))), "no_space")
	end)

	T.test("profile: bought units top up a stack on the belt only as far as the belt holds", function()
		local a = item("use_bandage", 2)
		local p = owning(1, { a })
		p.loadouts.rogue =
			{ equipped = {}, belt = { ["1"] = a.uid }, keys = {}, abilities = {}, talents = {} }
		local give = { { templateId = "use_bandage", rarity = 1, quantity = 4 } }
		local out: any = Profile.trade(p, db, { gold = 0, give = give }, function()
			return "new"
		end)
		valid(out)
		T.eq(out.items[a.uid].quantity, 3)
		T.eq(out.items.new.quantity, 3)
	end)

	T.test("profile: loot that does not fit waits in the overflow until there is room", function()
		local loot = {}
		for _ = 1, db.p.stash_w * db.p.stash_h do
			table.insert(loot, item("jwl_iron_band"))
		end
		local p = owning(1, loot)
		T.eq(#p.overflow, 0, "exactly full")
		p.activeRaid = "r1"
		local extra = item("jwl_iron_band")
		local result: any =
			{ raidId = "r1", userId = 1, ended = true, kept = {}, gained = { extra }, lost = {} }
		p = Profile.applyRaidResult(p, result, db)
		valid(p)
		T.eq(p.overflow[1], extra.uid)
		T.eq(Profile.canQueue(p), false)
		-- losing something makes room for it
		p.items[loot[1].uid].raid = "r1"
		result = { raidId = "r1", userId = 1, ended = false, kept = {}, gained = {}, lost = { loot[1].uid } }
		p = Profile.applyRaidResult(p, result, db)
		valid(p)
		T.eq(#p.overflow, 0)
		T.eq(Profile.canQueue(p), true)
	end)

	-- Two players in raid r1: player 1 carries a sword and arrows, player 2 a longsword and a ring.
	-- `saved` is what the DataStore holds, `live` what the raid server plays on.
	local function raidOf2()
		local s: any = { sword = item(), arrows = item("use_arrows", 30) }
		s.long, s.ring, s.home = item("wpn_longsword"), item("jwl_iron_band"), item()
		s.saved = { owning(1, { s.sword, s.arrows, s.home }), owning(2, { s.long, s.ring }) }
		assert(Ledger.escrow(s.saved[1], "r1", { s.sword.uid, s.arrows.uid }))
		assert(Ledger.escrow(s.saved[2], "r1", { s.long.uid, s.ring.uid }))
		s.raid = Ledger.newRaid("r1", BUDGET)
		s.live = { Profile.snapshot(s.saved[1]), Profile.snapshot(s.saved[2]) }
		assert(Ledger.join(s.raid, s.live[1]))
		assert(Ledger.join(s.raid, s.live[2]))
		return s
	end

	-- Run a ledger call and return each player's result.
	local function track(s: any, call: () -> ()): { any }
		local before = { Profile.snapshot(s.live[1]), Profile.snapshot(s.live[2]) }
		call()
		return {
			Profile.raidResult("r1", before[1], s.live[1]),
			Profile.raidResult("r1", before[2], s.live[2]),
		}
	end

	T.test(
		"raid result: extracted items go to the stash, lost ones leave it, used arrows stay used",
		function()
			local s = raidOf2()
			local found = item("jwl_signet")
			s.live[1].items[s.arrows.uid].quantity = 12
			local plan
			local results = track(s, function()
				local ok, err, order = Ledger.extract(
					s.raid,
					s.live,
					1,
					{ s.sword.uid, s.arrows.uid, s.long.uid },
					{ found }
				)
				assert(ok, err)
				plan = order
			end)
			T.eq(plan[1], 2, "the giver is saved first")
			for _, userId in plan do
				local p, err = Profile.applyRaidResult(s.saved[userId], results[userId], db)
				T.ok(p, err)
				valid(p)
				s.saved[userId] = p
			end
			local a, b = s.saved[1], s.saved[2]
			T.ok(a.items[s.long.uid] and a.items[found.uid] and a.items[s.home.uid])
			T.eq(a.items[s.arrows.uid].quantity, 12)
			T.eq(a.items[s.sword.uid].raid, nil)
			T.eq(a.activeRaid, nil)
			T.eq(b.items[s.long.uid], nil)
			T.eq(b.activeRaid, "r1", "still in the raid")
			-- player 2 dies: the raid closes and takes the rest
			results = track(s, function()
				Ledger.close(s.raid, s.live)
			end)
			local after: any = Profile.applyRaidResult(b, results[2], db)
			valid(after)
			T.eq(Ledger.count(after.items), 0)
			T.eq(after.activeRaid, nil)
		end
	)

	T.test("raid result: applying it twice, or after a crash was recovered, grants nothing", function()
		local s = raidOf2()
		local results = track(s, function()
			assert(Ledger.extract(s.raid, s.live, 1, { s.sword.uid, s.long.uid }, { item("jwl_signet") }))
		end)
		local once: any = Profile.applyRaidResult(s.saved[1], results[1], db)
		T.eq((select(2, Profile.applyRaidResult(once, results[1], db))), "not_in_raid")
		local giver: any = Profile.applyRaidResult(s.saved[2], results[2], db)
		T.eq(dump(Profile.applyRaidResult(giver, results[2], db)), dump(giver), "a giver can be retried")

		local recovered = json(s.saved[1])
		Ledger.recover(recovered, dead)
		T.eq((select(2, Profile.applyRaidResult(recovered, results[1], db))), "not_in_raid")
		-- the giver got their longsword back, so it must not be handed to player 1
		recovered = json(s.saved[2])
		Ledger.recover(recovered, dead)
		T.eq((select(2, Profile.applyRaidResult(recovered, results[2], db))), "not_escrowed")
		T.eq((select(2, Profile.applyRaidResult(s.saved[2], results[1], db))), "wrong_player")
	end)

	T.test("raid result: a crash between the two saves loses the traded item, never copies it", function()
		local s = raidOf2()
		local results = track(s, function()
			assert(Ledger.extract(s.raid, s.live, 1, { s.sword.uid, s.long.uid }, {}))
		end)
		s.saved[2] = Profile.applyRaidResult(s.saved[2], results[2], db) -- saved; then the server dies
		for _, p in s.saved do
			Ledger.recover(p, dead)
			valid(p)
		end
		T.eq(s.saved[1].items[s.long.uid], nil)
		T.eq(s.saved[2].items[s.long.uid], nil)
		T.ok(s.saved[1].items[s.sword.uid], "their own gear came back")
		T.ok(s.saved[2].items[s.ring.uid])
	end)

	T.test("raid result: a left-behind item queued into a new raid cannot also be looted", function()
		local s = raidOf2()
		local results = track(s, function()
			assert(Ledger.extract(s.raid, s.live, 1, { s.arrows.uid }, {}))
		end)
		s.saved[1] = Profile.applyRaidResult(s.saved[1], results[1], db)
		T.eq(s.saved[1].items[s.sword.uid].raid, "r1", "the sword is still lying in the raid")
		T.eq((select(2, Ledger.escrow(s.saved[1], "r2", { s.sword.uid }))), "item_in_raid")
		results = track(s, function()
			assert(Ledger.extract(s.raid, s.live, 2, { s.sword.uid }, {}))
		end)
		s.saved[1] = Profile.applyRaidResult(s.saved[1], results[1], db)
		s.saved[2] = Profile.applyRaidResult(s.saved[2], results[2], db)
		T.eq(s.saved[1].items[s.sword.uid], nil, "gone from the player who left it")
		T.ok(s.saved[2].items[s.sword.uid], "only the looter has it")
	end)

	T.test("raid result: colliding ids and impossible loot are refused whole", function()
		local p = owning(1, { item() })
		p.activeRaid = "r1"
		local own = (next(p.items)) :: any
		local clash, junk = item(), item("wpn_nothing")
		clash.uid = own
		for loot, want in { [clash] = "duplicate_uid", [junk] = "bad_item" } do
			local r: any =
				{ raidId = "r1", userId = 1, ended = true, kept = {}, gained = { item(), loot }, lost = {} }
			local out, err = Profile.applyRaidResult(p, r, db)
			T.eq(out, nil)
			T.eq(err, want)
		end
		T.eq(Ledger.count(p.items), 1)
	end)

	T.test("fuzz 1,000 raids through saved profiles: always valid, no item in two places", function()
		local rng = Rng.new(2026)
		local pool = { "wpn_arming_sword", "jwl_iron_band", "use_arrows", "arm_breastplate", "val_reliquary" }
		local saved: { [number]: any } = {}
		for u = 1, 6 do
			saved[u] = Profile.new(u, db)
		end
		local crashes, trades = 0, 0
		for r = 1, 1000 do
			local raidId = "raid" .. r
			local raid = Ledger.newRaid(raidId, BUDGET)
			local live, world = {}, {}
			for u, p in saved do
				local uids = {}
				for uid in p.items do
					if rng:int(1, 3) == 1 then
						table.insert(uids, uid)
					end
				end
				assert(Ledger.escrow(p, raidId, uids))
				live[u] = Profile.snapshot(p)
				assert(Ledger.join(raid, live[u]))
				for _, uid in uids do
					table.insert(world, uid)
				end
			end
			local crashed = false
			local function commit(before: any, order: { number })
				for _, u in order do
					if rng:int(1, 40) == 1 then
						crashed = true
						crashes += 1
						return
					end
					local result = json(Profile.raidResult(raidId, before[u], live[u]))
					local p, err = Profile.applyRaidResult(saved[u], result, db)
					assert(p, err)
					saved[u] = json(p)
				end
			end
			local function snapshots(): any
				local out = {}
				for u, p in live do
					out[u] = Profile.snapshot(p)
				end
				return out
			end
			for u = 1, 6 do
				if not crashed and rng:int(1, 3) > 1 then
					local carried, minted = {}, {}
					for _ = 1, rng:int(0, math.min(#world, 6)) do
						table.insert(carried, table.remove(world, rng:int(1, #world)))
					end
					for _ = 1, rng:int(0, 3) do
						table.insert(minted, item(pool[rng:int(1, #pool)]))
					end
					local before = snapshots()
					local ok, err, plan = Ledger.extract(raid, live, u, carried, minted)
					assert(ok, err)
					trades += #(plan :: any) - 1
					commit(before, plan :: any)
				end
			end
			if not crashed then
				local before = snapshots()
				Ledger.close(raid, live)
				commit(before, { 1, 2, 3, 4, 5, 6 })
			end
			local owner = {}
			for u, p in saved do
				Ledger.recover(p, dead)
				local ok, err = Profile.validate(p, db)
				assert(ok, err)
				assert(p.activeRaid == nil)
				for uid in p.items do
					assert(owner[uid] == nil, "DUPLICATE " .. uid)
					owner[uid] = u
				end
			end
		end
		T.ok(crashes > 50 and trades > 500, crashes .. " crashes, " .. trades .. " trades")
	end)

	T.test("profile: the largest possible stash and overflow stay under 120 KB as JSON", function()
		-- 1x1 Legendary jewellery with four long affix names and full-length ids in every cell, plus a
		-- full pack and every equipment slot waiting in the overflow
		local names = {}
		for _, a in affixes do
			table.insert(names, a.id)
		end
		table.sort(names, function(a, b)
			return #a > #b
		end)
		local loot = {}
		local count = db.p.stash_w * db.p.stash_h + 36 + 15
		for i = 1, count do
			local it = item("jwl_silver_chain")
			it.uid = string.format("%08x-0000-7000-8000-%012x", i, i)
			it.rarity = 5
			it.affixes = { [names[1]] = 12.75, [names[2]] = 12.75, [names[3]] = 12.75, [names[4]] = 12.75 }
			table.insert(loot, it)
		end
		local p = owning(9007199254740991, loot)
		for _, it in p.items do
			it.raid = "00000000-0000-7000-8000-000000000000"
		end
		-- and everything else as full as validate allows.
		p.settings = Keybinds.save({}, Keybinds.defaults())
		local count2 = 0
		for _ in p.settings do
			count2 += 1
		end
		for i = count2 + 1, db.p.max_settings do
			p.settings["setting_" .. i] = 0.123456
		end
		local function ids(n: number): { string }
			local out = {}
			for i = 1, n do
				table.insert(out, string.format("%08x-0000-7000-8000-%012x", i, i))
			end
			return out
		end
		local picks = {} -- as long as the ids of abilities and talents get
		for i = 1, 20 do
			table.insert(picks, string.format("cle_some_long_talent_%02d", i))
		end
		for classId, class in db.classes do
			local l: any = {
				equipped = {},
				belt = {},
				keys = ids(Profile.MAX_KEYS),
				abilities = ids(class.ability_slots),
				talents = picks,
				ultimate = ids(1)[1],
			}
			for slot in Inventory.SLOTS do
				l.equipped[slot] = ids(1)[1]
			end
			for slot = 1, 5 do
				l.belt[tostring(slot)] = ids(1)[1]
			end
			p.loadouts[classId] = l
			p.classes[classId].learned = picks
		end
		p.lineage = string.rep("x", 100)
		p.looks = ids(16)
		for _, id in ids(100) do
			p.bought.count[id] = 999
		end
		p.contracts.offers, p.contracts.held = ids(Contracts.OFFERS), ids(Contracts.HOLD)
		for _, id in ids(16) do
			p.contracts.rep[id] = 1000000
		end
		for i = 1, 200 do
			p.cosmetics["cos_some_cosmetic_item_" .. i] = true
		end
		valid(p)
		T.eq(#p.overflow, 51)
		local bytes = #serde.encode("json", p)
		T.ok(bytes < 120 * 1024, bytes .. " bytes")
		print(string.format("      largest profile: %.1f KB", bytes / 1024))
	end)
end
