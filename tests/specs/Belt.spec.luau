local Belt = require("../../src/shared/Core/Belt")
local Inventory = require("../../src/shared/Core/Inventory")
local Keyring = require("../../src/shared/Core/Keyring")
local Ledger = require("../../src/shared/Core/RaidLedger")
local Profile = require("../../src/shared/Core/Profile")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/"
local classRows = require(G .. "Classes/Classes")
local db = Inventory.db(
	require(G .. "Items/ItemTemplates"),
	require(G .. "Items/Bags"),
	require(G .. "Items/CarryRules")
)
local locks = Keyring.locks(require(G .. "World/Locks"))
local profileDb = Profile.db(db, require(G .. "Profile/Rules"), classRows, require(G .. "Items/Rarities"))

local n = 0
local function newUid(): string
	n += 1
	return "u" .. n
end

local function item(templateId: string, qty: number?): any
	return { uid = newUid(), templateId = templateId, rarity = 1, quantity = qty or 1 }
end

local function inventory(...: any): any
	local inv = Inventory.new(db, classRows[1])
	for _, it in { ... } do
		assert(Inventory.addToBag(inv, it))
	end
	return inv
end

local function units(inv: any, templateId: string): number
	local total = 0
	for _, it in Inventory.allItems(inv) do
		total += if it.templateId == templateId then it.quantity else 0
	end
	return total
end

return function(T)
	-- Belt -----------------------------------------------------------------------------------------

	T.test("belt: a stack moves over, and a bigger one is split under a new uid", function()
		local two, five = item("use_healing_draught", 2), item("use_bandage", 5)
		local inv = inventory(two, five)
		T.ok(Belt.fromBag(inv, two.uid, 1, "x1"))
		T.eq(inv.belt[1], two)
		T.eq(inv.bag.placed[two.uid], nil, "out of the bag")
		T.ok(Belt.fromBag(inv, five.uid, 2, "x2"))
		T.eq(inv.belt[2].uid, "x2")
		T.eq(inv.belt[2].quantity, 3)
		T.eq(five.quantity, 2)
		T.ok(inv.bag.placed[five.uid], "the rest stays")
		T.eq(units(inv, "use_bandage"), 5)
	end)

	T.test("belt: one kind per slot, up to its belt stack", function()
		local inv = inventory(item("use_bandage", 5), item("use_antidote", 1), item("use_lockpick", 1))
		local uid = {}
		for u, p in inv.bag.placed do
			uid[p.item.templateId] = u
		end
		local function why(u: string, slot: any): string?
			return (select(2, Belt.fromBag(inv, u, slot, newUid())))
		end
		T.eq(why(uid.use_lockpick, 1), "not_a_belt_item")
		for _, slot in { 0, 6, 1.5 } do
			T.eq(why(uid.use_bandage, slot), "unknown_slot")
		end
		T.eq(why("nope", 1), "not_in_bag")
		T.eq(why(uid.use_antidote, 1), nil)
		T.eq(why(uid.use_bandage, 1), "slot_taken")
		T.eq(why(uid.use_bandage, 2), nil)
		T.eq(why(uid.use_bandage, 2), "slot_full")
		Belt.use(inv, 2)
		T.eq(why(uid.use_bandage, 2), nil, "tops up")
		T.eq(inv.belt[2].quantity, 3)
		T.eq(inv.bag.placed[uid.use_bandage].item.quantity, 1)
		T.eq(units(inv, "use_bandage"), 4)
	end)

	T.test("belt: moving between slots swaps, or tops up the same kind", function()
		local a, b, c = item("use_bandage", 2), item("use_antidote", 1), item("use_bandage", 2)
		local inv = inventory()
		inv.belt = { a, b, c }
		T.ok(Belt.move(inv, 1, 2))
		T.eq(inv.belt[1], b)
		T.eq(inv.belt[2], a)
		T.ok(Belt.move(inv, 2, 3))
		T.eq(inv.belt[3].quantity, 3)
		T.eq(inv.belt[2].quantity, 1)
		T.ok(Belt.move(inv, 2, 5))
		T.eq(inv.belt[2], nil)
		T.eq(inv.belt[5].quantity, 1)
		T.ok(Belt.move(inv, 5, 5))
		T.eq((select(2, Belt.move(inv, 2, 1))), "empty_slot")
		T.eq((select(2, Belt.move(inv, 1, 9))), "unknown_slot")
	end)

	T.test("belt: back to the bag only if there is room", function()
		local inv = inventory()
		inv.bag = Inventory.grid.new(4, 2) -- two caps fill it
		for _ = 1, 2 do
			T.ok(Inventory.addToBag(inv, item("arm_leather_cap")))
		end
		inv.belt[1] = item("use_antidote", 1)
		T.eq((select(2, Belt.toBag(inv, 1))), "bag_full")
		T.ok(inv.belt[1])
		for uid in inv.bag.placed do
			Inventory.removeFromBag(inv, uid)
			break
		end
		T.ok(Belt.toBag(inv, 1))
		T.eq(inv.belt[1], nil)
		T.eq(units(inv, "use_antidote"), 1)
		T.eq((select(2, Belt.toBag(inv, 1))), "empty_slot")
	end)

	T.test("belt: using the last one empties the slot", function()
		local inv = inventory()
		inv.belt[3] = item("use_healing_draught", 2)
		T.eq((Belt.use(inv, 3) :: any).templateId, "use_healing_draught")
		T.ok(inv.belt[3])
		T.eq((Belt.use(inv, 3) :: any).quantity, 0)
		T.eq(inv.belt[3], nil)
		T.eq((select(2, Belt.use(inv, 3))), "empty_slot")
	end)

	T.test("belt and keyring weigh something and drop with the body", function()
		local inv = inventory()
		local before = Inventory.stats(inv).weightKg
		inv.belt[1] = item("use_healing_draught", 2)
		T.ok(Inventory.addToBag(inv, item("use_door_key")))
		T.eq(next(inv.bag.placed), nil, "a key takes no bag space")
		T.ok(math.abs(Inventory.stats(inv).weightKg - before - 0.7) < 1e-9)
		local body = Inventory.toBody(inv)
		T.eq(#body.items, 2)
		T.eq(#Inventory.allItems(inv), 0)
		for _, it in table.clone(body.items) do
			T.ok(Inventory.lootFrom(inv, body, it.uid))
		end
		T.eq(#body.items, 0)
		T.ok(next(inv.keys), "a looted key goes on the keyring")
	end)

	-- Keyring --------------------------------------------------------------------------------------

	T.test("keyring: the right key opens a lock, and breaks if it is single use", function()
		local inv = inventory(item("use_chest_key"), item("use_chest_key"), item("use_door_key"))
		T.eq((select(3, Keyring.open(inv, locks, "lock_sealed_gate"))), "no_key")
		T.eq((select(3, Keyring.open(inv, locks, "lock_nothing"))), "unknown_lock")
		local first = Keyring.find(inv.keys, locks, "lock_chest")
		local key, broke = Keyring.open(inv, locks, "lock_chest")
		T.eq(key, first)
		T.eq(broke, true)
		T.eq((key :: any).quantity, 0)
		T.ok(Keyring.open(inv, locks, "lock_chest"), "the second one")
		T.eq((select(3, Keyring.open(inv, locks, "lock_chest"))), "no_key")
		for _ = 1, 3 do
			key, broke = Keyring.open(inv, locks, "lock_door")
			T.ok(key)
			T.eq(broke, false, "the door key lasts")
		end
	end)

	T.test("keyring: a key can be dropped on the floor", function()
		local key = item("use_gate_key")
		local inv = inventory(key)
		local floor = { items = {} }
		T.ok(Inventory.dropTo(inv, floor, key.uid))
		T.eq(floor.items[1], key)
		T.eq(next(inv.keys), nil)
	end)

	T.test("bags: the frame holds the most and every bag beats pockets", function()
		local pockets = db.carry.pocket_w * db.carry.pocket_h
		for id, bag in db.bags do
			local cells = bag.cap_w * bag.cap_h
			T.ok(cells > pockets, id)
			T.ok(id == "bag_frame" or cells < db.bags.bag_frame.cap_w * db.bags.bag_frame.cap_h, id)
			T.ok(bag.craft == 1 or bag.buy == 1, id)
		end
	end)

	-- Ledger ---------------------------------------------------------------------------------------

	-- Two players in a raid. The inventories hold the very items in the live profiles, as on the server.
	local function raidOf(items: { { any } }): any
		local s: any =
			{ raid = Ledger.newRaid("r1", { [0] = 99, [1] = 99 }), live = {}, saved = {}, inv = {} }
		for id, list in items do
			local p = Profile.new(id, profileDb)
			p.activeRaid = "setup"
			local gained =
				{ raidId = "setup", userId = id, ended = true, kept = {}, gained = list, lost = {} }
			local owned: any = assert(Profile.applyRaidResult(p, gained, profileDb))
			local uids = {}
			for uid in owned.items do
				table.insert(uids, uid)
			end
			assert(Ledger.escrow(owned, "r1", uids))
			s.saved[id] = owned
			s.live[id] = Profile.snapshot(owned)
			assert(Ledger.join(s.raid, s.live[id]))
			s.inv[id] = inventory()
			s.inv[id].hooks = {
				merged = function(from, to)
					Ledger.merged(s.raid, s.live, from, to)
				end,
				split = function(from, new)
					assert(Ledger.split(s.raid, s.live, from, new))
				end,
			}
			-- With the hooks set first: starting stacks may merge on the way in.
			for _, it in table.clone(s.live[id].items) do
				assert(Inventory.addToBag(s.inv[id], it))
			end
		end
		return s
	end

	-- Extract one player with all they carry, and save in the order the ledger asks for. Stop after
	-- `saves` saves, as a crash would.
	local function extract(s: any, id: number, saves: number?): { number }
		local before = {}
		for u, p in s.last or s.saved do
			before[u] = Profile.snapshot(p)
		end
		local carried, minted = {}, {}
		for _, it in Inventory.allItems(s.inv[id]) do
			if s.raid.owners[it.uid] then
				table.insert(carried, it.uid)
			else
				table.insert(minted, it)
			end
		end
		local ok, err, plan = Ledger.extract(s.raid, s.live, id, carried, minted)
		assert(ok, err)
		for i, u in plan :: any do
			if saves and i > saves then
				break
			end
			local result = Profile.raidResult("r1", before[u], s.live[u])
			local p, why = Profile.applyRaidResult(s.saved[u], result, profileDb)
			assert(p, why)
			assert(Profile.validate(p :: any, profileDb))
			s.saved[u] = p
			before[u] = Profile.snapshot(s.live[u])
		end
		s.last = before
		s.inv[id] = inventory()
		return plan :: any
	end

	local function crash(s: any)
		for _, p in s.saved do
			Ledger.recover(p, function()
				return false
			end)
		end
	end

	local function savedUnits(s: any, templateId: string): number
		local total, seen = 0, {}
		for _, p in s.saved do
			for uid, it in p.items do
				assert(not seen[uid], "DUPLICATE " .. uid)
				seen[uid] = true
				total += if it.templateId == templateId then it.quantity else 0
			end
		end
		return total
	end

	T.test("ledger: a stack split onto the belt extracts as two items with the same total", function()
		local s = raidOf({ { item("use_bandage", 5) } })
		local uid = next(s.inv[1].bag.placed)
		T.ok(Belt.fromBag(s.inv[1], uid, 1, newUid()))
		extract(s, 1)
		T.eq(savedUnits(s, "use_bandage"), 5)
		T.eq(Ledger.count(s.saved[1].items), 2)
	end)

	T.test("ledger: used potions and broken keys are gone after extraction", function()
		local s = raidOf({ { item("use_healing_draught", 2), item("use_chest_key") } })
		local uid = next(s.inv[1].bag.placed)
		T.ok(Belt.fromBag(s.inv[1], uid, 1, newUid()))
		for _ = 1, 2 do
			Ledger.spent(s.raid, s.live, Belt.use(s.inv[1], 1) :: any)
		end
		Ledger.spent(s.raid, s.live, (Keyring.open(s.inv[1], locks, "lock_chest")) :: any)
		extract(s, 1)
		T.eq(Ledger.count(s.saved[1].items), 0)
	end)

	T.test("ledger: units taken from another player's stack are never in two saves", function()
		for _, saves in { 0, 1, 2 } do
			local mine, theirs = item("use_bandage", 1), item("use_bandage", 5)
			local s = raidOf({ { mine }, { theirs } })
			T.ok(Belt.fromBag(s.inv[1], mine.uid, 1, newUid()))
			-- player 2 drops their bandages, player 1 tops up the belt from the floor
			local floor = { items = {} }
			T.ok(Inventory.dropTo(s.inv[2], floor, theirs.uid))
			T.eq(Belt.add(s.inv[1], floor.items[1], 1, newUid()), 2)
			local plan = extract(s, 1, saves)
			T.eq(plan[1], 2, "the giver is saved first")
			T.eq(plan[2], 1)
			crash(s)
			T.eq(savedUnits(s, "use_bandage"), if saves == 1 then 4 else 6, "after " .. saves .. " saves")
		end
	end)

	T.test("ledger: a split under a uid that is taken is refused", function()
		local s = raidOf({ { item("use_bandage", 5), item("use_antidote") } })
		local a, b = nil, nil
		for _, it in s.live[1].items do
			if it.templateId == "use_bandage" then
				a = it
			else
				b = it
			end
		end
		T.eq(Ledger.split(s.raid, s.live, a, { uid = b.uid } :: any), false)
		T.eq(#s.raid.flags, 1)
	end)

	T.test("ledger fuzz: 1,500 raids of splitting, topping up, sharing and dying", function()
		local rng = Rng.new(14)
		local kinds = { "use_bandage", "use_healing_draught", "use_antidote", "use_lamp_oil", "use_arrows" }
		local splits, shared, crashes = 0, 0, 0
		for _ = 1, 1500 do
			local start, made, used = {}, {}, {}
			for id = 1, 3 do
				start[id] = {}
				for _ = 1, rng:int(1, 4) do
					local it = item(kinds[rng:int(1, #kinds)], rng:int(1, 3))
					made[it.templateId] = (made[it.templateId] or 0) + it.quantity
					table.insert(start[id], it)
				end
			end
			local s = raidOf(start)
			local floor = { items = {} }
			local out, crashed = {}, false
			for _ = 1, 40 do
				local id = rng:int(1, 3)
				if out[id] then
					continue
				end
				local inv = s.inv[id]
				local roll = rng:int(1, 100)
				local uids = {}
				for uid in inv.bag.placed do
					table.insert(uids, uid)
				end
				table.sort(uids)
				local uid = if #uids > 0 then uids[rng:int(1, #uids)] else nil
				if roll <= 30 and uid then
					local before = Ledger.count(s.live[id].items)
					Belt.fromBag(inv, uid, rng:int(1, 5), newUid())
					splits += if Ledger.count(s.live[id].items) > before then 1 else 0
				elseif roll <= 40 then
					Belt.toBag(inv, rng:int(1, 5))
				elseif roll <= 50 then
					Belt.move(inv, rng:int(1, 5), rng:int(1, 5))
				elseif roll <= 60 then
					local it: any = Belt.use(inv, rng:int(1, 5))
					if it then
						used[it.templateId] = (used[it.templateId] or 0) + 1
						Ledger.spent(s.raid, s.live, it)
					end
				elseif roll <= 72 and uid then
					Inventory.dropTo(inv, floor, uid)
				elseif roll <= 92 and #floor.items > 0 then
					local i = rng:int(1, #floor.items)
					local it = floor.items[i]
					if rng:int(1, 2) == 1 then
						Inventory.lootFrom(inv, floor, it.uid)
					else
						local whole = it.quantity
						if Belt.add(inv, it, rng:int(1, 5), newUid()) == whole then
							table.remove(floor.items, i)
						end
					end
					shared += if next(s.raid.drained) then 1 else 0
				elseif roll <= 96 then
					local dead = rng:int(1, 2) == 1
					if dead then
						for _, it in Inventory.toBody(inv).items do
							table.insert(floor.items, it)
						end
					else
						crashed = rng:int(1, 6) == 1
						extract(s, id, if crashed then rng:int(0, 2) else nil)
						if crashed then
							crashes += 1
							break
						end
					end
					out[id] = true
				end
			end
			if crashed then
				crash(s)
			else
				Ledger.close(s.raid, s.live)
				for id, live in s.live do
					local result = Profile.raidResult("r1", (s.last or s.saved)[id], live)
					local p, why = Profile.applyRaidResult(s.saved[id], result, profileDb)
					assert(p, why)
					s.saved[id] = p
				end
			end
			for _, kind in kinds do
				local most = made[kind] or 0
				-- Without a crash, what was used can't come back either.
				most -= if crashed then 0 else (used[kind] or 0)
				assert(savedUnits(s, kind) <= most, "units appeared from nowhere: " .. kind)
			end
			for _, p in s.saved do
				assert(Profile.validate(p, profileDb))
			end
		end
		print(
			string.format(
				"      fuzz: %d splits, %d moves while sharing, %d crashes",
				splits,
				shared,
				crashes
			)
		)
		T.ok(splits > 500 and shared > 500 and crashes > 100)
	end)
end
