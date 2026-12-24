local Rng = require("../../src/shared/Core/Rng")
local L = require("../../src/shared/Core/RaidLedger")

local nextUid = 0
local function uid(): string
	nextUid += 1
	return "u" .. nextUid
end

local function item(rarity: number?): L.Item
	return { uid = uid(), templateId = "wpn_test", rarity = rarity or 1, quantity = 1 }
end

local function profile(userId: number, n: number): L.Profile
	local p: L.Profile = { userId = userId, items = {}, activeRaid = nil }
	for _ = 1, n do
		local it = item()
		p.items[it.uid] = it
	end
	return p
end

local function uids(p: L.Profile): { string }
	local out = {}
	for u in p.items do
		table.insert(out, u)
	end
	table.sort(out)
	return out
end

local BUDGET = { [0] = 50, [1] = 50, [2] = 30, [3] = 20, [4] = 5, [5] = 1 }

return function(T)
	T.test("extract with looted gear moves ownership; giver saved first", function()
		local a, b = profile(1, 3), profile(2, 3)
		local raid = L.newRaid("r1", BUDGET)
		T.ok(L.escrow(a, "r1", uids(a)))
		T.ok(L.escrow(b, "r1", uids(b)))
		local profiles = { [1] = a, [2] = b }
		T.ok(L.join(raid, a))
		T.ok(L.join(raid, b))
		local carried = uids(a)
		table.insert(carried, uids(b)[1])
		local ok, err, plan = L.extract(raid, profiles, 1, carried, { item(2) })
		T.ok(ok, err)
		T.eq(plan[1], 2, "giver saved first")
		T.eq(plan[2], 1, "receiver saved last")
		T.eq(L.count(a.items), 5)
		T.eq(a.activeRaid, nil)
		T.eq(L.close(raid, profiles), 2, "B's two remaining items destroyed")
		T.eq(L.count(b.items), 0)
	end)

	T.test("an item cannot leave a raid twice", function()
		local a, b = profile(1, 2), profile(2, 2)
		local raid = L.newRaid("r2", BUDGET)
		L.escrow(a, "r2", uids(a))
		L.escrow(b, "r2", uids(b))
		local profiles = { [1] = a, [2] = b }
		L.join(raid, a)
		L.join(raid, b)
		local stolen = uids(b)[1]
		T.ok(L.extract(raid, profiles, 1, { stolen }, {}))
		local ok, err = L.extract(raid, profiles, 2, { stolen }, {})
		T.ok(not ok)
		T.eq(err, "item_not_in_raid")
		local again = L.extract(raid, profiles, 1, {}, {})
		T.ok(not again, "second extraction rejected")
	end)

	T.test("minted ids may not collide and are capped by budget", function()
		local a = profile(1, 1)
		local raid = L.newRaid("r3", { [4] = 1 })
		L.escrow(a, "r3", uids(a))
		L.join(raid, a)
		local dup = { uid = uids(a)[1], templateId = "x", rarity = 4, quantity = 1 }
		local ok, err = L.extract(raid, { [1] = a }, 1, {}, { dup })
		T.ok(not ok)
		T.eq(err, "duplicate_uid")
		ok = L.extract(raid, { [1] = a }, 1, {}, { item(4), item(4), item(4) })
		T.ok(ok)
		T.eq(#raid.quarantine, 2)
	end)

	T.test("crashed raid returns gear, live raid does not", function()
		local a = profile(1, 4)
		L.escrow(a, "r4", uids(a))
		T.eq(
			L.recover(a, function()
				return true
			end),
			0
		)
		T.eq(
			L.recover(a, function()
				return false
			end),
			4
		)
		T.eq(a.activeRaid, nil)
		for _, it in a.items do
			T.eq(it.raid, nil)
		end
	end)

	T.test("cannot escrow someone else's or the same item twice, or queue twice", function()
		local a, b = profile(1, 2), profile(2, 1)
		T.ok(not L.escrow(a, "r5", { uids(b)[1] }))
		local u = uids(a)[1]
		T.ok(not L.escrow(a, "r5", { u, u }))
		T.ok(L.escrow(a, "r5", { u }))
		T.ok(not L.escrow(a, "r6", {}), "already in a raid")
	end)

	T.test("an item left behind in a running raid cannot be queued into another", function()
		local a, b = profile(1, 2), profile(2, 0)
		local left, kept = uids(a)[1], uids(a)[2]
		local r1, r2 = L.newRaid("r7", BUDGET), L.newRaid("r8", BUDGET)
		L.escrow(a, "r7", uids(a))
		L.escrow(b, "r7", {})
		L.join(r1, a)
		L.join(r1, b)
		local profiles = { [1] = a, [2] = b }
		T.ok(L.extract(r1, profiles, 1, { kept }, {}))

		local ok, err = L.escrow(a, "r8", { kept, left })
		T.ok(not ok)
		T.eq(err, "item_in_raid")
		T.eq(a.items[kept].raid, nil, "a refused queue marks nothing")
		T.eq(a.items[left].raid, "r7")
		T.eq(a.activeRaid, nil)

		T.ok(L.escrow(a, "r8", { kept }), "the rest of the gear can still go")
		T.ok(L.join(r2, a))
		T.eq(r2.owners[left], nil, "joining does not bring the left-behind item along")
		T.eq(r2.owners[kept], 1)
		T.ok(L.extract(r1, profiles, 2, { left }, {}), "and it can still be looted in the first raid")
		T.eq(a.items[left], nil)
		T.ok(b.items[left])
	end)

	T.test("a left-behind item can be queued again once its raid has crashed", function()
		local a = profile(1, 1)
		local raid = L.newRaid("r9", BUDGET)
		L.escrow(a, "r9", uids(a))
		L.join(raid, a)
		L.extract(raid, { [1] = a }, 1, {}, {})
		T.ok(not L.escrow(a, "r10", uids(a)))
		L.recover(a, function()
			return false
		end)
		T.ok(L.escrow(a, "r10", uids(a)))
	end)

	-- Fuzz: many raids with random looting, deaths, cheating carries, crashes, crashes between
	-- saves, and extracted players queueing for a second raid while the first still runs. Invariant: no uid ever exists in two profiles, and every uid is accounted for.
	T.test("fuzz 10,000 raids: no duplication, everything accounted for", function()
		local rng = Rng.new(12345)
		local totalCreated, totalDestroyed, totalQuarantined, crashLosses = 0, 0, 0, 0
		local persisted: { [number]: L.Profile } = {} -- what's "saved" to DataStores
		local nextUser = 0
		local requeues, refused = 0, 0

		local function deepcopy(p: L.Profile): L.Profile
			local c: L.Profile = { userId = p.userId, items = {}, activeRaid = p.activeRaid }
			for u, it in p.items do
				c.items[u] = table.clone(it)
			end
			return c
		end

		for r = 1, 10000 do
			local raidId = "raid" .. r
			local n = rng:int(2, 6)
			local live: { [number]: L.Profile } = {}
			for _ = 1, n do
				nextUser += 1
				local p = profile(nextUser, rng:int(0, 4))
				totalCreated += L.count(p.items)
				L.escrow(p, raidId, uids(p))
				persisted[p.userId] = deepcopy(p)
				live[p.userId] = deepcopy(p)
			end
			local raid = L.newRaid(raidId, BUDGET)
			local pool = {}
			for _, p in live do
				L.join(raid, p)
				for _, u in uids(p) do
					table.insert(pool, u)
				end
			end
			local crash = rng:int(1, 20) == 1
			local crashMidSave = rng:int(1, 30) == 1
			local raidAlive = true
			local second = L.newRaid(raidId .. "b", BUDGET)
			local requeued: { [number]: boolean } = {}
			-- A requeued player's saved profile has moved on, so the first raid only takes out what it
			-- lost there (as Profile.applyRaidResult does).
			local function save(userId: number)
				if not requeued[userId] then
					persisted[userId] = deepcopy(live[userId])
					return
				end
				local items = persisted[userId].items
				for u, it in table.clone(items) do
					if it.raid == raidId and live[userId].items[u] == nil then
						items[u] = nil
					end
				end
			end
			for userId, _ in live do
				if rng:int(1, 3) ~= 1 and raidAlive then
					local carried = {}
					local take = rng:int(0, #pool)
					for _ = 1, take do
						local u = table.remove(pool, rng:int(1, #pool))
						table.insert(carried, u)
					end
					local minted = {}
					for _ = 1, rng:int(0, 4) do
						table.insert(minted, item(rng:int(0, 5)))
					end
					if rng:int(1, 15) == 1 then
						table.insert(carried, "forged" .. r) -- cheating server/client
						local ok = L.extract(raid, live, userId, carried, minted)
						assert(not ok, "forged carry accepted")
						table.remove(carried)
						for _, u in carried do
							table.insert(pool, u)
						end
					else
						local ok, err, plan = L.extract(raid, live, userId, carried, minted)
						assert(ok, err)
						totalCreated += #minted
						-- Save in plan order; maybe crash after the first save.
						for i, uidToSave in plan do
							if crashMidSave and i == 2 then
								raidAlive = false
								break
							end
							save(uidToSave)
						end
						-- Straight back in with everything, including what was left behind in this raid.
						if raidAlive and rng:int(1, 3) == 1 then
							local p = persisted[userId]
							if not L.escrow(p, second.id, uids(p)) then
								refused += 1
								local free = {}
								for _, u in uids(p) do
									if p.items[u].raid == nil then
										table.insert(free, u)
									end
								end
								assert(L.escrow(p, second.id, free))
							end
							requeued[userId] = true
							requeues += 1
						end
					end
				end
			end
			totalQuarantined += #raid.quarantine
			if crash or not raidAlive then
				-- Server died: nothing more is saved; Lanternhold recovers from persisted state.
				for _, p in persisted do
					L.recover(p, function(id)
						return id ~= raidId
					end)
				end
			else
				totalDestroyed += L.close(raid, live)
				for userId in live do
					save(userId)
				end
			end

			-- The second raid: some extract with whatever they can grab, the rest die.
			local later: { [number]: L.Profile } = {}
			for userId in requeued do
				later[userId] = persisted[userId]
				assert(L.join(second, later[userId]))
			end
			for userId in requeued do
				if rng:int(1, 2) == 1 then
					local carried = {}
					for u in second.owners do
						if rng:int(1, 2) == 1 then
							table.insert(carried, u)
						end
					end
					assert(L.extract(second, later, userId, carried, {}))
				end
			end
			totalDestroyed += L.close(second, later)
		end

		-- Invariants over persisted state.
		local owner: { [string]: number } = {}
		local total = 0
		for userId, p in persisted do
			assert(p.activeRaid == nil, "profile left in a raid")
			for u, it in p.items do
				assert(
					owner[u] == nil,
					"DUPLICATE uid " .. u .. " in users " .. tostring(owner[u]) .. " and " .. userId
				)
				assert(it.raid == nil, "item still marked for a raid")
				owner[u] = userId
				total += 1
			end
		end
		-- Items can only disappear by death (destroyed), quarantine, or a crash between saves.
		crashLosses = totalCreated - totalDestroyed - totalQuarantined - total
		assert(crashLosses >= 0, "more items exist than were created: duplication")
		assert(refused > 1000, "the fuzz hardly tried to queue left-behind items")
		print(
			string.format(
				"      fuzz: %d created, %d held, %d destroyed by death, %d quarantined, %d lost to crashes, %d requeues (%d refused at first)",
				totalCreated,
				total,
				totalDestroyed,
				totalQuarantined,
				crashLosses,
				requeues,
				refused
			)
		)
	end)
end
