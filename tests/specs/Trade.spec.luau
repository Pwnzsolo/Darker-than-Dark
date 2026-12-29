local db: any = require("../Kit")
local FakeStore = require("../FakeStore")
local Carry = require("../../src/shared/Core/Carry")
local Hub = require("../../src/shared/Core/HubModel")
local Profile = require("../../src/shared/Core/Profile")
local Rng = require("../../src/shared/Core/Rng")
local SaveRecord = require("../../src/shared/Core/SaveRecord")
local Saves = require("../../src/shared/Core/Saves")
local Trade = require("../../src/shared/Core/Trade")
local pdb = db.profile

local made = 0
local function uid(): string
	made += 1
	return "d" .. made
end

local function never(): boolean
	return false
end

local function player(id: number, gold: number, ...: any): any
	local give = {}
	for _, i in { ... } do
		table.insert(give, { templateId = i[1], rarity = 1, quantity = i[2] or 1 })
	end
	return assert(Profile.trade(Profile.new(id, pdb), pdb, { gold = gold, give = give }, uid))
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

local function put(t: any, p: any, item: any, units: number?, now: number?): string?
	return Trade.put(t, p.userId, item.uid, units or item.quantity, p, {}, 12, now or 0)
end

return function(T)
	T.test(
		"trade table: any change takes back both yeses, and a yes counts only for what was seen",
		function()
			local a, b = player(1, 100, { "wpn_longsword" }), player(2, 50)
			local t = Trade.new("t", 1, 2, 0)
			T.eq(Trade.ready(t, 1, true, t.rev, 10, 3), "nothing")
			T.eq(put(t, a, find(a, "wpn_longsword"), 1, 10), nil)
			T.eq(Trade.gold(t, 2, 50, b, 10), nil)
			T.eq(Trade.ready(t, 1, true, t.rev, 11, 3), "look_again", "too soon")
			T.eq(Trade.ready(t, 1, true, t.rev - 1, 20, 3), "look_again", "an old table")
			T.eq(Trade.ready(t, 1, true, t.rev, 20, 3), nil)
			T.eq(Trade.ready(t, 2, true, t.rev, 20, 3), nil)
			T.eq(Trade.agreed(t), true)
			T.eq(Trade.gold(t, 2, 1, b, 21), nil)
			T.eq(Trade.agreed(t), false)
			T.eq(t.sides[1].ready, false)
			local rev = t.rev
			T.eq(Trade.gold(t, 2, 1, b, 30), nil)
			T.eq(t.rev, rev, "the same again is no change")
		end
	)

	T.test("trade table: only what is really theirs, and not what they wear", function()
		local a = player(1, 10, { "use_bandage", 3 })
		local item = find(a, "use_bandage")
		local t = Trade.new("t", 1, 2, 0)
		for _, n in { 4, -1, 0.5, 0 / 0, math.huge } do
			T.eq(put(t, a, item, n), "bad_quantity")
		end
		T.eq(Trade.put(t, 1, "someone_elses", 1, a, {}, 12, 0), "not_owned")
		T.eq(Trade.put(t, 1, item.uid, 1, a, { [item.uid] = true }, 12, 0), "in_use")
		T.eq(Trade.put(t, 1, item.uid, 1, a, {}, 0, 0), "table_full")
		for _, n in { -5, 1.5, 0 / 0 } do
			T.eq(Trade.gold(t, 1, n, a, 0), "bad_quantity")
		end
		T.eq(Trade.gold(t, 1, 11, a, 0), "not_enough_gold")
		item.raid = "r"
		T.eq(put(t, a, item, 1), "in_raid")
		t.busy = true
		T.eq(Trade.gold(t, 1, 5, a, 0), "trading")
	end)

	T.test("trade: whole items keep their id, part of a stack splits, gold goes both ways", function()
		local a, b =
			player(1, 100, { "wpn_longsword" }, { "use_bandage", 5 }), player(2, 50, { "arm_hauberk" })
		local sword, bandage, mail = find(a, "wpn_longsword"), find(a, "use_bandage"), find(b, "arm_hauberk")
		sword.affixes, sword.wear = { afx_might = 2 }, 4
		local t = Trade.new("t", 1, 2, 0)
		put(t, a, sword)
		put(t, a, bandage, 2)
		put(t, b, mail)
		Trade.gold(t, 1, 30, a, 0)
		Trade.gold(t, 2, 50, b, 0)
		local halves: any = Trade.halves(t, { a, b }, pdb, uid)
		for i, p in { a, b } do
			valid(halves[i])
			T.ok(halves[i].items[if i == 1 then sword.uid else mail.uid], "nothing has moved yet")
			T.eq(p.deal, nil)
			T.eq(select(2, Profile.trade(halves[i], pdb, { gold = 1 })), "trading")
			local kept = Profile.finishDeal(halves[i], pdb, false)
			T.eq(kept.gold, p.gold)
			T.eq(kept.deal, nil)
			valid(kept)
		end
		local x, y = Profile.finishDeal(halves[1], pdb, true), Profile.finishDeal(halves[2], pdb, true)
		valid(x)
		valid(y)
		T.eq(x.gold, 120)
		T.eq(y.gold, 30)
		T.eq(x.items[sword.uid], nil)
		T.eq(y.items[sword.uid].wear, 4)
		T.eq((y.items[sword.uid].affixes :: any).afx_might, 2)
		T.eq(x.items[bandage.uid].quantity, 3)
		T.eq(find(y, "use_bandage").quantity, 2)
		T.ok(find(y, "use_bandage").uid ~= bandage.uid)
		T.ok(x.items[mail.uid])
	end)

	T.test("trade: no room, not enough gold or a raid stops it before anything is written", function()
		local a, b = player(1, 0, { "wpn_longsword" }), player(2, 0)
		local full = {}
		for _ = 1, 160 do
			table.insert(full, { templateId = "jwl_iron_band", rarity = 1, quantity = 1 })
		end
		b = assert(Profile.trade(b, pdb, { gold = 0, give = full }, uid))
		local t = Trade.new("t", 1, 2, 0)
		put(t, a, find(a, "wpn_longsword"))
		local halves, why, who = Trade.halves(t, { a, b }, pdb, uid)
		T.eq(halves, nil)
		T.eq(why, "no_space")
		T.eq(who, 2)
		local deal: any = { id = "x", give = {}, get = {}, gold = -1 }
		T.eq(select(2, Profile.sign(a, pdb, deal)), "not_enough_gold")
		deal.gold = 0
		local signed: any = Profile.sign(a, pdb, deal)
		T.eq(select(2, Profile.sign(signed, pdb, deal)), "trading")
		local hub = Hub.open(signed, db.hub)
		T.eq(select(3, Carry.enter(hub, "r", {}, db.hub, uid)), "trading", "no raid in the middle of a deal")
	end)

	T.test("trade record: decided once", function()
		local r: any, how = SaveRecord.decide(nil, "off", 1)
		T.eq(how, "off")
		T.eq(select(2, SaveRecord.decide(r, "done", 2)), "off")
		T.eq((SaveRecord.decide(r, "done", 2)), nil, "and never written again")
	end)

	-- Servers as Services/TradeService runs them.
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
		local s: any = { env = env, dead = false, here = {} }
		function s.join(id: number): any
			local visit = Saves.open(env, id, never)
			if visit then
				s.here[id] = { id = id, visit = visit, profile = visit.profile }
			end
			return s.here[id]
		end
		function s.leave(p: any)
			s.here[p.id] = nil
			local by = sim.t + 150
			Saves.close(env, p.visit, p.profile, function()
				return sim.t > by
			end)
		end
		function s.trade(a: any, b: any, pick: (number, number) -> number): string
			local t = Trade.new(uid(), a.id, b.id, 0)
			for _, p in { a, b } do
				for _, item in p.profile.items do
					if pick(1, 3) == 1 then
						put(t, p.profile, item, pick(1, item.quantity))
					end
				end
				Trade.gold(t, p.id, pick(0, p.profile.gold), p.profile, 0)
			end
			local halves = Trade.halves(t, { a.profile, b.profile }, pdb, uid)
			if halves == nil then
				return "refused"
			end
			a.busy, b.busy = true, true
			local parties = {}
			for _, p in { a, b } do
				table.insert(parties, {
					get = function()
						return p.profile
					end,
					set = function(new)
						p.profile = new
					end,
					save = function()
						return Saves.save(env, p.visit, p.profile)
					end,
				})
			end
			local how = Saves.deal(env, t.id, parties, halves)
			if how == "unknown" then
				for _, p in { a, b } do
					if s.here[p.id] == p then
						sim:spawn(s, function()
							s.leave(p)
						end)
					end
				end
			else
				a.busy, b.busy = false, false
			end
			return how
		end
		return s
	end

	T.test(
		"fuzz 800 stories of trades with crashes, failing saves and players running off: nothing doubled, nothing lost",
		function()
			local count: { [string]: number } = {}
			local inTheMiddle = 0
			for seed = 1, 800 do
				local rng = Rng.new(seed)
				local function pick(a: number, b: number): number
					return Rng.int(rng, a, b)
				end
				local sim: any = FakeStore.new(pick)
				local first = newServer(sim)
				local ids = { 1, 2, 3 }
				sim:spawn(first, function()
					for _, id in ids do
						local p = first.join(id)
						p.profile = player(
							id,
							100,
							{ "wpn_longsword" },
							{ "use_bandage", 5 },
							{ "arm_hauberk" }
						)
						first.leave(p)
					end
				end)
				sim:run()
				sim.failPct = ({ 0, 10, 40 })[seed % 3 + 1]
				local servers = { newServer(sim), newServer(sim) }
				for _, id in ids do
					sim:spawn(servers[1], function()
						servers[1].join(id)
					end)
				end
				sim:run(5)
				for _ = 1, 30 do
					local n = if pick(1, 5) == 1 then 2 else 1
					local s = servers[n]
					local here, idle = {}, {}
					for _, id in ids do
						local p = s.here[id]
						if p then
							table.insert(here, p)
							if not p.busy and p.visit.state == "open" then
								table.insert(idle, p)
							end
						end
					end
					local dice = pick(1, 100)
					if dice <= 6 then
						s.dead = true
						servers[n] = newServer(sim)
					elseif dice <= 8 then
						sim.down = not sim.down
					elseif dice <= 11 then
						s.cut = not s.cut
					elseif dice <= 20 and #here > 0 then
						local p = here[pick(1, #here)] -- also in the middle of a trade
						sim:spawn(s, function()
							s.leave(p)
						end)
					elseif dice <= 40 then
						local id = pick(1, 3)
						if not servers[1].here[id] and not servers[2].here[id] then
							sim:spawn(s, function()
								if s.here[id] == nil then
									s.join(id)
								end
							end)
						end
					elseif dice <= 50 and #here > 0 then
						local p = here[pick(1, #here)] -- the autosave
						sim:spawn(s, function()
							Saves.save(s.env, p.visit, p.profile)
						end)
					elseif #idle >= 2 then
						sim:spawn(s, function()
							local how = s.trade(idle[1], idle[2], pick)
							count[how] = (count[how] or 0) + 1
						end)
					end
					sim:run(pick(0, 30) / 10)
					if pick(1, 12) == 1 then
						sim:run(200)
					end
				end
				for _, s in servers do
					s.dead = pick(1, 2) == 1
					for _, p in s.here do
						sim:spawn(s, function()
							s.leave(p)
						end)
					end
				end
				sim.failPct, sim.down = 0, false
				sim:run()
				sim.t += 1000
				for _, id in ids do
					if sim:read("p/player_" .. id).profile.deal then
						inTheMiddle += 1
					end
				end
				-- everyone comes back, one after the other
				local last = newServer(sim)
				local gold, owner = 0, {}
				local units: { [string]: number } = {}
				sim:spawn(last, function()
					for _, id in ids do
						local p = last.join(id)
						assert(p, `story {seed}: {id} can't come back`)
						valid(p.profile)
						assert(p.profile.deal == nil)
						gold += p.profile.gold
						for key, item in p.profile.items do
							assert(owner[key] == nil, `story {seed}: {key} is in two places`)
							owner[key] = id
							units[item.templateId] = (units[item.templateId] or 0) + item.quantity
						end
					end
				end)
				sim:run()
				T.eq(gold, 300, `story {seed}: gold`)
				T.eq(units.wpn_longsword, 3, `story {seed}: swords`)
				T.eq(units.arm_hauberk, 3, `story {seed}: mail`)
				T.eq(units.use_bandage, 15, `story {seed}: bandages`)
			end
			T.ok((count.done or 0) > 800, `trades that went through: {count.done}`)
			T.ok((count.off or 0) > 50, `called off: {count.off}`)
			T.ok((count.unknown or 0) > 5, `cut off at the worst moment: {count.unknown}`)
			T.ok(inTheMiddle > 50, `saves left with an open deal: {inTheMiddle}`)
		end
	)
end
