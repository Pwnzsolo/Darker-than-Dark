--!strict
-- Guild contracts and reputation (GDD section 10, SPEC_CONTRACTS, K-21). Pure: no Roblox services.
--
-- Every day each player is offered a few contracts and may hold two. A contract must be done within one
-- raid, and only counts when the player gets out alive. The merchants' own quests (quests.csv) come one after the
-- other and add up over many raids, but what was done in a raid the player didn't leave alive is lost.
-- Rewards are gold, reputation (a merchant's trust: more on the shelves), cosmetic titles and recipes.
--
-- State is saved with the player and only changed by copy. Tracker lives on the raid server for one raid.
local Rng = require("./Rng")

local Contracts = {}

Contracts.HOLD = 2 -- most contracts held at once
Contracts.OFFERS = 5 -- new ones per day, at least one from each guild

export type Contract = {
	id: string,
	guild: string,
	name: string,
	description: string,
	goal: string, -- in a few words, for the list on screen
	kind: string, -- "kill" | "open" | "bring" | "extract"
	target: string,
	count: number,
	needs_layer: number,
	min_rank: number,
	weight: number,
	gold: number,
	rep: number,
}

-- One of a merchant's own quests: always on, one step after the other.
export type Quest = {
	id: string,
	guild: string,
	step: number,
	name: string,
	description: string,
	goal: string, -- in a few words, for the list on screen
	kind: string,
	target: string,
	count: number,
	gold: number,
	rep: number,
}

export type Rank = {
	guild: string,
	rank: number,
	rep: number,
	title: string,
	title_name: string,
	recipe: string,
}

export type Db = {
	list: { Contract },
	byId: { [string]: Contract },
	guilds: { any },
	ranks: { [string]: { Rank } }, -- by guild, lowest first
	quests: { [string]: { Quest } }, -- by guild, in order
}

export type State = {
	day: number,
	offers: { string },
	held: { string },
	rep: { [string]: number },
	steps: { [string]: number }, -- by guild: how many of the merchant's quests are done
	part: { [string]: number }, -- by guild: how far the current one is
}

-- What happens in a raid. The server sends the events that count for this player.
export type Event = { kind: "kill", enemy: string } | { kind: "open", id: any, what: string } -- id: the chest or gate, so each counts once

-- One stack the player carried out. `brought`: they had it when the raid began, so it doesn't count.
export type Carried = { templateId: string, family: string, quantity: number, brought: boolean? }

-- `held` has the merchants' current quests too; `before` is what earlier raids did for those.
export type Tracker = {
	held: { string },
	count: { [string]: number },
	before: { [string]: number },
	opened: { [any]: boolean },
}

export type Reward = {
	done: { string }, -- contract ids
	gold: number,
	rep: { [string]: number },
	titles: { string }, -- cosmetic ids, for Profile.cosmetics
	recipes: { string },
	ranks: { Rank }, -- reached now
}

function Contracts.db(contractRows: { any }, guildRows: { any }, rankRows: { any }, questRows: { any }): Db
	local db: Db = { list = contractRows, byId = {}, guilds = guildRows, ranks = {}, quests = {} }
	for _, c in contractRows do
		db.byId[c.id] = c
	end
	for _, g in guildRows do
		db.ranks[g.id] = {}
		db.quests[g.id] = {}
	end
	for _, q in questRows do
		db.byId[q.id] = q
		table.insert(db.quests[q.guild], q)
	end
	for _, r in rankRows do
		table.insert(db.ranks[r.guild], r)
	end
	return db
end

function Contracts.newState(): State
	return { day = -1, offers = {}, held = {}, rep = {}, steps = {}, part = {} }
end

local function copy(s: State): State
	return {
		day = s.day,
		offers = table.clone(s.offers),
		held = table.clone(s.held),
		rep = table.clone(s.rep),
		steps = table.clone(s.steps),
		part = table.clone(s.part),
	}
end

-- Reputation -------------------------------------------------------------------------------------

-- 0 for a stranger, then the rank from guild_ranks.csv.
function Contracts.rank(s: State, guild: string, db: Db): number
	local rank = 0
	for _, r in db.ranks[guild] do
		if (s.rep[guild] or 0) >= r.rep then
			rank = r.rank
		end
	end
	return rank
end

-- May the player use this recipe? Recipes no guild teaches are open to everyone.
function Contracts.knowsRecipe(s: State, recipeId: string, db: Db): boolean
	local taught = false
	for guild, ranks in db.ranks do
		for _, r in ranks do
			if r.recipe == recipeId then
				taught = true
				if (s.rep[guild] or 0) >= r.rep then
					return true
				end
			end
		end
	end
	return not taught
end

-- The daily board --------------------------------------------------------------------------------

function Contracts.day(now: number): number
	return math.floor(now / 86400)
end

local function pick(rng: Rng.Rng, pool: { Contract }): Contract?
	local total = 0
	for _, c in pool do
		total += c.weight
	end
	if total == 0 then
		return nil
	end
	local n = rng:int(0, total - 1)
	for _, c in pool do
		n -= c.weight
		if n < 0 then
			return c
		end
	end
	return nil
end

-- New offers when a new day has begun; otherwise the same state. Contracts already held stay, so a raid
-- that runs past midnight still counts. `now` is os.time(); `layers` is how deep the map goes, so
-- nobody is asked for something that isn't there.
function Contracts.refresh(s: State, userId: number, now: number, layers: number, db: Db): State
	local day = Contracts.day(now)
	if day == s.day then
		return s
	end
	local out = copy(s)
	out.day = day
	out.offers = {}
	local rng = Rng.new(day * 7919 + userId % 1000003 * 31)
	local function pool(guild: string?): { Contract }
		local list = {}
		for _, c in db.list do
			if
				(guild == nil or c.guild == guild)
				and c.needs_layer <= layers
				and c.min_rank <= Contracts.rank(s, c.guild, db)
				and not table.find(out.offers, c.id)
				and not table.find(out.held, c.id)
			then
				table.insert(list, c)
			end
		end
		return list
	end
	for i = 1, Contracts.OFFERS do
		local guild = db.guilds[i]
		local c = pick(rng, pool(if guild then guild.id else nil))
		if c then
			table.insert(out.offers, c.id)
		end
	end
	return out
end

function Contracts.accept(s: State, id: string): (State?, string?)
	local at = table.find(s.offers, id)
	if at == nil then
		return nil, "not_offered"
	elseif #s.held >= Contracts.HOLD then
		return nil, "too_many"
	end
	local out = copy(s)
	table.remove(out.offers, at)
	table.insert(out.held, id)
	return out, nil
end

-- Hand a contract back. It doesn't return to the board, so it can't be swapped around for free.
function Contracts.abandon(s: State, id: string): (State?, string?)
	local at = table.find(s.held, id)
	if at == nil then
		return nil, "not_held"
	end
	local out = copy(s)
	table.remove(out.held, at)
	return out, nil
end

-- The merchants' own quests ------------------------------------------------------------------------

-- What this guild's merchant asks for now; nil once everything is done.
function Contracts.quest(s: State, guild: string, db: Db): Quest?
	return db.quests[guild][(s.steps[guild] or 0) + 1]
end

-- One raid ----------------------------------------------------------------------------------------

function Contracts.track(s: State, db: Db): Tracker
	local t: Tracker = { held = table.clone(s.held), count = {}, before = {}, opened = {} }
	for _, g in db.guilds do
		local q = Contracts.quest(s, g.id, db)
		if q then
			table.insert(t.held, q.id)
			t.before[q.id] = s.part[g.id] or 0
		end
	end
	return t
end

-- "chest" covers every kind of chest: "chest_small", "chest_large".
local function opens(target: string, what: string): boolean
	return what == target or string.sub(what, 1, #target + 1) == target .. "_"
end

-- Something happened. Returns the contracts whose count went up, for a message on screen.
function Contracts.event(t: Tracker, e: Event, db: Db): { string }
	local out = {}
	if e.kind == "open" then
		if t.opened[e.id] then
			return out
		end
		t.opened[e.id] = true
	end
	for _, id in t.held do
		local c = db.byId[id]
		if
			c
			and c.kind == e.kind
			and (t.before[id] or 0) + (t.count[id] or 0) < c.count
			and ((e.kind == "kill" and e.enemy == c.target) or (e.kind == "open" and opens(c.target, e.what)))
		then
			t.count[id] = (t.count[id] or 0) + 1
			table.insert(out, id)
		end
	end
	return out
end

-- How far each held contract is. `items` is what the player carries now; `how` the exit they use, if any.
function Contracts.progress(t: Tracker, items: { Carried }, how: string?, db: Db): { [string]: number }
	local out = {}
	for _, id in t.held do
		local c = db.byId[id]
		if c then
			local n = (t.before[id] or 0) + (t.count[id] or 0)
			if c.kind == "bring" then
				for _, item in items do
					if not item.brought and (item.templateId == c.target or item.family == c.target) then
						n += item.quantity
					end
				end
			elseif c.kind == "extract" and how == c.target then
				n += 1
			end
			out[id] = math.min(n, c.count)
		end
	end
	return out
end

-- The player got out by `how` (an extractions.csv type) with these items: which contracts are done?
-- Don't call it for a player who died, or for a crashed raid.
function Contracts.finish(t: Tracker, items: { Carried }, how: string, db: Db): { string }
	local out = {}
	for id, n in Contracts.progress(t, items, how, db) do
		if n >= db.byId[id].count then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

local function newReward(): Reward
	return { done = {}, gold = 0, rep = {}, titles = {}, recipes = {}, ranks = {} }
end

local function earn(reward: Reward, id: string, c: any)
	table.insert(reward.done, id)
	reward.gold += c.gold
	reward.rep[c.guild] = (reward.rep[c.guild] or 0) + c.rep
end

local function raise(out: State, reward: Reward, db: Db)
	for guild, gain in reward.rep do
		local before = out.rep[guild] or 0
		out.rep[guild] = before + gain
		for _, r in db.ranks[guild] do
			if before < r.rep and before + gain >= r.rep then
				table.insert(reward.ranks, r)
				table.insert(reward.titles, r.title)
				if r.recipe ~= "" then
					table.insert(reward.recipes, r.recipe)
				end
			end
		end
	end
end

local function payHeld(out: State, reward: Reward, done: { string }, db: Db)
	for _, id in done do
		local at, c = table.find(out.held, id), db.byId[id]
		if at and c then
			table.remove(out.held, at)
			earn(reward, id, c)
		end
	end
end

-- Pay for finished daily contracts. Only pays for contracts still held, so doing it twice pays once.
function Contracts.settle(s: State, done: { string }, db: Db): (State, Reward)
	local out, reward = copy(s), newReward()
	payHeld(out, reward, done, db)
	raise(out, reward, db)
	return out, reward
end

-- The player got out alive: pay for everything finished and keep how far the merchants' quests are. Save the new state
-- together with the gold and titles, and call it once for each tracker.
function Contracts.bank(s: State, t: Tracker, items: { Carried }, how: string, db: Db): (State, Reward)
	local out, reward = copy(s), newReward()
	payHeld(out, reward, Contracts.finish(t, items, how, db), db)
	local now = Contracts.progress(t, items, how, db)
	for _, g in db.guilds do
		local q = Contracts.quest(s, g.id, db)
		local n = q and now[q.id]
		if q and n then
			if n >= q.count then
				out.steps[g.id] = (s.steps[g.id] or 0) + 1
				out.part[g.id] = nil
				earn(reward, q.id, q)
			else
				out.part[g.id] = if n > 0 then n else nil
			end
		end
	end
	raise(out, reward, db)
	return out, reward
end

-- Is this a possible state? For checking a saved profile.
function Contracts.check(s: any, db: Db): string?
	if type(s) ~= "table" or type(s.day) ~= "number" then
		return "bad_state"
	end
	for _, field in { "offers", "held", "rep", "steps", "part" } do
		if type(s[field]) ~= "table" then
			return "bad_state"
		end
	end
	if #s.held > Contracts.HOLD or #s.offers > Contracts.OFFERS then
		return "too_many"
	end
	local seen: { [any]: boolean } = {}
	for _, list in { s.offers, s.held } do
		for _, id in list do
			if type(id) ~= "string" or seen[id] then
				return "bad_contract" -- an id that no longer exists is fine: it is never done or paid
			end
			seen[id] = true
		end
	end
	for field, counts in { rep = s.rep, steps = s.steps, part = s.part } :: { [string]: any } do
		for guild, n in counts do
			if db.ranks[guild] == nil or type(n) ~= "number" or not (n >= 0) or n % 1 ~= 0 then
				return "bad_" .. field
			end
		end
	end
	return nil
end

return Contracts
