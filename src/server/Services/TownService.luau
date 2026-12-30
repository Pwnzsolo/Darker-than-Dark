--!strict
-- The stalls and the stash in the village. The rules are in Core/TownModel and Core/HubModel; this runs what a player
-- presses on the server's copy of their things and sends back what the open window shows (client/StallUi).
-- Clients send intents with the price they saw, and a changed price is refused.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Carry = require(Shared.Core.Carry)
local HubModel = require(Shared.Core.HubModel)
local QuestModel = require(Shared.Core.QuestModel)
local Rng = require(Shared.Core.Rng)
local RateLimit = require(Shared.Core.RateLimit)
local TownModel = require(Shared.Core.TownModel)
local Unlocks = require(Shared.Core.Unlocks)
local Db = require(Shared.Data.Db)
local Floors = require(Shared.Floors)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)

local TownService = {}

local STALLS = {
	stash = true,
	merchant = true,
	smith = true,
	crafter = true,
	build = true,
	quests = true,
	classes = true,
}
local db = Db.stalls
local stateEvent = Net.get("TownState")
local random = Random.new()

type Open = { stall: string, merchant: string }
local open: { [Player]: Open } = {}

local WHY = {
	class_locked = "You haven't earned that class yet.",
	class_cannot_use = "Your class can't use that.",
	in_overflow = "Make room in your stash first.",
	keyring_full = "Your keyring is full.",
	wrong_slot = "That can't be worn.",
	not_a_belt_item = "That doesn't go on your belt.",
	no_choice_left = "You have no new ability to choose yet.",
	already_known = "You know that one already.",
	not_offered = "That quest is no longer on the board.",
	too_many = "You already have two daily quests. Finish or give one back first.",
	not_held = "You no longer have that quest.",
	["too many talents"] = "You don't have that many talent points.",
}

local function town(rp: RaidPlayers.RaidPlayer): TownModel.Town
	-- with the loadout in it: a trade must not overfill a stack that is on the belt
	local profile = HubModel.save(rp.hub)
	return TownModel.new(profile, profile.bought)
end

local function inUse(rp: RaidPlayers.RaidPlayer): { [string]: boolean }
	local out = {}
	for _, uid in HubModel.raidItems(rp.hub) do
		out[uid] = true
	end
	return out
end

local function stashView(rp: RaidPlayers.RaidPlayer): any
	local v = HubModel.view(rp.hub, db.hub)
	local belt = {}
	for slot = 1, 5 do
		belt[slot] = v.belt[slot] or false -- a remote drops gaps in number keys
	end
	return {
		stash = v.stash,
		overflow = v.overflow,
		equipped = v.equipped,
		belt = belt,
		keys = v.keys,
		kit = Carry.needsKit(rp.hub),
		classes = v.classes,
	}
end

local function classesView(rp: RaidPlayers.RaidPlayer): any
	local how, earned = {}, {}
	for _, row in Db.unlocks do
		how[row.class] = row.how
		earned[row.class] = Unlocks.isOpen(Db.unlocks, rp.hub.profile.unlocked, row.class)
	end
	return {
		classes = HubModel.view(rp.hub, db.hub).classes,
		how = how,
		earned = earned,
		all = Config.AllClasses, -- a test build: every class can be played
	}
end

local function push(player: Player, rp: RaidPlayers.RaidPlayer, show: boolean?)
	local at = open[player]
	if not at then
		return
	end
	if at.stall == "quests" then
		local profile = QuestModel.refresh(rp.hub.profile, os.time(), #Floors, db)
		if profile ~= rp.hub.profile then
			rp.hub = HubModel.withProfile(rp.hub, profile, db.hub)
		end
	end
	local state: any = { stall = at.stall, gold = rp.hub.profile.gold, show = show }
	if at.stall == "stash" then
		state.view = stashView(rp)
	elseif at.stall == "build" then
		state.view = HubModel.build(rp.hub, db.hub)
	elseif at.stall == "quests" then
		state.view = QuestModel.view(rp.hub.profile, os.time(), db)
	elseif at.stall == "classes" then
		state.view = classesView(rp)
	elseif at.stall == "merchant" then
		state.view = TownModel.merchantView(town(rp), at.merchant, os.time(), inUse(rp), db)
		state.merchants = {}
		for _, m in db.merchant.merchants do
			table.insert(state.merchants, { id = m.id, title = m.title })
		end
	elseif at.stall == "smith" then
		state.view = TownModel.smithView(town(rp), inUse(rp), db)
		state.repairAll = TownModel.repairAllCost(town(rp), db)
	else
		state.view = TownModel.crafterView(town(rp), db)
	end
	stateEvent:FireClient(player, state)
end

local function inTown(rp: RaidPlayers.RaidPlayer?): boolean
	return rp ~= nil and rp.state == "town" and rp.place == "town"
end

function TownService.open(player: Player, stall: string)
	local rp = RaidPlayers.get(player)
	if rp and inTown(rp) and STALLS[stall] and not rp.trading then
		local before = open[player]
		open[player] =
			{ stall = stall, merchant = if before then before.merchant else db.merchant.merchants[1].id }
		push(player, rp, true)
	end
end

-- What a trade changed becomes the player's; the loadout drops what was sold.
local function keep(rp: RaidPlayers.RaidPlayer, after: TownModel.Town?, why: string?): string?
	if after == nil then
		return why or "failed"
	end
	local profile = table.clone(after.profile)
	profile.bought = after.bought
	rp.hub = HubModel.withProfile(rp.hub, profile, db.hub)
	return nil
end

local function keepHub(rp: RaidPlayers.RaidPlayer, hub: HubModel.Hub?, why: string?): string?
	if hub == nil then
		return why or "failed"
	end
	rp.hub = hub
	return nil
end

local function keepProfile(rp: RaidPlayers.RaidPlayer, profile: any, why: string?): string?
	if profile == nil then
		return why or "failed"
	end
	rp.hub = HubModel.withProfile(rp.hub, profile, db.hub)
	return nil
end

local function str(v: any): string?
	return if type(v) == "string" and #v <= 64 then v else nil
end

local function num(v: any): number
	return if type(v) == "number" and v == v and math.abs(v) < 1e9 then v else -1
end

-- Wear it, put it on the belt or take the key along: whatever suits the item. Again takes it off.
local function use(rp: RaidPlayers.RaidPlayer, uid: string): string?
	local hub = rp.hub
	local item = hub.profile.items[uid]
	if item == nil then
		return "not_owned"
	end
	local mine = hub.loadouts[hub.classId]
	for slot, other in mine.equipped do
		if other == uid then
			return keepHub(rp, HubModel.unequip(hub, slot))
		end
	end
	for slot, other in mine.belt do
		if other == uid then
			return keepHub(rp, HubModel.offBelt(hub, tonumber(slot) :: number))
		end
	end
	if table.find(mine.keys, uid) then
		return keepHub(rp, HubModel.leaveKey(hub, uid))
	end
	local t = Db.items.templates[item.templateId]
	if t.family == "key" then
		return keepHub(rp, HubModel.takeKey(hub, uid, db.hub))
	elseif t.belt_stack > 0 then
		for slot = 1, 5 do
			if mine.belt[tostring(slot)] == nil then
				return keepHub(rp, HubModel.toBelt(hub, uid, slot, RaidPlayers.newUid(), db.hub))
			end
		end
		return "belt_full"
	end
	return keepHub(rp, HubModel.equip(hub, uid, nil, db.hub))
end

-- A short list of ids from a client.
local function ids(v: any): { string }
	local out = {}
	if type(v) == "table" then
		for i = 1, 40 do
			local id = str(v[i])
			if not id then
				break
			end
			table.insert(out, id)
		end
	end
	return out
end

type Action = (RaidPlayers.RaidPlayer, Open, any, any, any, any, any) -> string?
local ACTIONS: { [string]: Action } = {
	merchant = function(_rp, at, id)
		if str(id) and db.merchant.byId[id] then
			at.merchant = id
		end
		return nil
	end,
	buy = function(rp, _at, merchant, period, index, quantity, expect)
		return keep(
			rp,
			TownModel.buy(
				town(rp),
				str(merchant) or "",
				num(period),
				num(index),
				num(quantity),
				num(expect),
				os.time(),
				db,
				RaidPlayers.newUid
			)
		)
	end,
	sell = function(rp, _at, merchant, uid, quantity, expect)
		return keep(
			rp,
			TownModel.sell(
				town(rp),
				str(merchant) or "",
				{ [str(uid) or ""] = num(quantity) },
				num(expect),
				db
			)
		)
	end,
	smith = function(rp, _at, uid, kind, affix, expect)
		local rng = Rng.new(random:NextInteger(1, 2 ^ 31 - 1))
		return keep(
			rp,
			TownModel.smith(town(rp), str(uid) or "", str(kind) or "", str(affix), num(expect), db, rng)
		)
	end,
	repairAll = function(rp, _at, expect)
		return keep(rp, TownModel.repairAll(town(rp), num(expect), db))
	end,
	craft = function(rp, _at, id, times)
		return keep(rp, TownModel.craft(town(rp), str(id) or "", num(times), db, RaidPlayers.newUid))
	end,
	use = function(rp, _at, uid)
		return use(rp, str(uid) or "")
	end,
	class = function(rp, _at, id)
		return RaidPlayers.pickClass(rp, str(id) or "")
	end,
	-- the build window: a new ability, what is on the bar, and talents
	learn = function(rp, _at, id)
		return keepHub(rp, HubModel.learn(rp.hub, str(id) or "", db.hub))
	end,
	abilities = function(rp, _at, list, ultimate)
		return keepHub(rp, HubModel.pick(rp.hub, ids(list), str(ultimate), db.hub))
	end,
	talents = function(rp, _at, list, expect)
		return keepHub(rp, HubModel.setTalents(rp.hub, ids(list), num(expect), db.hub))
	end,
	accept = function(rp, _at, id)
		return keepProfile(rp, QuestModel.accept(rp.hub.profile, str(id) or ""))
	end,
	abandon = function(rp, _at, id)
		return keepProfile(rp, QuestModel.abandon(rp.hub.profile, str(id) or ""))
	end,
	refresh = function()
		return nil
	end,
}

local function explain(why: string): string
	if why == "belt_full" then
		return "Your belt is full."
	end
	return (WHY :: any)[why] or TownModel.explain(why)
end

function TownService.start()
	local mayAct = RateLimit.new(12)
	Net.get("TownAction").OnServerEvent:Connect(function(player, action, a, b, c, d, e)
		if type(action) ~= "string" or not mayAct(player, os.clock()) then
			return
		end
		local rp = RaidPlayers.get(player)
		if not rp or not inTown(rp) or rp.trading then
			return
		end
		if action == "stash" or action == "build" or action == "quests" then -- the bag key or a button, anywhere in the village
			TownService.open(player, action)
			return
		end
		local at, run = open[player], ACTIONS[action]
		if not at or not run then
			return
		end
		local why = run(rp, at, a, b, c, d, e)
		if why then
			RaidPlayers.notify(player, explain(why))
		end
		push(player, rp)
	end)
	Players.PlayerRemoving:Connect(function(player)
		open[player] = nil
	end)
end

return TownService
