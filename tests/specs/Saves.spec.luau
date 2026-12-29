local serde = require("@lune/serde")
local FakeStore = require("../FakeStore")
local Abilities = require("../../src/shared/Core/Abilities")
local Contracts = require("../../src/shared/Core/Contracts")
local Affixes = require("../../src/shared/Core/Affixes")
local Belt = require("../../src/shared/Core/Belt")
local Carry = require("../../src/shared/Core/Carry")
local Combat = require("../../src/shared/Core/Combat")
local Hub = require("../../src/shared/Core/HubModel")
local Inventory = require("../../src/shared/Core/Inventory")
local Merchant = require("../../src/shared/Core/Merchant")
local Profile = require("../../src/shared/Core/Profile")
local Progression = require("../../src/shared/Core/Progression")
local RaidClaims = require("../../src/shared/Core/RaidClaims")
local Rng = require("../../src/shared/Core/Rng")
local SaveRecord = require("../../src/shared/Core/SaveRecord")
local Saves = require("../../src/shared/Core/Saves")
local G = "../../src/shared/Data/Generated/"
local classRows: any = require(G .. "Classes/Classes")
local rarityRows: any = require(G .. "Items/Rarities")
local affixRows: any = require(G .. "Items/Affixes")
local templates: any = require(G .. "Items/ItemTemplates")
local ruleRows: any = require(G .. "Profile/Rules")
local bagRows: any = require(G .. "Items/Bags")
local carryRows: any = require(G .. "Items/CarryRules")
local townRows: any = require(G .. "Town/TownRules")
local items = Inventory.db(templates, bagRows, carryRows, rarityRows, affixRows)
local pdb = Profile.db(items, ruleRows, classRows, rarityRows)
local hubDb: any = Hub.db(
	pdb,
	Progression.db(
		require(G .. "Classes/XpRules") :: any,
		require(G .. "Classes/XpCurve") :: any,
		classRows,
		require(G .. "Enemies/Enemies") :: any,
		Abilities.rules(
			require(G .. "Classes/Abilities") :: any,
			require(G .. "Classes/Effects") :: any,
			require(G .. "Classes/Talents") :: any,
			require(G .. "Classes/TalentEffects") :: any,
			require(G .. "Classes/ClassRules") :: any,
			Combat.rules(require(G .. "Combat/CombatRules") :: any, require(G .. "Combat/Attacks") :: any)
		)
	),
	classRows,
	rarityRows,
	affixRows,
	townRows
)
local shop = Merchant.db(
	pdb,
	Affixes.db(affixRows, rarityRows),
	templates,
	require(G .. "Loot/Families") :: any,
	require(G .. "Town/Merchants") :: any,
	require(G .. "Town/Stock") :: any,
	townRows,
	Contracts.db(
		require(G .. "Town/Contracts") :: any,
		require(G .. "Town/Guilds") :: any,
		require(G .. "Town/GuildRanks") :: any,
		require(G .. "Town/Quests") :: any
	)
)

local made = 0
local function uid(): string
	made += 1
	return "s" .. made
end

local function never(): boolean
	return false
end

-- A server as Services/RaidPlayers and SaveService run it: the same calls in the same order.
local function newServer(sim: any): any
	local env: Saves.Env = {
		players = sim:store("p/"),
		raids = sim:store("r/"),
		deals = sim:store("d/"),
		now = function()
			return math.floor(sim.t)
		end,
		wait = function(s)
			sim:wait(s)
		end,
		newId = uid,
		log = function() end,
		db = pdb,
	}
	local s: any = { env = env, dead = false, here = {}, floor = { items = {} } }

	function s.save(p: any): boolean
		local claims, out = p.claims, p.hub.profile.activeRaid == nil
		local ok = Saves.save(env, p.visit, Hub.save(p.hub))
		if ok and claims and out then
			RaidClaims.settled(claims, p.id)
		end
		return ok
	end
	function s.join(id: number): (any, string?)
		local visit, why = Saves.open(env, id, never)
		if visit == nil then
			return nil, why
		end
		local hub = if visit.new then Carry.new(id, "warrior", hubDb) else Hub.open(visit.profile, hubDb)
		local p = { id = id, visit = visit, hub = hub, state = "town", inv = nil :: any, claims = nil :: any }
		s.here[id] = p
		return p, nil
	end
	function s.enter(p: any): boolean
		s.claims = s.claims or RaidClaims.new(uid())
		local before = p.hub
		local hub: any, inv: any = Carry.enter(before, s.claims.raidId, {}, hubDb, uid)
		p.hub, p.claims = hub, s.claims
		if not s.save(p) then
			p.hub = before
			return false
		end
		RaidClaims.enter(s.claims, p.id, hub.profile.items, inv)
		p.inv, p.state = inv, "alive"
		return true
	end
	-- One raid at a time: the next one starts with a clean floor once everybody is out (MatchService).
	function s.match(players: { any })
		for _, p in s.here do
			if p.state ~= "town" or p.busy then
				return
			end
		end
		s.claims, s.floor = RaidClaims.new(uid()), { items = {} }
		for _, p in players do
			p.busy = true
			sim:spawn(s, function()
				s.enter(p)
				p.busy = false
			end)
		end
	end
	local function settle(p: any, inv: any)
		p.hub = assert(Carry.leave(p.hub, inv, hubDb, shop))
		p.inv, p.state = nil, "town"
		sim:spawn(s, function()
			s.save(p)
		end)
	end
	function s.die(p: any)
		for _, it in Inventory.toBody(p.inv).items do
			table.insert(s.floor.items, it)
		end
		settle(p, nil)
	end
	function s.extract(p: any)
		p.state = "extracted"
		local need = RaidClaims.need(p.claims, p.id, p.inv)
		if need then
			local refused = Saves.claim(env, p.claims.raidId, need)
			RaidClaims.drop(p.claims, p.inv, need, refused)
			RaidClaims.granted(p.claims, need, refused)
		end
		settle(p, p.inv)
	end
	-- `closed`: the server closes under them
	function s.leave(p: any, closed: boolean): boolean
		s.here[p.id] = nil
		while p.state == "extracted" do
			sim:wait(0.05)
		end
		if p.hub.profile.activeRaid then
			if closed then
				local left = p.claims.left
				local back = Profile.returnFromRaid(p.hub.profile, pdb, p.hub.profile.activeRaid, left)
				p.hub = Hub.withProfile(p.hub, back, hubDb)
			else
				p.hub = assert(Carry.leave(p.hub, nil, hubDb, shop))
			end
		end
		p.state = "gone"
		local by = sim.t + 150
		local ok = Saves.close(env, p.visit, Hub.save(p.hub), function()
			return sim.t > by
		end)
		if ok and p.claims then
			RaidClaims.settled(p.claims, p.id)
		end
		return ok
	end
	return s
end

local function calm(seed: number?): any
	local rng = Rng.new(seed or 1)
	return FakeStore.new(function(a, b)
		return Rng.int(rng, a, b)
	end)
end

-- Run something on a server to its end.
local function on(sim: any, server: any, fn: () -> ())
	local done = false
	sim:spawn(server, function()
		fn()
		done = true
	end)
	sim:run()
	assert(done or server.dead, "it never ended")
end

local function give(p: any, templateId: string, quantity: number?): string
	local before = p.hub.profile
	local after: any = assert(
		Profile.trade(
			before,
			pdb,
			{ gold = 0, give = { { templateId = templateId, rarity = 1, quantity = quantity or 1 } } },
			uid
		)
	)
	p.hub = Hub.withProfile(p.hub, after, hubDb)
	for id in after.items do
		if before.items[id] == nil then
			return id
		end
	end
	error("nothing new")
end

local function wear(p: any, id: string)
	p.hub = assert(Hub.equip(p.hub, id, nil, hubDb))
end

local function belt(p: any, id: string)
	p.hub = assert(Hub.toBelt(p.hub, id, 1, uid(), hubDb))
end

-- Every item as it would be if everyone came back later, on a new server.
local function later(sim: any, ids: { number }): (any, { [string]: number }, { [string]: number })
	sim.failPct, sim.down = 0, false
	sim:run()
	sim.t += 1000
	local server = newServer(sim)
	local owners: { [string]: number } = {}
	local units: { [string]: number } = {}
	on(sim, server, function()
		for _, id in ids do
			local p, why = server.join(id)
			assert(p, why)
			assert(p.hub.profile.activeRaid == nil, "still in a raid")
			for key, it in p.hub.profile.items do
				assert(owners[key] == nil, "in two places: " .. key)
				assert(it.raid == nil, "still marked")
				owners[key] = id
				units[it.templateId] = (units[it.templateId] or 0) + it.quantity
			end
			assert(Profile.validate(Hub.save(p.hub), pdb))
		end
	end)
	return server, owners, units
end

-- Two players in a raid: 1 has a sword and bandages on the belt, 2 has an axe.
local function duel(sim: any): (any, any, any, string, string)
	local server = newServer(sim)
	local a: any, b: any
	local sword, bandage = "", ""
	on(sim, server, function()
		a, b = server.join(1), server.join(2)
		sword, bandage = give(a, "wpn_longsword"), give(a, "use_bandage", 3)
		wear(a, sword)
		belt(a, bandage)
		wear(b, give(b, "wpn_arming_sword"))
		assert(server.enter(a) and server.enter(b))
	end)
	return server, a, b, sword, bandage
end

-- 1 drops the sword, still alive, and 2 picks it up.
local function handOver(server: any, a: any, b: any, id: string)
	local it = a.inv.equipped.primary
	assert(it.uid == id)
	a.inv.equipped.primary = nil
	server.floor.items = { it }
	assert(Inventory.lootFrom(b.inv, server.floor, id))
end

return function(T)
	T.test("saves: levels, gold, gear, talents and keys are back on the next visit", function()
		local sim = calm()
		local server = newServer(sim)
		on(sim, server, function()
			local p = server.join(1)
			T.eq(p.visit.new, true)
			local sword = give(p, "wpn_longsword")
			wear(p, sword)
			p.hub.profile.gold = 321
			p.hub.profile.classes.warrior = { level = 4, xp = 7, learned = { "war_war_cry" } }
			p.hub.profile.settings = { key_pc_dodge = "V" }
			T.eq(server.leave(p, false), true)
			local again = server.join(1)
			T.eq(again.visit.new, false)
			T.eq(again.hub.profile.gold, 321)
			T.eq(again.hub.profile.classes.warrior.level, 4)
			T.eq(again.hub.profile.classes.warrior.learned[1], "war_war_cry")
			T.eq(again.hub.profile.settings.key_pc_dodge, "V")
			T.eq(again.hub.loadouts.warrior.equipped.primary, sword)
		end)
	end)

	T.test("saves: a second server waits for the first to let go, and gets its last save", function()
		local sim = calm()
		local one, two = newServer(sim), newServer(sim)
		local p: any, q: any
		on(sim, one, function()
			p = one.join(1)
		end)
		local start = sim.t
		sim:spawn(two, function()
			q = two.join(1)
		end)
		sim:run(20)
		T.eq(q, nil, "the first server still has it")
		sim:spawn(one, function()
			p.hub.profile.gold = 50
			one.leave(p, false)
		end)
		sim:run()
		T.eq(q.hub.profile.gold, 50)
		T.ok(sim.t - start < 40, "and it doesn't wait for the lock to run out")
	end)

	T.test("saves: after a crash the lock runs out, and the old server can't save any more", function()
		local sim = calm()
		local one, two = newServer(sim), newServer(sim)
		local p: any, q: any
		on(sim, one, function()
			p = one.join(1)
			p.hub.profile.gold = 10
			one.save(p)
		end)
		on(sim, two, function()
			q = two.join(1)
			T.eq(q.hub.profile.gold, 10)
			q.hub.profile.gold = 20
			T.eq(two.save(q), true)
		end)
		on(sim, one, function()
			p.hub.profile.gold = 99999 -- it was only slow, not dead
			T.eq(one.save(p), false)
			T.eq(p.visit.state, "lost")
			T.eq(one.leave(p, false), false)
		end)
		T.eq(sim:read("p/player_1").profile.gold, 20)
	end)

	T.test("saves: someone who can't be loaded is sent away and nothing is written over", function()
		local sim = calm()
		local server = newServer(sim)
		local function refused(value: any, want: string)
			sim:put("p/player_1", value)
			on(sim, server, function()
				local p, why = server.join(1)
				T.eq(p, nil)
				T.eq(why, want)
			end)
			local now = sim:read("p/player_1")
			T.eq(now.lock, nil, want .. " leaves no lock")
			T.eq(serde.encode("json", now.profile), serde.encode("json", value.profile), want)
		end
		local newer: any = Profile.new(1, pdb)
		newer.version += 1
		refused({ format = 1, profile = newer }, "newer")
		refused({ format = 1, profile = { version = "x" } }, "broken")
		refused({ format = 1, profile = Profile.new(2, pdb) }, "broken") -- someone else's
		sim.down = true
		on(sim, server, function()
			T.eq(select(2, server.join(3)), "unavailable")
		end)
		sim.down = false
	end)

	T.test("saves: a save that arrived although it seemed to fail counts, also the last one", function()
		local sim = calm()
		local server = newServer(sim)
		local real, lies = server.env.players.update, 0
		server.env.players.update = function(key, change)
			local ok = real(key, change)
			if lies > 0 then
				lies -= 1
				return false
			end
			return ok
		end
		on(sim, server, function()
			lies = 1
			local p = server.join(1)
			p.hub.profile.gold = 5
			lies = 2
			T.eq(server.save(p), true)
			p.hub.profile.gold = 6
			lies = 1
			T.eq(server.leave(p, false), true)
		end)
		T.eq(sim:read("p/player_1").profile.gold, 6)
		T.eq(sim:read("p/player_1").lock, nil)
	end)

	T.test("saves: calls made while one is under way still save the newest state", function()
		local sim = calm()
		local server = newServer(sim)
		local p: any
		on(sim, server, function()
			p = server.join(1)
		end)
		local good = 0
		for gold = 1, 5 do
			sim:spawn(server, function()
				p.hub = table.clone(p.hub)
				p.hub.profile = table.clone(p.hub.profile)
				p.hub.profile.gold = gold
				local ok = server.save(p)
				good += if ok then 1 else 0
			end)
		end
		sim:run()
		T.eq(good, 5)
		T.eq(sim:read("p/player_1").profile.gold, 5)
		T.ok(sim.writes <= 4, "in fewer writes: " .. sim.writes)
	end)

	T.test("saves: a raid that crashes gives back what went in, still worn, and nothing else", function()
		local sim = calm()
		local server, a, _, sword = duel(sim)
		a.inv.equipped.primary.wear = 3
		Inventory.addToBag(a.inv, { uid = "found", templateId = "arm_hauberk", rarity = 1, quantity = 1 })
		server.dead = true
		local after, owners, units = later(sim, { 1, 2 })
		T.eq(owners[sword], 1)
		T.eq(owners.found, nil)
		T.eq(units.use_bandage, 3)
		T.eq(after.here[1].hub.loadouts.warrior.equipped.primary, sword)
		T.ok(after.here[1].hub.loadouts.warrior.belt["1"], "the belt too")
	end)

	T.test("saves: a server that closes gives everyone their own things back", function()
		local sim = calm()
		local server, a, b, sword = duel(sim)
		for _, p in { a, b } do
			sim:spawn(server, function()
				server.leave(p, true)
			end)
		end
		sim:run(20)
		T.eq(sim:read("p/player_1").lock, nil, "in time")
		local _, owners, units = later(sim, { 1, 2 })
		T.eq(owners[sword], 1)
		T.eq(units.use_bandage, 3)
		T.eq(units.wpn_arming_sword, 1)
	end)

	T.test("saves: leaving in the middle of a raid loses what was taken along", function()
		local sim = calm()
		local server, a, _, sword = duel(sim)
		on(sim, server, function()
			server.leave(a, false)
		end)
		local _, owners = later(sim, { 1, 2 })
		T.eq(owners[sword], nil)
	end)

	T.test("saves: a sword carried out by another player never comes back to a crashed owner", function()
		local sim = calm()
		local server, a, b, sword = duel(sim)
		handOver(server, a, b, sword)
		on(sim, server, function()
			server.extract(b)
		end)
		server.dead = true -- 1 is still in the raid
		local _, owners, units = later(sim, { 1, 2 })
		T.eq(owners[sword], 2)
		T.eq(units.use_bandage, 3, "the rest does come back")
	end)

	T.test("saves: bandages poured into another player's stack are not doubled by a crash", function()
		local sim = calm()
		local server, a, b, _, bandage = duel(sim)
		local mine = { uid = uid(), templateId = "use_bandage", rarity = 1, quantity = 1 }
		Inventory.addToBag(b.inv, mine)
		server.floor.items = { a.inv.belt[1] }
		a.inv.belt[1] = nil
		T.ok(Inventory.lootFrom(b.inv, server.floor, bandage))
		on(sim, server, function()
			server.extract(b)
		end)
		server.dead = true
		local _, _, units = later(sim, { 1, 2 })
		T.eq(units.use_bandage, 4)
	end)

	T.test("saves: if the owner got it back first, the other player goes without", function()
		local sim = calm()
		local server, a, b, sword, bandage = duel(sim)
		local mine = { uid = uid(), templateId = "use_bandage", rarity = 1, quantity = 1 }
		Inventory.addToBag(b.inv, mine)
		handOver(server, a, b, sword)
		server.floor.items = { a.inv.belt[1] }
		a.inv.belt[1] = nil
		T.ok(Inventory.lootFrom(b.inv, server.floor, bandage))
		-- the first server is cut off from the stores for a while; 1 has gone to another one
		sim.t += 200
		local other = newServer(sim)
		on(sim, other, function()
			T.eq(other.join(1).hub.profile.items[sword].raid, nil)
		end)
		on(sim, server, function()
			server.extract(b)
			server.leave(b, false)
		end)
		on(sim, other, function()
			other.leave(other.here[1], false)
		end)
		local _, owners, units = later(sim, { 1, 2 })
		T.eq(owners[sword], 1)
		T.eq(units.use_bandage, 4)
	end)

	T.test(
		"saves: with the stores down, nobody enters a raid and nothing of others is carried out",
		function()
			local sim = calm()
			local server, a, b, sword = duel(sim)
			handOver(server, a, b, sword)
			sim.down = true
			on(sim, server, function()
				server.extract(b)
				T.eq(b.hub.profile.items[sword], nil)
				T.ok(next(b.hub.profile.items), "their own things are still theirs")
				T.eq(server.enter(b), false)
				T.eq(b.hub.profile.activeRaid, nil)
			end)
			server.dead = true
			later(sim, { 1, 2 })
		end
	)

	T.test("saves: looting a dead player whose loss is not saved yet, then a crash", function()
		local sim = calm()
		local server, a, b, sword = duel(sim)
		local real = server.env.players.update
		server.env.players.update = function(key, change)
			return key ~= "player_1" and real(key, change) -- their save never arrives
		end
		on(sim, server, function()
			server.die(a)
		end)
		T.ok(Inventory.lootFrom(b.inv, server.floor, sword))
		on(sim, server, function()
			server.extract(b)
		end)
		server.dead = true
		local _, owners = later(sim, { 1, 2 })
		T.eq(owners[sword], 2)
	end)

	T.test("saves: looting someone whose loss is saved asks for nothing", function()
		local sim = calm()
		local server, a, b, sword = duel(sim)
		on(sim, server, function()
			server.die(a)
		end)
		T.ok(Inventory.lootFrom(b.inv, server.floor, sword))
		T.eq(RaidClaims.need(b.claims, 2, b.inv), nil)
		on(sim, server, function()
			server.extract(b)
		end)
		T.eq(RaidClaims.done(server.claims), true)
		T.eq(sim:read("r/raid_" .. server.claims.raidId), nil)
	end)

	T.test("saves: a player sent to the raid's own server arrives with the marks", function()
		local sim = calm()
		local town, raid = newServer(sim), newServer(sim)
		on(sim, town, function()
			local p = town.join(1)
			local sword = give(p, "wpn_longsword")
			wear(p, sword)
			p.hub = assert(Carry.enter(p.hub, "match", {}, hubDb, uid))
			T.eq(Saves.close(town.env, p.visit, Hub.save(p.hub), never), true)
			local visit: any = Saves.open(raid.env, 1, never, "match")
			T.eq(visit.profile.activeRaid, "match")
			T.eq(visit.profile.items[sword].raid, "match")
			T.eq(visit.profile.loadouts.warrior.equipped.primary, sword)
			T.eq(Saves.close(raid.env, visit, visit.profile, never), true)
			-- never got there: the village gives it back
			local back = town.join(1)
			T.eq(back.hub.profile.activeRaid, nil)
			T.eq(back.hub.profile.items[sword].raid, nil)
		end)
	end)

	T.test("saves: an item the game no longer knows waits aside and returns when it does", function()
		local sim = calm()
		local server = newServer(sim)
		local p: any = Profile.new(1, pdb)
		p.items.old = { uid = "old", templateId = "wpn_removed", rarity = 1, quantity = 1 }
		p.items.ok = { uid = "ok", templateId = "wpn_longsword", rarity = 1, quantity = 1 }
		p.stash.old = { x = 1, y = 1, rotated = false }
		p.stash.ok = { x = 1, y = 1, rotated = false }
		p.classes.bard = { level = 3, xp = 0, learned = {} }
		p.classes.mage = nil
		p.gold = -5
		sim:put("p/player_1", { format = 1, profile = p })
		on(sim, server, function()
			local v = server.join(1)
			T.ok(v.hub.profile.items.ok)
			T.eq(v.hub.profile.items.old, nil)
			T.eq(v.hub.profile.classes.mage.level, 1, "a class added since")
			T.eq(v.hub.profile.gold, 0)
			server.leave(v, false)
		end)
		local kept = sim:read("p/player_1").aside
		T.eq(#kept, 3)
		-- the next version has it again
		local more = table.clone(templates)
		local again = table.clone(items.templates.wpn_longsword)
		again.id = "wpn_removed"
		table.insert(more, again)
		local db2 = Profile.db(
			Inventory.db(more, bagRows, carryRows, rarityRows, affixRows),
			ruleRows,
			classRows,
			rarityRows
		)
		local back: any, aside = Profile.repair(sim:read("p/player_1").profile, db2, kept)
		T.ok(back.items.old)
		T.eq(#aside, 2)
	end)

	T.test("repair: smaller stacks, a smaller stash and lower limits lose nothing", function()
		local p: any = Profile.new(1, pdb)
		local give2 = {
			{ templateId = "use_bandage", rarity = 1, quantity = items.templates.use_bandage.stack_max },
			{ templateId = "wpn_longsword", rarity = 1, quantity = 1 },
			{ templateId = "arm_hauberk", rarity = 1, quantity = 1 },
		}
		p = assert(Profile.trade(p, pdb, { gold = 0, give = give2 }, uid))
		local small = table.clone(pdb)
		small.p = table.clone(pdb.p)
		small.p.stash_w, small.p.stash_h = 3, 4
		small.items = table.clone(items)
		small.items.templates = table.clone(items.templates)
		small.items.templates.use_bandage = table.clone(items.templates.use_bandage)
		small.items.templates.use_bandage.stack_max = 2
		local out: any, aside = Profile.repair(p, small, nil)
		T.eq(select(2, Profile.validate(out, small)), nil)
		T.eq(#aside, 0)
		local units = 0
		for _, it in out.items do
			units += if it.templateId == "use_bandage" then it.quantity else 0
		end
		T.eq(units, items.templates.use_bandage.stack_max)
		T.ok(#out.overflow > 0)
		-- and a healthy profile isn't touched
		local same: any, none = Profile.repair(p, pdb, nil)
		T.eq(#none, 0)
		for id, spot in p.stash do
			T.eq(same.stash[id].x, spot.x)
			T.eq(same.stash[id].y, spot.y)
		end
	end)

	T.test("save record: claims and returns can be repeated, and the first one wins", function()
		local r: any = SaveRecord.claim(nil, { a = 0, b = 2 })
		local r2, refused = SaveRecord.claim(r, { a = 0, b = 2 })
		T.eq(next(refused), nil)
		local r3, left = SaveRecord.takeBack(r2, { "a", "b", "c" })
		T.eq(left.a, 0)
		T.eq(left.b, 2)
		T.eq(left.c, nil)
		local _, again = SaveRecord.takeBack(r3, { "a", "b", "c" })
		T.eq(again.b, 2)
		local _, no = SaveRecord.claim(r3, { c = 0 })
		T.eq(no.c, true)
	end)

	-- Three players on two servers do random things while requests fail and servers crash or close.
	T.test(
		"fuzz 600 stories of crashes, closing servers and failing saves: nothing is ever in two places",
		function()
			local kept, lost = 0, 0
			for seed = 1, 600 do
				local rng = Rng.new(seed)
				local function pick(a: number, b: number): number
					return Rng.int(rng, a, b)
				end
				local sim = FakeStore.new(pick)
				sim.failPct = ({ 0, 10, 40 })[seed % 3 + 1]
				local servers = { newServer(sim), newServer(sim) }
				local ids = { 1, 2, 3 }
				local units: { [string]: number } = {}
				local first = newServer(sim)
				local failPct = sim.failPct
				sim.failPct = 0
				on(sim, first, function()
					for _, id in ids do
						local p = first.join(id)
						wear(p, give(p, "wpn_longsword"))
						belt(p, give(p, "use_bandage", 3))
						first.leave(p, false)
					end
				end)
				sim.failPct = failPct
				units.wpn_longsword, units.use_bandage = 3, 9
				for _, id in ids do
					local at = servers[if pick(1, 5) == 1 then 2 else 1]
					sim:spawn(at, function()
						at.join(id)
					end)
				end
				sim:run(5)
				for _ = 1, 40 do
					local n = if pick(1, 4) == 1 then 2 else 1
					local s = servers[n]
					local here = {}
					for _, id in ids do
						if s.here[id] then
							table.insert(here, s.here[id])
						end
					end
					local p = if #here > 0 then here[pick(1, #here)] else nil
					local dice = pick(1, 100)
					if dice <= 3 then
						s.dead = true
						servers[n] = newServer(sim)
					elseif dice <= 6 then
						for _, q in here do
							sim:spawn(s, function()
								s.leave(q, true)
							end)
						end
						local old = s
						servers[n] = newServer(sim)
						sim:run(pick(1, 28))
						old.dead = true
					elseif dice <= 7 then
						sim.down = not sim.down
					elseif dice <= 9 then
						s.cut = not s.cut
					elseif p == nil then
						-- someone who is nowhere joins
						local id = pick(1, 3)
						if not servers[1].here[id] and not servers[2].here[id] then
							sim:spawn(s, function()
								if s.here[id] == nil then
									s.join(id)
								end
							end)
						end
					elseif p.state == "town" and p.visit.state == "open" and not p.busy then
						if dice <= 80 then
							s.match(here)
						elseif dice <= 90 then
							sim:spawn(s, function()
								s.save(p)
							end)
						else
							sim:spawn(s, function()
								s.leave(p, false)
							end)
						end
					elseif p.state == "alive" and not p.busy then
						if dice <= 20 then
							s.die(p)
						elseif dice <= 32 then
							sim:spawn(s, function()
								s.extract(p)
							end)
						elseif dice <= 36 then
							sim:spawn(s, function()
								s.leave(p, false)
							end)
						elseif dice <= 60 then
							for _, it in Inventory.allItems(p.inv) do
								if pick(1, 2) == 1 then
									Inventory.removeFromBag(p.inv, it.uid)
									for _, places in { p.inv.equipped :: any, p.inv.belt :: any } do
										for slot, x in places do
											if x == it then
												places[slot] = nil
											end
										end
									end
									table.insert(s.floor.items, it)
								end
							end
						elseif dice <= 88 then
							for _, it in table.clone(s.floor.items) do
								Inventory.lootFrom(p.inv, s.floor, it.uid)
							end
						elseif dice <= 94 then
							for _, it in Inventory.bagItems(p.inv) do
								if it.templateId == "use_bandage" then
									Belt.fromBag(p.inv, it.uid, pick(1, 5), uid())
								end
							end
						else
							Belt.toBag(p.inv, 1)
						end
					end
					sim:run(pick(0, 60) / 10)
					if pick(1, 12) == 1 then
						sim:run(200)
					end
				end
				for _, s in servers do
					if pick(1, 2) == 1 then
						s.dead = true
					else
						for _, p in s.here do
							sim:spawn(s, function()
								s.leave(p, pick(1, 2) == 1)
							end)
						end
					end
				end
				local ok, _, owners, now = pcall(later, sim, ids)
				T.ok(ok, `story {seed}: {_}`)
				for kind, n in now do
					T.ok(n <= units[kind], `story {seed}: {n} of {units[kind]} {kind}`)
				end
				for _ in owners do
					kept += 1
				end
				lost += 9 - (now.use_bandage or 0)
			end
			T.ok(kept > 600 and lost > 600, `the stories keep and lose things: {kept}, {lost}`)
		end
	)
end
