--!strict
-- Trading between two players in the village (D-054). Off unless Config.Trading is set. The rules are in Core/Trade, and
-- Core/Saves carries a trade out so that a crash can't double or lose anything.
--
-- Walk up to someone and press Trade; they are asked; then both put things on the table and say yes. While they sit
-- there, TownService does nothing for them, so what is on the table can't be sold or worn meanwhile.
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HubModel = require(Shared.Core.HubModel)
local Merchant = require(Shared.Core.Merchant)
local Profile = require(Shared.Core.Profile)
local TownModel = require(Shared.Core.TownModel)
local Trade = require(Shared.Core.Trade)
local Config = require(Shared.Config)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)
local SaveService = require(script.Parent.SaveService)

local TradeService = {}

local db = Db.stalls
local stateEvent = Net.get("TradeState")
type RaidPlayer = RaidPlayers.RaidPlayer
type Seat = { table: Trade.Table, players: { Player }, rps: { RaidPlayer } }

local seats: { [Player]: Seat } = {}
local asks: { [Player]: { from: Player, untilT: number } } = {} -- by who is asked
local refused: { [string]: number } = {} -- "from>to" -> when they may ask again
local policy: { [Player]: boolean } = {}

local WHY: { [string]: string } = {
	in_use = "Take that off before you trade it.",
	table_full = "The table is full.",
	look_again = "Something changed. Have a look first.",
	nothing = "Put something on the table first.",
	trading = "The trade is being carried out.",
	busy = "They are busy. Try again in a moment.",
	not_allowed = "Roblox doesn't allow trading for one of you.",
}

local function explain(why: string): string
	return WHY[why] or TownModel.explain(why)
end

local function free(player: Player): RaidPlayer?
	local rp = RaidPlayers.get(player)
	if
		rp
		and rp.state == "town"
		and rp.place == "town"
		and not rp.trading
		and rp.visit.state == "open"
		and rp.hub.profile.activeRaid == nil
	then
		return rp
	end
	return nil
end

-- Roblox says per player whether they may trade virtual items; it depends on where they live and their age. May wait.
local function allowed(player: Player): boolean
	if policy[player] == nil then
		local ok, info: any = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if not ok then
			return false -- ask again next time
		end
		if player.Parent then
			policy[player] = info.IsPaidItemTradingAllowed == true
		end
	end
	return policy[player] == true
end

local function inUse(rp: RaidPlayer): { [string]: boolean }
	local out = {}
	for _, uid in HubModel.raidItems(rp.hub) do
		out[uid] = true
	end
	return out
end

local function itemView(item: any, units: number): any
	local shown = table.clone(item)
	shown.quantity = units
	return {
		uid = item.uid,
		templateId = item.templateId,
		name = HubModel.itemName(shown, db.hub),
		rarity = item.rarity,
		color = db.hub.rarities[item.rarity].color_hex,
		quantity = units,
		have = item.quantity,
		stats = HubModel.statsText(shown, db.hub),
		tooltip = HubModel.tooltip(shown, db.hub),
		value = Merchant.value(item.templateId, item.rarity, db.merchant) * units,
	}
end

local function byValue(list: { any }): { any }
	table.sort(list, function(a: any, b: any): boolean
		return if a.value == b.value then a.uid < b.uid else a.value > b.value
	end)
	return list
end

local function push(seat: Seat)
	for i, player in seat.players do
		local mine, theirs = seat.table.sides[i], seat.table.sides[3 - i]
		local rp, other = seat.rps[i], seat.rps[3 - i]
		local using = inUse(rp)
		local stash, give, get = {}, {}, {}
		for uid, item in rp.hub.profile.items do
			if mine.items[uid] then
				table.insert(give, itemView(item, mine.items[uid]))
			elseif item.raid == nil and not using[uid] then
				table.insert(stash, itemView(item, item.quantity))
			end
		end
		for uid, units in theirs.items do
			local item = other.hub.profile.items[uid]
			if item then
				table.insert(get, itemView(item, units))
			end
		end
		stateEvent:FireClient(player, "table", {
			with = seat.players[3 - i].DisplayName,
			purse = rp.hub.profile.gold,
			stash = byValue(stash),
			give = byValue(give),
			get = byValue(get),
			giveGold = mine.gold,
			getGold = theirs.gold,
			ready = mine.ready,
			theyReady = theirs.ready,
			rev = seat.table.rev,
			wait = math.max(0, seat.table.changedAt + Db.town.trade_wait_s - time()),
			busy = seat.table.busy,
		})
	end
end

local function getUp(seat: Seat, text: string)
	for i, player in seat.players do
		if seats[player] == seat then
			seats[player] = nil
		end
		seat.rps[i].trading = nil
		if player.Parent then
			stateEvent:FireClient(player, "over")
			RaidPlayers.notify(player, text)
		end
	end
end

local function carryOut(seat: Seat)
	local t = seat.table
	local profiles = {}
	for i, rp in seat.rps do
		profiles[i] = HubModel.save(rp.hub)
	end
	local halves, why, who = Trade.halves(t, profiles, db.hub.profile, RaidPlayers.newUid)
	if halves == nil then
		for _, s in t.sides do
			s.ready = false
		end
		for _, player in seat.players do
			local mine = player.UserId == who
			RaidPlayers.notify(
				player,
				if why == "no_space"
					then (if mine
						then "Your stash has no room for this."
						else "Their stash has no room for this.")
					else explain(why or "")
			)
		end
		push(seat)
		return
	end
	t.busy = true
	push(seat)
	local parties = {}
	for i, rp in seat.rps do
		parties[i] = {
			get = function(): Profile.Profile
				return HubModel.save(rp.hub)
			end,
			set = function(profile: Profile.Profile)
				rp.hub = HubModel.withProfile(rp.hub, profile, db.hub)
			end,
			save = function(): boolean
				return RaidPlayers.save(rp)
			end,
		}
	end
	local ran, how = pcall(SaveService.deal, t.id, parties, halves)
	if not ran then
		warn("[Lewter] trade", t.id, how)
		how = "unknown"
	end
	if how == "unknown" then
		-- both saves still hold the deal; the next visit finds out how it went
		for _, player in seat.players do
			player:Kick("Roblox stopped answering during your trade. Join again: nothing is lost.")
		end
		return -- they stay `trading` until they are gone
	end
	getUp(
		seat,
		if how == "done" then "The trade is done!" else "The trade didn't go through. Nothing changed hands."
	)
end

local function sitDown(a: Player, b: Player): string?
	if not (allowed(a) and allowed(b)) then
		return "not_allowed"
	end
	local rpA, rpB = free(a), free(b) -- after the wait
	if not (rpA and rpB) then
		return "busy"
	end
	local seat: Seat = {
		table = Trade.new(RaidPlayers.newUid(), a.UserId, b.UserId, time()),
		players = { a, b },
		rps = { rpA, rpB },
	}
	rpA.trading, rpB.trading = true, true
	seats[a], seats[b] = seat, seat
	asks[a], asks[b] = nil, nil
	push(seat)
	return nil
end

local function ask(from: Player, to: Player)
	local now, key = time(), `{from.UserId}>{to.UserId}`
	if from == to or not free(from) then
		return
	end
	local before = asks[to]
	if not free(to) or (before and before.untilT > now and before.from.Parent) then
		RaidPlayers.notify(from, explain("busy"))
		return
	elseif (refused[key] or 0) > now then
		RaidPlayers.notify(from, "They don't want to trade right now.")
		return
	end
	local theirs = asks[from]
	if theirs and theirs.from == to and theirs.untilT > now then -- they asked first
		local why = sitDown(to, from)
		if why then
			RaidPlayers.notify(from, explain(why))
		end
		return
	end
	asks[to] = { from = from, untilT = now + Db.town.trade_ask_s }
	stateEvent:FireClient(to, "ask", from.DisplayName, Db.town.trade_ask_s)
	RaidPlayers.notify(from, `You asked {to.DisplayName} to trade.`)
end

local function str(v: any): string
	return if type(v) == "string" and #v <= 64 then v else ""
end

local function num(v: any): number
	return if type(v) == "number" and v == v and math.abs(v) < 2 ^ 53 then v else -1
end

local ACTIONS: { [string]: (Player, Seat, number, any, any) -> string? } = {
	put = function(_player, seat, i, uid, units)
		local rp = seat.rps[i]
		return Trade.put(
			seat.table,
			seat.table.sides[i].userId,
			str(uid),
			num(units),
			rp.hub.profile,
			inUse(rp),
			Db.town.trade_items,
			time()
		)
	end,
	gold = function(_player, seat, i, gold)
		return Trade.gold(seat.table, seat.table.sides[i].userId, num(gold), seat.rps[i].hub.profile, time())
	end,
	ready = function(_player, seat, i, yes, rev)
		return Trade.ready(
			seat.table,
			seat.table.sides[i].userId,
			yes == true,
			num(rev),
			time(),
			Db.town.trade_wait_s
		)
	end,
}

-- The Trade prompt on a character in the village. The one who wears it doesn't see it (client/TradeUi).
local function watch(player: Player)
	local function dress()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local old = root:FindFirstChild("TradePrompt")
		if player:GetAttribute("Place") ~= "town" then
			if old then
				old:Destroy()
			end
			return
		elseif old then
			return
		end
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "TradePrompt"
		pp.ActionText = "Trade"
		pp.ObjectText = player.DisplayName
		pp.KeyboardKeyCode = Enum.KeyCode.T
		pp.GamepadKeyCode = Enum.KeyCode.ButtonY
		pp.HoldDuration = 0.4
		pp.MaxActivationDistance = 8
		pp.RequiresLineOfSight = false
		pp.Triggered:Connect(function(from)
			ask(from, player)
		end)
		pp.Parent = root
	end
	player:GetAttributeChangedSignal("Place"):Connect(dress)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		dress()
	end)
	dress()
end

function TradeService.start()
	if not Config.Trading then
		return
	end
	if not SaveService.real then
		warn("[Lewter] trading is on, but nothing outlives this server")
	end
	RaidPlayers.beforeRaid = function(rp)
		local seat = seats[rp.player]
		if seat and not seat.table.busy then
			getUp(seat, `{rp.player.DisplayName} left for the dungeon.`)
		end
		while rp.trading and rp.player.Parent do
			task.wait(0.1) -- it is being carried out
		end
	end
	local last: { [Player]: number } = {}
	Net.get("TradeAction").OnServerEvent:Connect(function(player, action, a, b)
		local now = os.clock()
		if type(action) ~= "string" or now - (last[player] or 0) < 0.08 then
			return
		end
		last[player] = now
		local seat = seats[player]
		if action == "answer" then
			local question = asks[player]
			asks[player] = nil
			if question == nil or question.untilT < time() or question.from.Parent == nil then
				return
			elseif a ~= true then
				refused[`{question.from.UserId}>{player.UserId}`] = time() + Db.town.trade_ask_s
				RaidPlayers.notify(question.from, `{player.DisplayName} doesn't want to trade now.`)
				return
			end
			local why = sitDown(question.from, player)
			if why then
				RaidPlayers.notify(player, explain(why))
				RaidPlayers.notify(question.from, explain(why))
			end
		elseif seat == nil or seat.table.busy then
			return
		elseif action == "cancel" then
			getUp(seat, `{player.DisplayName} ended the trade. Nothing changed hands.`)
		elseif ACTIONS[action] then
			local why = ACTIONS[action](player, seat, if seat.players[1] == player then 1 else 2, a, b)
			if why then
				RaidPlayers.notify(player, explain(why))
			end
			if Trade.agreed(seat.table) then
				carryOut(seat)
			else
				push(seat)
			end
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		local seat = seats[player]
		if seat and not seat.table.busy then
			getUp(seat, `{player.DisplayName} left. Nothing changed hands.`)
		end
		seats[player], asks[player], last[player], policy[player] = nil, nil, nil, nil
		for key, untilT in refused do
			if untilT < time() then
				refused[key] = nil
			end
		end
	end)
end

return TradeService
