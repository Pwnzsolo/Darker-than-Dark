--!strict
-- What is saved for a player (K-6, K-10): stash, gold, class progress, loadouts, lineage, what they did
-- in town today, cosmetics and settings (with their keybinds, Core/Keybinds). Pure: no Roblox services. The server loads and saves these tables with session-locked DataStores; they hold only
-- strings, numbers, booleans and tables with string keys or plain lists, so they survive JSON.
--
-- A Profile is also a RaidLedger.Profile (userId, items, activeRaid), so RaidLedger.escrow, join and
-- recover work on it directly. An item in a raid keeps its place in the stash, so it always fits when a
-- crashed raid gives it back.
--
-- Functions that change a profile return a changed copy and leave the original alone. Save the copy or
-- drop it: there is no half-applied state.
local Ancestry = require("./Ancestry")
local Belt = require("./Belt")
local Contracts = require("./Contracts")
local Inventory = require("./Inventory")
local RaidLedger = require("./RaidLedger")

local Profile = {}

Profile.VERSION = 5
Profile.MAX_KEYS = 20 -- keys a loadout can take along

export type Spot = { x: number, y: number, rotated: boolean }

-- What a class takes into its next raid. It points at items in the stash; it doesn't hold them, so a uid
-- here may be gone by now. HubModel.open leaves out what can't be used.
export type Loadout = {
	equipped: { [string]: string }, -- slot -> uid
	belt: { [string]: string }, -- "1" to "5" -> uid (string keys: a list with gaps doesn't survive JSON)
	keys: { string }, -- uids for the keyring
	abilities: { string },
	talents: { string }, -- the points put in for this class
	ultimate: string?,
}

-- One player's half of a trade that both have agreed to. While it is in the profile nothing has changed hands yet;
-- the record of the deal says whether it goes through (Core/SaveRecord.decide, Saves.deal).
export type Deal = {
	id: string,
	give: { [string]: number }, -- uid -> units
	get: { RaidLedger.Item },
	gold: number, -- added; negative is paid
}

export type Profile = {
	version: number,
	userId: number,
	items: { [string]: RaidLedger.Item }, -- by uid
	activeRaid: string?,
	stash: { [string]: Spot }, -- by uid
	overflow: { string }, -- uids that did not fit in the stash; nothing is thrown away
	gold: number,
	classes: { [string]: { level: number, xp: number, learned: { string } } }, -- learned: abilities chosen
	classId: string?, -- the class last picked
	loadouts: { [string]: Loadout }, -- by class
	lineage: string, -- Ancestry.encode; read it with Ancestry.decode
	looks: { string }, -- appearance picks, see Ancestry.keepLooks
	bought: { period: number, count: { [string]: number } }, -- Merchant.Bought
	contracts: Contracts.State,
	deal: Deal?, -- a trade with another player that is being signed (Core/Trade)
	unlocked: { [string]: boolean }, -- classes that were earned (Core/Unlocks); the starters are not in it
	cosmetics: { [string]: boolean }, -- owned ids, always starting "cos_"; never anything that affects play
	settings: { [string]: any }, -- flat: strings, numbers and booleans
}

export type Db = {
	items: Inventory.Db,
	p: { [string]: number },
	classes: { [string]: any },
	maxRarity: number,
}

-- What a raid did to one player's items. Build it with Profile.raidResult.
export type RaidResult = {
	raidId: string,
	userId: number,
	ended: boolean, -- the raid is over for this player (extracted, or it closed)
	kept: { { uid: string, quantity: number, wear: number? } }, -- their own items, brought back out; arrows get used up
	gained: { RaidLedger.Item }, -- looted from others or found, or split off a stack that is still there
	reduced: { { uid: string, quantity: number } }?, -- still in the raid with fewer units
	lost: { string }, -- taken by others, or destroyed
}

type Step = (raw: any) -> any

-- Build the lookups from Inventory.db and the generated Profile/Rules, Classes and Rarities tables.
function Profile.db(items: Inventory.Db, ruleRows: { any }, classRows: { any }, rarityRows: { any }): Db
	local db: Db = { items = items, p = {}, classes = {}, maxRarity = 0 }
	for _, r in ruleRows do
		db.p[r.param] = r.value
	end
	for _, c in classRows do
		db.classes[c.id] = c
	end
	for _, r in rarityRows do
		db.maxRarity = math.max(db.maxRarity, r.rarity)
	end
	return db
end

-- The string keys of a table, in order; anything under another kind of key is dropped from it.
function Profile.keysOf(t: { [any]: any }): { string }
	local out: { string } = {}
	local odd = {}
	for k in t do
		if type(k) == "string" then
			table.insert(out, k)
		else
			table.insert(odd, k)
		end
	end
	for _, k in odd do
		t[k] = nil
	end
	table.sort(out)
	return out
end

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

function Profile.new(userId: number, db: Db): Profile
	local p: Profile = {
		version = Profile.VERSION,
		userId = userId,
		items = {},
		activeRaid = nil,
		stash = {},
		overflow = {},
		gold = 0,
		classes = {},
		classId = nil,
		loadouts = {},
		lineage = Ancestry.encode(Ancestry.default()),
		looks = {},
		bought = { period = -1, count = {} },
		contracts = Contracts.newState(),
		unlocked = {},
		cosmetics = {},
		settings = {},
	}
	for id in db.classes do
		p.classes[id] = { level = 1, xp = 0, learned = {} }
	end
	return p
end

-- Migration --------------------------------------------------------------------------------------

-- MIGRATIONS[n] turns a version n profile into version n + 1 (it may change the copy it is given). When
-- the shape of Profile changes: raise VERSION, add the step here, and add a saved example of the old
-- version to the tests.
-- Write the values out: a step must keep giving what that version had, whatever the code does later.
local MIGRATIONS: { [number]: Step } = {
	[1] = function(p: any): any
		p.loadouts = {}
		p.lineage = "hearthkin:100"
		p.looks = {}
		p.bought = { period = -1, count = {} }
		p.contracts = { day = -1, offers = {}, held = {}, rep = {} }
		return p
	end,
	-- Perks became talents, and new abilities are chosen (D-045).
	[2] = function(p: any): any
		for _, l in p.loadouts do
			l.perks = nil
			l.talents = {}
		end
		for _, c in p.classes do
			c.learned = {}
		end
		return p
	end,
	-- The merchants' own quests (D-053).
	[3] = function(p: any): any
		if type(p.contracts) == "table" then
			p.contracts.steps = {}
			p.contracts.part = {}
		end
		return p
	end,
	-- Classes are earned (D-060): whoever played one before keeps it.
	[4] = function(p: any): any
		p.unlocked = {}
		for id, c in if type(p.classes) == "table" then p.classes else {} do
			if type(c) == "table" and ((tonumber(c.level) or 1) > 1 or (tonumber(c.xp) or 0) > 0) then
				p.unlocked[id] = true
			end
		end
		if type(p.classId) == "string" then
			p.unlocked[p.classId] = true
		end
		return p
	end,
}

-- Run the steps from a profile's version up to `target`. Profile.migrate with the steps spelled out.
function Profile.runMigrations(raw: any, steps: { [number]: Step }, target: number): (any?, string?)
	if type(raw) ~= "table" or type(raw.version) ~= "number" or raw.version < 1 or raw.version % 1 ~= 0 then
		return nil, "not a profile"
	end
	if raw.version > target then
		return nil, "saved by a newer version"
	end
	local p = deepCopy(raw)
	for v = raw.version, target - 1 do
		local step = steps[v]
		if step == nil then
			return nil, "no migration from version " .. v
		end
		p = step(p)
		p.version = v + 1
	end
	return p, nil
end

-- Bring a saved profile up to date. On an error keep the player out and don't save: the data is either
-- broken or newer than this server. Run Profile.validate on the result.
function Profile.migrate(raw: any): (Profile?, string?)
	return Profile.runMigrations(raw, MIGRATIONS, Profile.VERSION)
end

-- Stash ------------------------------------------------------------------------------------------

-- The stash as an Inventory grid. Fails on anything outside the grid or overlapping.
local function buildGrid(p: Profile, db: Db): (Inventory.Grid?, string?)
	local g = Inventory.grid.new(db.p.stash_w, db.p.stash_h)
	for uid, spot in p.stash do
		local item = p.items[uid]
		if item == nil then
			return nil, "stash place without an item: " .. uid
		end
		local t = db.items.templates[item.templateId]
		if not Inventory.grid.put(g, item :: any, t, spot.x, spot.y, spot.rotated) then
			return nil, "outside the stash or overlapping: " .. uid
		end
	end
	return g, nil
end

-- Give every item without a place one: the free spots first, then the overflow. Biggest items go first.
local function settle(p: Profile, db: Db)
	local g = assert(buildGrid(p, db))
	local loose: { RaidLedger.Item } = {}
	for uid, item in p.items do
		if p.stash[uid] == nil then
			table.insert(loose, item)
		end
	end
	local function area(item: RaidLedger.Item): number
		local t: any = db.items.templates[item.templateId]
		return t.grid_w * t.grid_h
	end
	table.sort(loose, function(a: RaidLedger.Item, b: RaidLedger.Item): boolean
		local sizeA: number, sizeB: number = area(a), area(b)
		if sizeA == sizeB then
			return a.uid < b.uid
		end
		return sizeA > sizeB
	end)
	p.overflow = {}
	for _, item in loose do
		if Inventory.grid.firstFit(g, item :: any, db.items.templates[item.templateId]) then
			local spot = g.placed[item.uid]
			p.stash[item.uid] = { x = spot.x, y = spot.y, rotated = spot.rotated }
		else
			table.insert(p.overflow, item.uid)
		end
	end
end

-- Move an item to a cell of the stash, from the overflow or elsewhere in the stash. Items in a raid stay
-- where they are.
function Profile.move(
	profile: Profile,
	db: Db,
	uid: string,
	x: number,
	y: number,
	rotated: boolean
): (Profile?, string?)
	local item = profile.items[uid]
	if item == nil then
		return nil, "not_owned"
	end
	if item.raid ~= nil then
		return nil, "in_raid"
	end
	if x % 1 ~= 0 or y % 1 ~= 0 then
		return nil, "does_not_fit" -- half a cell would slip past the overlap check
	end
	local p: Profile = deepCopy(profile)
	p.stash[uid] = { x = x, y = y, rotated = rotated }
	if buildGrid(p, db) == nil then
		return nil, "does_not_fit"
	end
	settle(p, db)
	return p, nil
end

-- Split `quantity` units off a stack at home into a new one with this uid, such as three bandages for the
-- belt. Refused when there is no room in the stash for a second stack.
function Profile.split(
	profile: Profile,
	db: Db,
	uid: string,
	quantity: number,
	newUid: string
): (Profile?, string?)
	local item = profile.items[uid]
	if item == nil then
		return nil, "not_owned"
	elseif item.raid ~= nil then
		return nil, "in_raid"
	elseif profile.deal ~= nil then
		return nil, "trading"
	elseif quantity % 1 ~= 0 or quantity < 1 or quantity >= item.quantity then
		return nil, "bad_quantity"
	elseif profile.items[newUid] ~= nil then
		return nil, "duplicate_uid"
	end
	local p: Profile = deepCopy(profile)
	local part = deepCopy(item)
	part.uid, part.quantity = newUid, quantity
	p.items[uid].quantity -= quantity
	p.items[newUid] = part
	settle(p, db)
	if p.stash[newUid] == nil then
		return nil, "no_space"
	end
	return p, nil
end

-- Players clear their overflow before the next raid, which keeps the saved profile small.
function Profile.canQueue(profile: Profile): boolean
	return #profile.overflow == 0 and profile.activeRaid == nil
end

-- Validation -------------------------------------------------------------------------------------

local function isInt(v: any, lo: number, hi: number): boolean
	return type(v) == "number" and v >= lo and v <= hi and v % 1 == 0
end

local MAX_TEXT = 64 -- longest id or uid
local MAX_PICKS = 20 -- more abilities or talents than a class can ever have

local function isText(v: any): boolean
	return type(v) == "string" and v ~= "" and #v <= MAX_TEXT
end

-- A plain list of at most `most` ids.
local function isList(v: any, most: number): boolean
	if type(v) ~= "table" or #v > most then
		return false
	end
	local n = 0
	for _, id in v do
		n += 1
		if not isText(id) then
			return false
		end
	end
	return n == #v
end

-- At most `most` whole numbers from 0 up, by id.
local function isCounts(v: any, most: number): boolean
	if type(v) ~= "table" then
		return false
	end
	local n = 0
	for id, count in v do
		n += 1
		if n > most or not isText(id) or not isInt(count, 0, 2 ^ 53) then
			return false
		end
	end
	return true
end

-- Only the shape: what a loadout points at may be gone, and HubModel.open sorts that out.
local function isLoadout(l: any, class: any): boolean
	if type(l) ~= "table" or type(l.equipped) ~= "table" or type(l.belt) ~= "table" then
		return false
	end
	for slot, uid in l.equipped do
		if Inventory.SLOTS[slot] == nil or not isText(uid) then
			return false
		end
	end
	for slot, uid in l.belt do
		local n = if type(slot) == "string" then tonumber(slot) else nil
		if not isInt(n, 1, Belt.SLOTS) or slot ~= tostring(n) or not isText(uid) then
			return false
		end
	end
	return isList(l.keys, Profile.MAX_KEYS)
		and isList(l.abilities, class.ability_slots)
		and isList(l.talents, MAX_PICKS)
		and (l.ultimate == nil or isText(l.ultimate))
end

local function checkItem(uid: any, item: any, db: Db): string?
	if type(uid) ~= "string" or uid == "" or type(item) ~= "table" then
		return "bad item entry"
	end
	if item.uid ~= uid then
		return "item id does not match its key: " .. uid -- the same item stored twice
	end
	local t = db.items.templates[item.templateId]
	if t == nil then
		return "unknown item template on " .. uid
	end
	if not isInt(item.quantity, 1, t.stack_max) then
		return "bad quantity on " .. uid
	end
	if not isInt(item.rarity, 0, db.maxRarity) then
		return "bad rarity on " .. uid
	end
	if item.wear ~= nil and not isInt(item.wear, 1, t.durability) then
		return "bad wear on " .. uid
	end
	if item.raid ~= nil and type(item.raid) ~= "string" then
		return "bad raid mark on " .. uid
	end
	if item.affixes ~= nil then
		if type(item.affixes) ~= "table" then
			return "bad affixes on " .. uid
		end
		for k, v in item.affixes do
			if type(k) ~= "string" or type(v) ~= "number" or v ~= v or math.abs(v) == math.huge then
				return "bad affixes on " .. uid
			end
		end
	end
	return nil
end

-- Why this item can't be saved, or nil if it can.
function Profile.fault(item: any, db: Db): string?
	return checkItem(item.uid, item, db)
end

-- Only a deal that can still be carried out in full.
local function checkDeal(p: any, db: Db): string?
	local d = p.deal
	if d == nil then
		return nil
	elseif
		type(d) ~= "table"
		or not isText(d.id)
		or type(d.give) ~= "table"
		or type(d.get) ~= "table"
		or not isInt(d.gold, -db.p.max_gold, db.p.max_gold)
		or not isInt(p.gold + d.gold, 0, db.p.max_gold)
		or p.activeRaid ~= nil
	then
		return "bad deal"
	end
	for uid, units in d.give do
		local item = p.items[uid]
		if item == nil or item.raid ~= nil or not isInt(units, 1, item.quantity) then
			return "bad deal: gives " .. tostring(uid)
		end
	end
	for _, item in d.get do
		local uid = if type(item) == "table" then item.uid else nil
		if checkItem(uid, item, db) or item.raid ~= nil or p.items[uid] ~= nil then
			return "bad deal: gets " .. tostring(uid)
		end
	end
	return nil
end

-- Is this a possible state? Run it after migrate and before every save.
function Profile.validate(profile: any, db: Db): (boolean, string?)
	local p = profile
	if type(p) ~= "table" or p.version ~= Profile.VERSION then
		return false, "wrong version"
	end
	for _, field in { "items", "stash", "overflow", "classes", "loadouts", "cosmetics", "settings" } do
		if type(p[field]) ~= "table" then
			return false, "missing " .. field
		end
	end
	if type(p.userId) ~= "number" or p.userId % 1 ~= 0 then
		return false, "bad userId" -- test players in Studio have negative ids
	end
	if p.activeRaid ~= nil and type(p.activeRaid) ~= "string" then
		return false, "bad activeRaid"
	end
	if not isInt(p.gold, 0, db.p.max_gold) then
		return false, "bad gold"
	end

	for uid, item in p.items do
		local err = checkItem(uid, item, db)
		if err then
			return false, err
		end
	end
	for uid, spot in p.stash do
		if
			type(spot) ~= "table" or not (isInt(spot.x, 1, db.p.stash_w) and isInt(spot.y, 1, db.p.stash_h))
		then
			return false, "outside the stash: " .. tostring(uid)
		end
		if type(spot.rotated) ~= "boolean" then
			return false, "bad stash place: " .. tostring(uid)
		end
	end
	local _, gridErr = buildGrid(p, db)
	if gridErr then
		return false, gridErr
	end
	local over: { [string]: boolean } = {}
	for _, uid in p.overflow do
		if over[uid] or p.items[uid] == nil or p.stash[uid] ~= nil then
			return false, "bad overflow entry: " .. tostring(uid)
		end
		over[uid] = true
	end
	for uid in p.items do
		if p.stash[uid] == nil and not over[uid] then
			return false, "item without a place: " .. uid
		end
	end

	local dealErr = checkDeal(p, db)
	if dealErr then
		return false, dealErr
	end

	for id, c in p.classes do
		if db.classes[id] == nil or type(c) ~= "table" then
			return false, "unknown class: " .. tostring(id)
		end
		if
			not isInt(c.level, 1, db.p.max_level)
			or not isInt(c.xp, 0, 2 ^ 53)
			or not isList(c.learned, MAX_PICKS)
		then
			return false, "bad progress for " .. id
		end
	end
	if p.classId ~= nil and not isText(p.classId) then
		return false, "bad classId"
	end
	if type(p.unlocked) ~= "table" then
		return false, "bad unlocked"
	end
	for id, on in p.unlocked do
		if not isText(id) or on ~= true then
			return false, "bad unlocked"
		end
	end
	for id, l in p.loadouts do
		if db.classes[id] == nil or not isLoadout(l, db.classes[id]) then
			return false, "bad loadout for " .. tostring(id)
		end
	end
	if type(p.lineage) ~= "string" or #p.lineage > 100 or not isList(p.looks, 16) then
		return false, "bad lineage"
	end
	local bought, contracts = p.bought, p.contracts
	if type(bought) ~= "table" or not isInt(bought.period, -1, 2 ^ 53) or not isCounts(bought.count, 100) then
		return false, "bad purchases"
	end
	if
		type(contracts) ~= "table"
		or not isInt(contracts.day, -1, 2 ^ 53)
		or not isList(contracts.offers, Contracts.OFFERS)
		or not isList(contracts.held, Contracts.HOLD)
		or not isCounts(contracts.rep, 16)
		or not isCounts(contracts.steps, 16)
		or not isCounts(contracts.part, 16)
	then
		return false, "bad contracts"
	end
	for id, owned in p.cosmetics do
		if type(id) ~= "string" or string.sub(id, 1, 4) ~= "cos_" or owned ~= true then
			return false, "not a cosmetic: " .. tostring(id)
		end
	end
	local settings = 0
	for k, v in p.settings do
		settings += 1
		local kind = type(v)
		local plain = kind == "boolean" or (kind == "string" and #v <= 100) or (kind == "number" and v == v)
		if type(k) ~= "string" or #k > 50 or not plain or settings > db.p.max_settings then
			return false, "bad setting: " .. tostring(k)
		end
	end
	return true, nil
end

-- Trades -----------------------------------------------------------------------------------------

-- One exchange in town (K-17): gold, items given up, new items and changed items, all or nothing.
-- Merchants, the crafter and the smith only change profiles through this.
export type Trade = {
	gold: number, -- added; negative is paid
	take: { [string]: number }?, -- uid -> units
	give: { { templateId: string, rarity: number, quantity: number, affixes: { [string]: number }? } }?,
	change: { RaidLedger.Item }?, -- owned items as they should become, by uid
}

-- New units top up stacks at home first, but one on a loadout's belt only as far as the belt holds;
-- `newUid` supplies ids for the rest. Refused with "no_space"
-- when something new would not fit in the stash, and always refused during a raid.
function Profile.trade(profile: Profile, db: Db, trade: Trade, newUid: (() -> string)?): (Profile?, string?)
	if profile.activeRaid ~= nil then
		return nil, "in_raid"
	elseif profile.deal ~= nil then
		return nil, "trading"
	end
	local p: Profile = deepCopy(profile)
	p.gold += trade.gold
	if p.gold < 0 then
		return nil, "not_enough_gold"
	elseif not isInt(p.gold, 0, db.p.max_gold) then
		return nil, "bad_gold"
	end
	for uid, quantity in trade.take or {} :: { [string]: number } do
		local item = p.items[uid]
		if item == nil then
			return nil, "not_owned"
		elseif item.raid ~= nil then
			return nil, "in_raid"
		elseif not isInt(quantity, 1, item.quantity) then
			return nil, "bad_quantity"
		end
		item.quantity -= quantity
		if item.quantity == 0 then
			p.items[uid] = nil
			p.stash[uid] = nil
		end
	end
	for _, new in trade.change or {} :: { RaidLedger.Item } do
		local old = p.items[new.uid]
		if old == nil then
			return nil, "not_owned"
		elseif old.raid ~= nil or new.raid ~= nil then
			return nil, "in_raid"
		elseif new.templateId ~= old.templateId or new.quantity ~= old.quantity then
			return nil, "bad_change" -- units only come and go through take and give
		elseif checkItem(new.uid, new, db) then
			return nil, "bad_item"
		end
		p.items[new.uid] = deepCopy(new)
	end
	local belted: { [string]: boolean } = {}
	for _, loadout in p.loadouts do
		for _, uid in loadout.belt do
			belted[uid] = true
		end
	end
	local added: { [string]: boolean } = {}
	for _, new in trade.give or {} :: { any } do
		local t = db.items.templates[new.templateId]
		if t == nil or not isInt(new.quantity, 1, 1e6) then
			return nil, "bad_item"
		end
		local left = new.quantity
		if t.stack_max > 1 and new.affixes == nil then
			for uid, item in p.items do
				if
					item.templateId == new.templateId
					and item.rarity == new.rarity
					and item.affixes == nil
					and item.raid == nil
				then
					local most = if belted[uid] then Belt.limit(db.items, new.templateId) else t.stack_max
					local n = math.clamp(most - item.quantity, 0, left)
					item.quantity += n
					left -= n
				end
			end
		end
		while left > 0 do
			local uid = assert(newUid, "giving items needs newUid")()
			local item: RaidLedger.Item = {
				uid = uid,
				templateId = new.templateId,
				rarity = new.rarity,
				quantity = math.min(left, t.stack_max),
				affixes = deepCopy(new.affixes),
			}
			if p.items[uid] ~= nil or profile.items[uid] ~= nil then
				return nil, "duplicate_uid"
			elseif checkItem(uid, item, db) then
				return nil, "bad_item"
			end
			p.items[uid] = item
			added[uid] = true
			left -= item.quantity
		end
	end
	settle(p, db)
	for _, uid in p.overflow do
		if added[uid] then
			return nil, "no_space"
		end
	end
	return p, nil
end

-- Deals between players --------------------------------------------------------------------------------

-- Write a deal into a profile. Refused if it couldn't be carried out in full, or if what they get has no room.
function Profile.sign(profile: Profile, db: Db, deal: Deal): (Profile?, string?)
	if profile.activeRaid ~= nil then
		return nil, "in_raid"
	elseif profile.deal ~= nil then
		return nil, "trading"
	end
	if profile.gold + deal.gold < 0 then
		return nil, "not_enough_gold"
	end
	local p: Profile = deepCopy(profile)
	p.deal = deepCopy(deal)
	if checkDeal(p, db) then
		return nil, "bad_deal"
	end
	local after = Profile.finishDeal(p, db, true)
	for _, item in deal.get do
		if after.stash[item.uid] == nil then
			return nil, "no_space"
		end
	end
	return p, nil
end

-- The deal is decided: `done` carries it out, otherwise everything stays as it was. Like Profile.unmark this one is for
-- a profile straight from the store, before Profile.repair, so it trusts nothing.
function Profile.endDeal(raw: Profile, done: boolean): Profile
	local p: any = deepCopy(raw)
	local deal = p.deal
	p.deal = nil
	if not done or type(deal) ~= "table" then
		return p
	end
	for uid, units in deal.give do
		local item = p.items[uid]
		if type(item) == "table" then
			item.quantity -= units
			if item.quantity <= 0 then
				p.items[uid], p.stash[uid] = nil, nil
			end
		end
	end
	for _, item in deal.get do
		p.items[item.uid] = item
	end
	p.gold += deal.gold
	return p
end

-- The same for a profile in use.
function Profile.finishDeal(profile: Profile, db: Db, done: boolean): Profile
	local p = Profile.endDeal(profile, done)
	settle(p, db)
	return p
end

-- Raids ------------------------------------------------------------------------------------------

-- The part of a profile RaidLedger works on, copied. RaidLedger changes profiles in place, so the raid
-- server plays on one snapshot and takes another before each call to compare with.
function Profile.snapshot(profile: RaidLedger.Profile): RaidLedger.Profile
	return { userId = profile.userId, items = deepCopy(profile.items), activeRaid = profile.activeRaid }
end

-- What RaidLedger.extract or RaidLedger.close did to one player: their ledger profile before and after.
function Profile.raidResult(raidId: string, before: RaidLedger.Profile, after: RaidLedger.Profile): RaidResult
	local r: RaidResult = {
		raidId = raidId,
		userId = before.userId,
		ended = before.activeRaid == raidId and after.activeRaid ~= raidId,
		kept = {},
		gained = {},
		reduced = nil,
		lost = {},
	}
	local reduced = {}
	for uid, item in before.items do
		local now = after.items[uid]
		if now == nil then
			table.insert(r.lost, uid)
		elseif item.raid == raidId and now.raid ~= raidId then
			table.insert(r.kept, { uid = uid, quantity = now.quantity, wear = now.wear })
		elseif item.raid == raidId and now.quantity < item.quantity then
			table.insert(reduced, { uid = uid, quantity = now.quantity })
		end
	end
	for uid, item in after.items do
		if before.items[uid] == nil then
			table.insert(r.gained, deepCopy(item))
		end
	end
	r.reduced = reduced
	return r
end

-- Apply a raid's outcome to the saved profile. Save the copies in the order RaidLedger.extract returned
-- (givers first), and stop at the first error: a receiver must never be saved when a giver was refused.
--
-- Safe to repeat and safe after a crash:
--   * items are only gained while the profile is still in that raid. Applying it takes the profile out,
--     and so does RaidLedger.recover, so a repeat or a late result is refused;
--   * an item is only lost while it is still marked for that raid. If recover already gave it back, the
--     result is refused instead of taking it;
--   * losing an item that is already gone changes nothing, so a giver can be retried.
function Profile.applyRaidResult(profile: Profile, result: RaidResult, db: Db): (Profile?, string?)
	local reduced = result.reduced or {}
	if result.userId ~= profile.userId then
		return nil, "wrong_player"
	end
	local inRaid = profile.activeRaid == result.raidId
	if not inRaid and (result.ended or #result.gained > 0 or #reduced > 0 or #result.kept > 0) then
		return nil, "not_in_raid"
	end
	local p: Profile = deepCopy(profile)
	for _, uid in result.lost do
		local item = p.items[uid]
		if item then
			if item.raid ~= result.raidId then
				return nil, "not_escrowed"
			end
			p.items[uid] = nil
			p.stash[uid] = nil
		end
	end
	for _, kept in result.kept do
		local item = p.items[kept.uid]
		if item == nil or item.raid ~= result.raidId then
			return nil, "not_escrowed"
		end
		item.raid = nil
		item.quantity = kept.quantity
		item.wear = kept.wear
		if checkItem(kept.uid, item, db) then
			return nil, "bad_item"
		end
	end
	for _, cut in reduced do
		local item = p.items[cut.uid]
		if item == nil or item.raid ~= result.raidId then
			return nil, "not_escrowed"
		end
		-- Never up: units that came from someone else only count once they are extracted.
		item.quantity = math.min(item.quantity, cut.quantity)
		if checkItem(cut.uid, item, db) then
			return nil, "bad_item"
		end
	end
	for _, item in result.gained do
		if p.items[item.uid] ~= nil then
			return nil, "duplicate_uid"
		end
		if checkItem(item.uid, item, db) then
			return nil, "bad_item"
		end
		if item.raid ~= nil and item.raid ~= result.raidId then
			return nil, "in_raid"
		end
		local own = deepCopy(item) -- keeps its mark if it is still lying in the raid
		p.items[item.uid] = own
	end
	if result.ended then
		p.activeRaid = nil
	end
	settle(p, db)
	return p, nil
end

-- A raid whose server is gone gives back what went in and nothing else (D-007). `left` holds how many units of
-- an item may still come back; an item it doesn't name comes back whole (Core/RaidClaims, Core/SaveRecord).
-- This one is for a profile straight from the store, before Profile.repair: it only takes marks and items away.
function Profile.unmark(raw: Profile, raidId: string, left: { [string]: number }): Profile
	local p: any = deepCopy(raw)
	for uid, item in p.items do
		if type(item) == "table" and item.raid == raidId then
			local units = math.min(item.quantity, left[uid] or item.quantity)
			if units > 0 then
				item.raid, item.quantity = nil, units
			else
				p.items[uid], p.stash[uid] = nil, nil
			end
		end
	end
	if p.activeRaid == raidId then
		p.activeRaid = nil
	end
	return p
end

-- The same for a profile in use.
function Profile.returnFromRaid(profile: Profile, db: Db, raidId: string, left: { [string]: number }): Profile
	local p = Profile.unmark(profile, raidId, left)
	settle(p, db)
	return p
end

-- The raids a saved profile is still marked for.
function Profile.raidsOf(profile: Profile): { string }
	local found: { [string]: boolean } = {}
	if profile.activeRaid then
		found[profile.activeRaid] = true
	end
	for _, item: any in profile.items do
		if type(item) == "table" and item.raid then
			found[item.raid] = true
		end
	end
	local out = {}
	for id in found do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

-- Repair -----------------------------------------------------------------------------------------

-- Something from a save that this version of the game can't use. It is kept beside the profile, and an item or a
-- class comes back by itself once the game knows it again.
export type Aside = { kind: string, id: string, value: any, why: string }

-- Make a migrated profile fit the current data, so a removed item, a smaller stash or a lower limit never keeps a
-- player out. Nothing is thrown away: what doesn't fit goes on the list. Returns nil only if even that fails.
function Profile.repair(raw: Profile, db: Db, before: { Aside }?): (Profile?, { Aside }, string?)
	local p: any = deepCopy(raw)
	local fresh: any = Profile.new(if isInt(p.userId, -(2 ^ 53), 2 ^ 53) then p.userId else 0, db)
	local aside: { Aside } = {}
	local function put(kind: string, id: any, value: any, why: string)
		table.insert(aside, { kind = kind, id = tostring(id), value = value, why = why })
	end
	for _, field in { "items", "stash", "overflow", "classes", "loadouts", "cosmetics", "settings" } do
		if type(p[field]) ~= "table" then
			if p[field] ~= nil then
				put(field, field, p[field], "not a table")
			end
			p[field] = {}
		end
	end

	-- what an earlier version of the game couldn't use
	for _, a in before or {} :: { Aside } do
		if a.kind == "item" and p.items[a.id] == nil and checkItem(a.id, a.value, db) == nil then
			p.items[a.id] = deepCopy(a.value)
		elseif a.kind == "class" and p.classes[a.id] == nil and db.classes[a.id] then
			p.classes[a.id] = deepCopy(a.value)
		else
			table.insert(aside, a)
		end
	end

	for _, uid in Profile.keysOf(p.items) do
		local item = p.items[uid]
		local t = if type(item) == "table" then db.items.templates[item.templateId] else nil
		if t then
			if type(item.wear) == "number" and item.wear > t.durability then
				item.wear = if t.durability > 0 then t.durability else nil
			end
			-- a stack bigger than stacks are now becomes several
			if isInt(item.quantity, t.stack_max + 1, 1e6) then
				local rest, n = item.quantity - t.stack_max, 0
				item.quantity = t.stack_max
				while rest > 0 do
					n += 1
					local id = uid .. "~" .. n
					if p.items[id] == nil then
						local part = deepCopy(item)
						part.uid, part.quantity = id, math.min(rest, t.stack_max)
						p.items[id] = part
						rest -= part.quantity
					end
				end
			end
		end
		local why = checkItem(uid, item, db)
		if why then
			put("item", uid, item, why)
			p.items[uid] = nil
		end
	end

	if checkDeal(p, db) then
		put("deal", "deal", p.deal, "bad deal")
		p.deal = nil
	end

	-- places in the stash: whoever doesn't fit gets a new one, or waits in the overflow
	local g = Inventory.grid.new(db.p.stash_w, db.p.stash_h)
	for _, uid in Profile.keysOf(p.stash) do
		local spot, item = p.stash[uid], p.items[uid]
		local ok = item ~= nil
			and type(spot) == "table"
			and isInt(spot.x, 1, db.p.stash_w)
			and isInt(spot.y, 1, db.p.stash_h)
			and type(spot.rotated) == "boolean"
		if
			not ok
			or not Inventory.grid.put(
				g,
				item,
				db.items.templates[item.templateId],
				spot.x,
				spot.y,
				spot.rotated
			)
		then
			p.stash[uid] = nil
		end
	end
	settle(p, db)

	if not isInt(p.gold, 0, db.p.max_gold) then
		put("gold", "gold", p.gold, "bad gold")
		p.gold = if type(p.gold) == "number" and p.gold == p.gold
			then math.floor(math.clamp(p.gold, 0, db.p.max_gold))
			else 0
	end
	for id in fresh.classes do
		p.classes[id] = p.classes[id] or fresh.classes[id] -- a class added after the last save
	end
	for _, id in Profile.keysOf(p.classes) do
		local c = p.classes[id]
		if db.classes[id] and type(c) == "table" and isInt(c.level, db.p.max_level + 1, 1e6) then
			put("level", id, c, "above the highest level")
			c = { level = db.p.max_level, xp = 0, learned = c.learned }
			p.classes[id] = c
		end
		if
			db.classes[id] == nil
			or type(c) ~= "table"
			or not isInt(c.level, 1, db.p.max_level)
			or not isInt(c.xp, 0, 2 ^ 53)
			or not isList(c.learned, MAX_PICKS)
		then
			put("class", id, c, "unknown class or bad progress")
			p.classes[id] = fresh.classes[id]
		end
	end
	for _, id in Profile.keysOf(p.loadouts) do
		if db.classes[id] == nil or not isLoadout(p.loadouts[id], db.classes[id]) then
			put("loadout", id, p.loadouts[id], "bad loadout")
			p.loadouts[id] = nil
		end
	end
	for _, id in Profile.keysOf(p.cosmetics) do
		if string.sub(id, 1, 4) ~= "cos_" or p.cosmetics[id] ~= true then
			put("cosmetic", id, p.cosmetics[id], "not a cosmetic")
			p.cosmetics[id] = nil
		end
	end

	-- the small parts: one that is wrong starts over
	for _, part in
		{
			{ "classId" },
			{ "unlocked" },
			{ "lineage", "looks" },
			{ "bought" },
			{ "contracts" },
			{ "settings" },
		}
	do
		local try: any = table.clone(fresh)
		for _, field in part do
			try[field] = p[field]
		end
		local ok, why = Profile.validate(try, db)
		if not ok then
			for _, field in part do
				put("field", field, p[field], why or "")
				p[field] = fresh[field]
			end
		end
	end
	local ok, why = Profile.validate(p, db)
	if not ok then
		return nil, before or {}, why
	end
	return p, aside, nil
end

return Profile
