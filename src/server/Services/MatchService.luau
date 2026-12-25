--!strict
-- From the village into the dungeon: parties, the queue and the raids. Rules are in Core/Party and Core/Matchmaker.
--   * The party board opens the party window; the raid gate queues the leader's party (after a ready check).
--   * A raid takes up to four parties, one for each corner of the map, and everyone goes in at the same moment.
--   * Once the last player is out, the old dungeon is cleared away and a new one is built.
-- For now everything happens in this one server, so there is one raid at a time and the next match waits for it. When the
-- game is published (D-023), `start` is the place to reserve a raid server and teleport the match there instead, with
-- the line kept in a MemoryStore queue so parties from different villages meet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Party = require(Shared.Core.Party)
local Matchmaker = require(Shared.Core.Matchmaker)
local TownModel = require(Shared.Core.TownModel)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)

local MatchService = {}
-- Set by Main: clears the last raid away and builds a new dungeon. May yield.
MatchService.onNewDungeon = nil :: (() -> ())?

local parties = Party.new(Db.town)
local line = Matchmaker.new(Db.town)
local dungeon: "ready" | "raid" | "building" = "ready"
local raids = 0

local stateEvent = Net.get("PartyState")

local function inTown(userId: number): boolean
	local player = Players:GetPlayerByUserId(userId)
	local rp = player and RaidPlayers.get(player)
	return rp ~= nil and rp.state == "town" and rp.place == "town"
end

local function tell(members: { number }, text: string)
	for _, id in members do
		local player = Players:GetPlayerByUserId(id)
		if player then
			RaidPlayers.notify(player, text)
		end
	end
end

local function membersOf(userId: number): { number }
	local party = Party.get(parties, userId)
	return if party then party.members else { userId }
end

-- What one player's screen needs. Ids go out as strings where they are keys: a remote drops gaps in number keys.
local function view(player: Player, open: boolean?): any
	local now = time()
	local mine = TownModel.partyView(parties, player.UserId, now)
	local ready: { [string]: boolean } = {}
	for id in mine.ready do
		ready[tostring(id)] = true
	end
	local names: { [string]: string } = {}
	local people = {}
	for _, p in Players:GetPlayers() do
		names[tostring(p.UserId)] = p.DisplayName
		if p ~= player and inTown(p.UserId) and Party.get(parties, p.UserId) == nil then
			table.insert(people, p.UserId)
		end
	end
	local queue = nil
	if Matchmaker.groupOf(line, player.UserId) then
		queue = {
			parties = math.min(#line.line, line.parties),
			max = line.parties,
			left = math.ceil(Matchmaker.left(line, now) or 0),
			dungeon = dungeon,
		}
	end
	return {
		mine = mine.mine,
		leading = mine.leading,
		max = mine.max,
		invites = mine.invites,
		board = mine.board,
		check = mine.check,
		checkLeft = math.ceil(mine.checkLeft),
		ready = ready,
		names = names,
		people = people,
		queue = queue,
		open = open,
	}
end

local function push()
	for player, rp in RaidPlayers.all() do
		if rp.place == "town" then
			stateEvent:FireClient(player, view(player))
		end
	end
end

-- A group in line must still be a whole party standing in the village.
local function checkLine()
	for _, g in table.clone(line.line) do
		local party = membersOf(g.members[1])
		local ok = #party == #g.members
		for _, m in g.members do
			ok = ok and inTown(m) and table.find(party, m) ~= nil
		end
		if not ok then
			Matchmaker.leave(line, g.members[1])
			tell(g.members, "Your party changed, so it left the queue.")
		end
	end
end

local function enqueue(members: { number })
	for _, m in members do
		if not inTown(m) then
			local player = Players:GetPlayerByUserId(m)
			tell(
				members,
				(if player then player.DisplayName else "Someone") .. " isn't back in the village yet."
			)
			return
		end
	end
	for _, m in members do
		local player = Players:GetPlayerByUserId(m)
		local rp = player and RaidPlayers.get(player)
		if player and rp and not RaidPlayers.ready(rp) then
			tell(members, player.DisplayName .. "'s stash is too full. Sell something first.")
			return
		end
	end
	if Matchmaker.join(line, members, time()) == nil then
		tell(members, "Looking for a dungeon. Use the mansion door again to stop.")
	end
end

-- The raid gate, or the button in the party window.
function MatchService.gate(player: Player)
	local id = player.UserId
	if not inTown(id) then
		return
	end
	local left = Matchmaker.leave(line, id)
	if left then
		tell(left, player.DisplayName .. " left the queue.")
		push()
		return
	end
	local party = Party.get(parties, id)
	if party == nil or #party.members == 1 then
		enqueue({ id })
	else
		for _, m in party.members do
			if not inTown(m) then
				RaidPlayers.notify(player, "Your whole party has to be in the village first.")
				return
			end
		end
		local why = Party.startCheck(parties, id, time())
		if why then
			RaidPlayers.notify(player, TownModel.explain(why))
		end
	end
	push()
end

function MatchService.openBoard(player: Player)
	stateEvent:FireClient(player, view(player, true))
end

-- Everyone said yes: into the line.
local function launchReady()
	for _, party in parties.parties do
		if party.check then
			local state = Party.checkState(party, time())
			if state == "ready" then
				local members = Party.launch(parties, party.leader, time())
				if members then
					enqueue(members)
				end
			elseif state == "expired" then
				party.check = nil
				tell(party.members, "Not everyone was ready.")
			end
		end
	end
end

local ACTIONS: { [string]: (Player, any) -> string? } = {
	invite = function(player, to)
		if type(to) ~= "number" or not inTown(to) then
			return "no_party"
		end
		local why = Party.invite(parties, player.UserId, to, time())
		if why == nil then
			tell({ to }, player.DisplayName .. " invites you to their party.")
		end
		return why
	end,
	accept = function(player, id)
		return if type(id) == "string" then Party.accept(parties, player.UserId, id, time()) else "no_invite"
	end,
	decline = function(player, id)
		if type(id) == "string" then
			Party.decline(parties, player.UserId, id)
		end
		return nil
	end,
	join = function(player, id)
		return if type(id) == "string" then Party.joinOpen(parties, player.UserId, id) else "no_party"
	end,
	leave = function(player)
		return Party.leave(parties, player.UserId)
	end,
	kick = function(player, who)
		return if type(who) == "number" then Party.kick(parties, player.UserId, who) else "not_member"
	end,
	open = function(player, on)
		if Party.get(parties, player.UserId) == nil then
			Party.create(parties, player.UserId)
		end
		return Party.setOpen(parties, player.UserId, on == true)
	end,
	ready = function(player, yes)
		if yes ~= true then
			tell(membersOf(player.UserId), player.DisplayName .. " isn't ready.")
		end
		return Party.answer(parties, player.UserId, yes == true, time())
	end,
	queue = function(player)
		MatchService.gate(player)
		return nil
	end,
}

local function start(groups: { Matchmaker.Group })
	dungeon = "raid"
	raids += 1
	RaidPlayers.newRaid()
	for corner, g in groups do
		for _, id in g.members do
			local player = Players:GetPlayerByUserId(id)
			if player then
				task.spawn(RaidPlayers.enterRaid, player, "raid" .. raids .. "party" .. corner, corner)
			end
		end
	end
	print(string.format("[Lewter] raid %d starts with %d parties", raids, #groups))
end

local function tick()
	checkLine()
	launchReady()
	if dungeon == "ready" then
		local groups = Matchmaker.take(line, time())
		if groups then
			start(groups)
		end
	elseif dungeon == "raid" and not RaidPlayers.inRaid() then
		dungeon = "building"
		RaidPlayers.endRaid()
		task.spawn(function()
			local ok, why = pcall(function()
				if MatchService.onNewDungeon then
					MatchService.onNewDungeon()
				end
			end)
			if not ok then
				warn("[Lewter] building the next dungeon failed:", why)
			end
			dungeon = "ready"
		end)
	end
	push()
end

function MatchService.start()
	local last: { [Player]: number } = {}
	Net.get("PartyAction").OnServerEvent:Connect(function(player, action, arg)
		local act = type(action) == "string" and ACTIONS[action]
		local now = os.clock()
		if not act or now - (last[player] or 0) < 0.1 or not inTown(player.UserId) then
			return
		end
		last[player] = now
		local why = act(player, arg)
		if why then
			RaidPlayers.notify(player, TownModel.explain(why))
		end
		checkLine()
		launchReady()
		push()
	end)
	Players.PlayerRemoving:Connect(function(player)
		Party.disconnect(parties, player.UserId)
		last[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
end

return MatchService
