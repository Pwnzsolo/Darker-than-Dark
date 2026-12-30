local Contracts = require("../../src/shared/Core/Contracts")
local Rng = require("../../src/shared/Core/Rng")
local G = "../../src/shared/Data/Generated/Town/"
local db = Contracts.db(
	require(G .. "Contracts") :: any,
	require(G .. "Guilds") :: any,
	require(G .. "GuildRanks") :: any,
	require(G .. "Quests") :: any
)
local DAY = 86400 * 20000

local function holding(...: string): any
	local s = Contracts.newState()
	s.held = { ... }
	return s
end

local function kill(t: any, enemy: string, n: number)
	for _ = 1, n do
		Contracts.event(t, { kind = "kill", enemy = enemy }, db)
	end
end

-- The daily contracts that are done.
local function done(t: any, items: any?, how: string?): string
	local out = {}
	for _, id in Contracts.finish(t, items or {}, how or "lift", db) do
		if string.sub(id, 1, 6) ~= "quest_" then -- the merchants' own quests run along
			table.insert(out, id)
		end
	end
	return table.concat(out, ",")
end

return function(T)
	T.test("contracts: five a day, one from each guild, the same until tomorrow", function()
		for user = 1, 300 do
			local s = Contracts.refresh(Contracts.newState(), user, DAY + 5, 1, db)
			T.eq(#s.offers, Contracts.OFFERS)
			local guilds, seen = {}, {}
			for _, id in s.offers do
				local c = db.byId[id]
				guilds[c.guild] = true
				T.ok(not seen[id], "offered twice")
				seen[id] = true
				T.eq(c.min_rank, 0)
				T.eq(c.needs_layer, 1, "only what the map has")
			end
			T.ok(guilds.wickwardens and guilds.sextons and guilds.ropewrights)
			T.eq(Contracts.refresh(s, user, DAY + 86399, 1, db), s)
			T.eq(Contracts.check(s, db), nil)
		end
		local a = Contracts.refresh(Contracts.newState(), 1, DAY, 1, db)
		local differs = false
		for day = 1, 5 do
			local b = Contracts.refresh(a, 1, DAY + day * 86400, 1, db)
			differs = differs or table.concat(a.offers) ~= table.concat(b.offers)
		end
		T.ok(differs, "new ones on other days")
	end)

	T.test("contracts: harder ones come with rank and deeper maps", function()
		local seen: { [string]: boolean } = {}
		for user = 1, 500 do
			local s = Contracts.newState()
			s.rep = { wickwardens = 1000, sextons = 1000, ropewrights = 1000 }
			for _, id in Contracts.refresh(s, user, DAY, 3, db).offers do
				seen[id] = true
			end
		end
		for _, c in db.list do
			T.ok(seen[c.id], "never offered: " .. c.id)
		end
	end)

	T.test("contracts: hold two; one handed back is gone", function()
		local s: any = Contracts.refresh(Contracts.newState(), 1, DAY, 1, db)
		local a, b, c = s.offers[1], s.offers[2], s.offers[3]
		local one: any = Contracts.accept(s, a)
		T.eq(#s.held, 0, "the original is left alone")
		local two: any = Contracts.accept(one, b)
		T.eq(select(2, Contracts.accept(two, c)), "too_many")
		T.eq(select(2, Contracts.accept(one, a)), "not_offered")
		local back: any = Contracts.abandon(two, a)
		T.eq(select(2, Contracts.accept(back, a)), "not_offered")
		T.eq(select(2, Contracts.abandon(back, a)), "not_held")
		local tomorrow = Contracts.refresh(two, 1, DAY + 86400, 1, db)
		T.eq(table.concat(tomorrow.held, ","), a .. "," .. b, "held ones stay overnight")
		T.eq(table.find(tomorrow.offers, a), nil)
	end)

	T.test("contracts: kills count, only of the right monster", function()
		local t = Contracts.track(holding("sext_hollowed", "wick_lampwraith"), db)
		kill(t, "en_hollowed", 4)
		T.eq(done(t), "")
		T.eq(#Contracts.event(t, { kind = "kill", enemy = "en_hollowed" }, db), 1)
		T.eq(#Contracts.event(t, { kind = "kill", enemy = "en_hollowed" }, db), 0, "already enough")
		T.eq(done(t), "sext_hollowed")
		kill(t, "en_lampwraith", 1)
		T.eq(done(t), "sext_hollowed,wick_lampwraith")
	end)

	T.test("contracts: every chest and gate counts once", function()
		local t = Contracts.track(holding("rope_chests", "rope_large"), db)
		for _, e in
			{ { "a", "chest_small" }, { "a", "chest_small" }, { "b", "chest_large" }, { "c", "door" } }
		do
			Contracts.event(t, { kind = "open", id = e[1], what = e[2] }, db)
		end
		local p = Contracts.progress(t, {}, nil, db)
		T.eq(p.rope_chests, 2)
		T.eq(p.rope_large, 1)
	end)

	T.test("contracts: only what was found below counts as brought back", function()
		local t = Contracts.track(holding("wick_oil", "rope_valuables"), db)
		local items: any = {
			{ templateId = "use_lamp_oil", family = "fuel", quantity = 5, brought = true },
			{ templateId = "use_lamp_oil", family = "fuel", quantity = 2 },
			{ templateId = "val_candlestick", family = "valuable", quantity = 1 },
			{ templateId = "val_reliquary", family = "valuable", quantity = 1 },
		}
		T.eq(Contracts.progress(t, items, nil, db).wick_oil, 2)
		T.eq(done(t, items), "")
		items[2].quantity = 3
		table.insert(items, { templateId = "val_saints_bone", family = "valuable", quantity = 1 })
		T.eq(done(t, items), "rope_valuables,wick_oil")
	end)

	T.test("contracts: the way out counts", function()
		local t = Contracts.track(holding("rope_climb"), db)
		T.eq(done(t, {}, "lift"), "")
		T.eq(done(t, {}, "rope_climb"), "rope_climb")
	end)

	T.test("contracts: a new raid starts from nothing", function()
		local s = holding("sext_hollowed")
		kill(Contracts.track(s, db), "en_hollowed", 4)
		local t = Contracts.track(s, db)
		kill(t, "en_hollowed", 1)
		T.eq(done(t), "")
	end)

	T.test("contracts: pays gold and reputation, once", function()
		local s = holding("sext_hollowed", "rope_climb")
		local after, reward = Contracts.settle(s, { "rope_climb", "sext_hollowed", "sext_brute" }, db)
		T.eq(reward.gold, 160)
		T.eq(reward.rep.sextons, 12)
		T.eq(#after.held, 0)
		T.eq(after.rep.ropewrights, 12)
		local again, nothing = Contracts.settle(after, { "rope_climb", "sext_hollowed" }, db)
		T.eq(nothing.gold, 0)
		T.eq(again.rep.ropewrights, 12)
	end)

	T.test("quests: a merchant's own quest adds up over raids, then the next one starts", function()
		local s: any = Contracts.newState()
		local first: any = Contracts.quest(s, "ropewrights", db)
		T.eq(first.step, 1)
		s.steps.ropewrights = 1 -- on to "open 10 chests"
		local function raid(from: string, chests: number, out: boolean): any
			local t = Contracts.track(s, db)
			for i = 1, chests do
				Contracts.event(t, { kind = "open", id = from .. i, what = "chest_small" }, db)
			end
			if out then
				local reward
				s, reward = Contracts.bank(s, t, {}, "lift", db)
				return reward
			end
			return nil
		end
		T.eq(raid("a", 4, true).gold, 0)
		T.eq(s.part.ropewrights, 4)
		raid("b", 5, false)
		T.eq(s.part.ropewrights, 4, "nothing counts from a raid they died in")
		local reward = raid("c", 9, true)
		T.eq(reward.done[1], "quest_harl_2")
		T.eq(reward.gold, 80)
		T.eq(s.steps.ropewrights, 2)
		T.eq(s.part.ropewrights, nil, "the rest doesn't spill over")
		T.eq(s.rep.ropewrights, 30)
		T.eq(Contracts.check(s, db), nil)
	end)

	T.test("quests: after the last one there is nothing left to ask", function()
		local s: any = Contracts.newState()
		for _, g in db.guilds do
			s.steps[g.id] = #db.quests[g.id]
			T.eq(Contracts.quest(s, g.id, db), nil)
		end
		T.eq(#Contracts.track(s, db).held, 0)
	end)

	T.test("quests: all of a merchant's own quests lead to the third rank", function()
		for _, g in db.guilds do
			local s: any = Contracts.newState()
			for _, q in db.quests[g.id] do
				s.rep[g.id] = (s.rep[g.id] or 0) + q.rep
			end
			T.eq(Contracts.rank(s, g.id, db), 3)
		end
	end)

	T.test("contracts: ranks give titles and recipes", function()
		local s = holding("sext_hollowed")
		s.rep.sextons = 110
		T.eq(Contracts.rank(s, "sextons", db), 1)
		T.eq(Contracts.knowsRecipe(s, "craft_antidote", db), false)
		local after, reward = Contracts.settle(s, { "sext_hollowed" }, db)
		T.eq(Contracts.rank(after, "sextons", db), 2)
		T.eq(reward.titles[1], "cos_title_bell_warden")
		T.eq(reward.recipes[1], "craft_antidote")
		T.eq(Contracts.knowsRecipe(after, "craft_antidote", db), true)
		T.eq(Contracts.knowsRecipe(s, "craft_bandage", db), true, "no guild teaches it")
	end)

	T.test("contracts: a bad saved state is noticed", function()
		T.eq(Contracts.check(Contracts.newState(), db), nil)
		for _, change in
			{
				function(s: any)
					s.held = { "a", "b", "c" }
				end,
				function(s: any)
					s.held, s.offers = { "a" }, { "a" }
				end,
				function(s: any)
					s.rep.bakers = 5
				end,
				function(s: any)
					s.rep.sextons = -1
				end,
				function(s: any)
					s.rep.sextons = 0 / 0
				end,
				function(s: any)
					s.offers = nil
				end,
			}
		do
			local s = Contracts.newState()
			change(s)
			T.ok(Contracts.check(s, db) ~= nil)
		end
	end)

	T.test("contracts: 60 days of play for 40 players stay valid and always have work", function()
		local rng = Rng.new(21)
		local goldPerDay, days, top = 0, 0, 0
		for user = 1, 40 do
			local s: any = Contracts.newState()
			for day = 0, 59 do
				s = Contracts.refresh(s, user, DAY + day * 86400, rng:int(1, 3), db)
				T.eq(#s.offers, Contracts.OFFERS)
				while #s.held < Contracts.HOLD do
					s = assert(Contracts.accept(s, s.offers[rng:int(1, #s.offers)]))
				end
				local reward
				s, reward =
					Contracts.settle(s, { s.held[1], if rng:int(1, 2) == 1 then s.held[2] else "" }, db)
				goldPerDay += reward.gold
				days += 1
				assert(Contracts.check(s, db) == nil)
			end
			for _, g in db.guilds do
				top = math.max(top, Contracts.rank(s, g.id, db))
			end
		end
		T.eq(top, 4, "the top rank can be reached")
		T.ok(goldPerDay / days > 80 and goldPerDay / days < 400, `gold per day {goldPerDay / days}`)
	end)
end
