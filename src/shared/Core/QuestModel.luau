--!strict
-- What a player sees and gets of the quests (T-066): the quest window in the village, the list on screen in a raid, and
-- the pay on the way out. Pure: no Roblox services. The rules are in Core/Contracts: each merchant speaks for a guild,
-- and the guild's reputation is how far that merchant trusts the player.
local Contracts = require("./Contracts")
local HubModel = require("./HubModel")
local Inventory = require("./Inventory")
local Merchant = require("./Merchant")
local Profile = require("./Profile")

local QuestModel = {}

export type Db = { hub: HubModel.Db, merchant: Merchant.Db }

export type Task = { id: string, name: string, description: string, goal: string, have: number, need: number }

export type QuestView = Task & { gold: number, rep: number }

export type DailyView = QuestView & { merchant: string } -- who asks

export type GuildView = {
	merchant: string, -- id
	name: string,
	title: string,
	guild: string,
	rank: number,
	rankName: string,
	rep: number,
	from: number, -- where this rank began
	to: number?, -- where the next one begins; nil at the top
	opens: { string }, -- what the next rank brings
	quest: QuestView?, -- nil once all are done
	step: number,
	steps: number,
}

export type View = {
	guilds: { GuildView },
	held: { DailyView },
	offers: { DailyView },
	most: number, -- how many can be held
	resetIn: number, -- seconds until new offers
}

-- The village ----------------------------------------------------------------------------------------

local function withContracts(profile: Profile.Profile, state: Contracts.State): Profile.Profile
	local out = table.clone(profile)
	out.contracts = state
	return out
end

-- New daily quests if a new day has begun; otherwise the same profile.
function QuestModel.refresh(profile: Profile.Profile, now: number, layers: number, db: Db): Profile.Profile
	local state = Contracts.refresh(profile.contracts, profile.userId, now, layers, db.merchant.contracts)
	return if state == profile.contracts then profile else withContracts(profile, state)
end

function QuestModel.accept(profile: Profile.Profile, id: string): (Profile.Profile?, string?)
	local state, why = Contracts.accept(profile.contracts, id)
	return if state then withContracts(profile, state) else nil, why
end

function QuestModel.abandon(profile: Profile.Profile, id: string): (Profile.Profile?, string?)
	local state, why = Contracts.abandon(profile.contracts, id)
	return if state then withContracts(profile, state) else nil, why
end

-- What a merchant adds to the shelves at this rank, and the recipe that comes with it.
local function opens(merchantId: string, rank: any, db: Db): { string }
	local out: { string } = {}
	local function add(name: string)
		if not table.find(out, name) then
			table.insert(out, name)
		end
	end
	for _, row in db.merchant.stock[merchantId] do
		if row.min_rank == rank.rank then
			local more = false
			for _, other in db.merchant.stock[merchantId] do
				more = more
					or (other.ref == row.ref and other.rarity == row.rarity and other.min_rank < row.min_rank)
			end
			local quality = (if more then "more " else "")
				.. if row.rarity == 1 then "" else db.hub.rarities[row.rarity].name .. " "
			if row.entry_type == "item" then
				add(quality .. db.hub.profile.items.templates[row.ref].name)
			else
				add(quality .. row.ref)
			end
		end
	end
	if rank.recipe ~= "" then
		add("a new recipe")
	end
	return out
end

local function questView(c: any, have: number): any
	return {
		id = c.id,
		name = c.name,
		description = c.description,
		goal = c.goal,
		have = have,
		need = c.count,
		gold = c.gold,
		rep = c.rep,
	}
end

function QuestModel.view(profile: Profile.Profile, now: number, db: Db): View
	local state, contracts = profile.contracts, db.merchant.contracts
	local view: View = {
		guilds = {},
		held = {},
		offers = {},
		most = Contracts.HOLD,
		resetIn = (Contracts.day(now) + 1) * 86400 - now,
	}
	local speaker: { [string]: string } = {}
	for _, m in db.merchant.merchants do
		local guild = db.merchant.guildOf[m.id]
		local ranks, rank = contracts.ranks[guild], Contracts.rank(state, guild, contracts)
		local quest = Contracts.quest(state, guild, contracts)
		local after = ranks[rank + 1]
		speaker[guild] = m.name
		table.insert(view.guilds, {
			merchant = m.id,
			name = m.name,
			title = m.title,
			guild = guild,
			rank = rank,
			rankName = if rank > 0 then ranks[rank].title_name else "Stranger",
			rep = state.rep[guild] or 0,
			from = if rank > 0 then ranks[rank].rep else 0,
			to = if after then after.rep else nil,
			opens = if after then opens(m.id, after, db) else {},
			quest = if quest then questView(quest, state.part[guild] or 0) else nil,
			step = math.min((state.steps[guild] or 0) + 1, #contracts.quests[guild]),
			steps = #contracts.quests[guild],
		})
	end
	for _, id in state.held do
		local c = contracts.byId[id]
		-- one that the game no longer has can still be handed back
		local row: any = questView(c or {
			id = id,
			name = "An old request",
			description = "Nobody remembers what this was about. Give it back.",
			goal = "",
			count = 1,
			gold = 0,
			rep = 0,
		}, 0)
		row.merchant = if c then speaker[c.guild] else ""
		table.insert(view.held, row)
	end
	for _, id in state.offers do
		local c = contracts.byId[id]
		if c then
			local row: any = questView(c, 0)
			row.merchant = speaker[c.guild]
			table.insert(view.offers, row)
		end
	end
	return view
end

-- The raid ---------------------------------------------------------------------------------------------

export type Raid = { tracker: Contracts.Tracker, brought: { [string]: number } } -- brought: units by template

local function units(inv: Inventory.Inventory): { [string]: number }
	local out: { [string]: number } = {}
	for _, item in Inventory.allItems(inv) do
		out[item.templateId] = (out[item.templateId] or 0) + item.quantity
	end
	return out
end

-- A player goes in with `inv`.
function QuestModel.enter(profile: Profile.Profile, inv: Inventory.Inventory, db: Db): Raid
	return { tracker = Contracts.track(profile.contracts, db.merchant.contracts), brought = units(inv) }
end

-- Counted by kind and not by item: stacks get poured together, so which bandage was found can't be told.
local function found(raid: Raid, inv: Inventory.Inventory, db: Db): { Contracts.Carried }
	local out: { Contracts.Carried } = {}
	for templateId, n in units(inv) do
		local more = n - (raid.brought[templateId] or 0)
		if more > 0 then
			table.insert(out, {
				templateId = templateId,
				family = db.hub.profile.items.templates[templateId].family,
				quantity = more,
			})
		end
	end
	return out
end

-- The list on screen: daily quests first.
function QuestModel.tasks(raid: Raid, inv: Inventory.Inventory, db: Db): { Task }
	local out: { Task } = {}
	local now = Contracts.progress(raid.tracker, found(raid, inv, db), nil, db.merchant.contracts)
	for _, id in raid.tracker.held do
		local c: any = db.merchant.contracts.byId[id]
		if c then
			table.insert(out, {
				id = id,
				name = c.name,
				description = c.description,
				goal = c.goal,
				have = now[id] or 0,
				need = c.count,
			})
		end
	end
	return out
end

-- Out alive by `how` with `inv`. Returns the profile with the pay in it, and what to tell the player.
function QuestModel.leave(
	profile: Profile.Profile,
	raid: Raid,
	inv: Inventory.Inventory,
	how: string,
	db: Db
): (Profile.Profile, string?)
	local contracts = db.merchant.contracts
	local state, reward =
		Contracts.bank(profile.contracts, raid.tracker, found(raid, inv, db), how, contracts)
	local out = withContracts(profile, state)
	if #reward.done == 0 then
		return out, nil
	end
	out.gold = math.min(profile.gold + reward.gold, db.hub.profile.p.max_gold)
	out.cosmetics = table.clone(profile.cosmetics)
	for _, title in reward.titles do
		out.cosmetics[title] = true
	end
	local names = {}
	for _, id in reward.done do
		table.insert(names, (contracts.byId[id] :: any).name)
	end
	local text = `Quest done: {table.concat(names, ", ")}. +{reward.gold} gold.`
	for _, r in reward.ranks do
		for _, m in db.merchant.merchants do
			if db.merchant.guildOf[m.id] == r.guild then
				text ..= ` {m.name} trusts you more and has new things for sale!`
			end
		end
	end
	return out, text
end

return QuestModel
