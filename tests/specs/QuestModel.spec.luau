local db: any = require("../Kit")
local Contracts = require("../../src/shared/Core/Contracts")
local Inventory = require("../../src/shared/Core/Inventory")
local Profile = require("../../src/shared/Core/Profile")
local Quests = require("../../src/shared/Core/QuestModel")
local NOW = 86400 * 20000 + 3600

local made = 0
local function bag(...: any): any
	local inv = Inventory.new(db.profile.items, db.profile.classes.warrior)
	for _, i in { ... } do
		made += 1
		assert(
			Inventory.addToBag(
				inv,
				{ uid = "q" .. made, templateId = i[1], rarity = 1, quantity = i[2] or 1 }
			)
		)
	end
	return inv
end

local function valid(p: any)
	local ok, why = Profile.validate(p, db.profile)
	assert(ok, why)
end

return function(T)
	T.test("quest window: three merchants, their quests and what the next rank opens", function()
		local p: any = Quests.refresh(Profile.new(1, db.profile), NOW, 3, db)
		valid(p)
		T.eq(Quests.refresh(p, NOW + 60, 3, db), p, "the same all day")
		local v = Quests.view(p, NOW, db)
		T.eq(#v.guilds, 3)
		for _, g in v.guilds do
			T.eq(g.rank, 0)
			T.eq(g.step, 1)
			T.eq((g.quest :: any).have, 0)
			T.ok(#g.opens > 0, g.name .. " has something to look forward to")
		end
		T.eq(#v.offers, 5)
		T.eq(v.resetIn, 86400 - 3600)
		local q: any = Quests.accept(p, v.offers[1].id)
		q = Quests.accept(q, v.offers[2].id)
		T.eq(select(2, Quests.accept(q, v.offers[3].id)), "too_many")
		valid(q)
		local held = Quests.view(q, NOW, db)
		T.eq(#held.held, 2)
		T.eq(#held.offers, 3)
		T.eq(#Quests.view(Quests.abandon(q, v.offers[1].id) :: any, NOW, db).held, 1)
		q.contracts.held = { "from_an_old_version" }
		T.eq(#Quests.view(q, NOW, db).held, 1, "it can still be given back")
	end)

	T.test("quest window: at every rank the merchants open something new", function()
		local p: any = Profile.new(1, db.profile)
		for _, g in db.merchant.contracts.guilds do
			for _, r in db.merchant.contracts.ranks[g.id] do
				p.contracts.rep[g.id] = r.rep - 1
				for _, v in Quests.view(p, NOW, db).guilds do
					if v.guild == g.id then
						T.ok(#v.opens > 0, `{v.name}, rank {r.rank}`)
					end
				end
			end
		end
	end)

	T.test("quests in a raid: what was brought along doesn't count, what was found does", function()
		local p: any = Profile.new(1, db.profile)
		local raid = Quests.enter(p, bag({ "mat_linen", 3 }), db)
		local function linen(inv: any): number
			for _, t in Quests.tasks(raid, inv, db) do
				if t.id == "quest_oda_1" then
					return t.have
				end
			end
			return -1
		end
		T.eq(linen(bag({ "mat_linen", 3 })), 0)
		T.eq(linen(bag({ "mat_linen", 5 })), 2)
		T.eq(linen(bag({ "mat_linen", 5 }, { "mat_linen", 20 })), 4, "never more than needed")
	end)

	T.test("quests in a raid: getting out pays gold, trust and titles, and saves", function()
		local p: any = Profile.new(1, db.profile)
		p.gold = 10
		p.contracts.held = { "rope_climb" }
		p.contracts.rep.ropewrights = 30
		valid(p)
		local raid = Quests.enter(p, bag(), db)
		local inv = bag({ "val_candlestick", 1 }, { "mat_iron", 1 })
		local out: any, text = Quests.leave(p, raid, inv, "rope_climb", db)
		valid(out)
		T.eq(out.gold, 10 + 80 + 40)
		T.eq(out.contracts.steps.sextons, 1, "one valuable")
		T.eq(out.contracts.part.ropewrights, 1, "one of four iron")
		T.eq(out.cosmetics.cos_title_splicer, true)
		T.ok(text and string.find(text, "Harl Brannock trusts you more"), text)
		T.eq(p.gold, 10, "the original is left alone")
		local again, nothing = Quests.leave(out, Quests.enter(out, bag(), db), bag(), "lift", db)
		T.eq(nothing, nil)
		T.eq(again.gold, out.gold)
	end)

	T.test("quests: every goal fits its line and every one can be finished", function()
		local contracts: Contracts.Db = db.merchant.contracts
		for id, c: any in contracts.byId do
			T.ok(#c.goal > 0 and #c.goal <= 28, id)
			local state: any = Contracts.newState()
			local t: Contracts.Tracker = { held = { id }, count = {}, before = {}, opened = {} }
			state.held = { id }
			local items = {}
			for i = 1, c.count do
				if c.kind == "kill" then
					Contracts.event(t, { kind = "kill", enemy = c.target }, contracts)
				elseif c.kind == "open" then
					local what = if c.target == "chest" then "chest_small" else c.target
					Contracts.event(t, { kind = "open", id = i, what = what }, contracts)
				elseif c.kind == "bring" then
					table.insert(items, { templateId = c.target, family = c.target, quantity = 1 })
				end
			end
			T.eq(Contracts.finish(t, items, c.target, contracts)[1], id)
		end
	end)
end
