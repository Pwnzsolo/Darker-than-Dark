--!strict
-- From the village into the dungeon: parties, the queue and the raids. Rules are in Core/Party and Core/Matchmaker.
--   * The party board opens the party window; a dungeon's door queues the leader's party (after a ready check).
--   * A raid takes up to four parties, one for each corner of the map, and everyone goes in at the same moment.
--   * Once the last player is out, the old dungeon is cleared away and a new one is built.
--   * Every dungeon (Data/Raid/dungeons.csv) has its own line and its own raids, side by side, so a beginner never waits
--     for the mansion. In the cellars all parties are one team.
-- For now everything happens in this one server, so each has one raid at a time and the next match waits for it. When the
-- game is published (D-023), `start` is the place to reserve a raid server and teleport the match there instead, with
-- the line kept in a MemoryStore queue so parties from different villages meet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Party = require(Shared.Core.Party)
local Dungeons = require(Shared.Core.Dungeons)
local Matchmaker = require(Shared.Core.Matchmaker)
local TownModel = require(Shared.Core.TownModel)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)

local MatchService = {}
-- Set by Main: clears the last raid away and builds a new dungeon. May yield.
MatchService.onNewDungeon = nil :: ((Dungeons.Dungeon) -> ())?

local parties = Party.new(Db.town)
type Run = {
	dungeon: Dungeons.Dungeon,
	line: Matchmaker.State,
	state: "ready" | "raid" | "building",
	raids: number,
}
local runs: { [string]: Run } = {}
for _, dungeon in Db.dungeonRows do
	runs[dungeon.id] = { dungeon = dungeon, line = Matchmaker.new(dungeon), state = "ready", raids = 0 }
end
local wanted: { [string]: string } = {} -- party id -> the dungeon its ready check is for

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

-- The line this player stands in, if any.
local function runOf(userId: number): Run?
	for _, run in runs do
		if Matchmaker.groupOf(run.line, userId) then
			return run
		end
	end
	return nil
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
	local run = runOf(player.UserId)
	if run then
		local line = run.line
		queue = {
			name = run.dungeon.name,
			parties = math.min(#line.line, line.parties),
			max = line.parties,
			left = math.ceil(Matchmaker.left(line, now) or 0),
			dungeon = run.state,
		}
	end
	local asked = mine.mine and wanted[mine.mine.id]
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
		going = if asked then Db.dungeons[asked].name else nil,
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
local function checkLine(line: Matchmaker.State)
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

local function enqueue(members: { number }, id: string)
	local run = runs[id]
	local levels = {}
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
		if player and rp then
			if not RaidPlayers.ready(rp) then
				tell(members, player.DisplayName .. "'s stash is too full. Sell something first.")
				return
			end
			table.insert(levels, RaidPlayers.level(rp))
		end
	end
	if not Dungeons.mayEnter(run.dungeon, levels) then
		tell(
			members,
			`{run.dungeon.name} are for beginners up to level {run.dungeon.level_max}. Bring one along, or try the mansion!`
		)
	elseif not runOf(members[1]) and Matchmaker.join(run.line, members, time()) == nil then
		tell(members, `Going to {run.dungeon.name}. Use the door again to stop.`)
	end
end

-- A dungeon's door, or its button in the party window. Someone already in a line steps out of it.
function MatchService.gate(player: Player, dungeon: string)
	local id = player.UserId
	if not inTown(id) or not runs[dungeon] then
		return
	end
	local run = runOf(id)
	local left = run and Matchmaker.leave(run.line, id)
	if left then
		tell(left, player.DisplayName .. " left the queue.")
		push()
		return
	end
	local party = Party.get(parties, id)
	if party == nil or #party.members == 1 then
		enqueue({ id }, dungeon)
	else
		for _, m in party.members do
			if not inTown(m) then
				RaidPlayers.notify(player, "Your whole party has to be in the village first.")
				return
			end
		end
		local why = Party.startCheck(parties, id, time())
		if why == nil then
			wanted[party.id] = dungeon
		else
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
					enqueue(members, wanted[party.id] or "mansion")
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
	queue = function(player, dungeon)
		MatchService.gate(player, if type(dungeon) == "string" then dungeon else "mansion")
		return nil
	end,
}

local function start(run: Run, groups: { Matchmaker.Group })
	local id = run.dungeon.id
	run.state = "raid"
	run.raids += 1
	RaidPlayers.newRaid(id)
	local team = `{id}{run.raids}`
	for corner, g in groups do
		local party = if run.dungeon.friendly_fire == 0 then team else team .. "party" .. corner
		for _, m in g.members do
			local player = Players:GetPlayerByUserId(m)
			if player then
				task.spawn(RaidPlayers.enterRaid, player, id, party, corner)
			end
		end
	end
	print(string.format("[Lewter] %s raid %d starts with %d parties", id, run.raids, #groups))
end

local function runOn(run: Run)
	if run.state == "ready" then
		local groups = Matchmaker.take(run.line, time())
		if groups then
			start(run, groups)
		end
	elseif run.state == "raid" and not RaidPlayers.inRaid(run.dungeon.id) then
		run.state = "building"
		RaidPlayers.endRaid(run.dungeon.id)
		task.spawn(function()
			local ok, why = pcall(function()
				if MatchService.onNewDungeon then
					MatchService.onNewDungeon(run.dungeon)
				end
			end)
			if not ok then
				warn("[Lewter] building the next dungeon failed:", why)
			end
			run.state = "ready"
		end)
	end
end

local function checkLines()
	for _, run in runs do
		checkLine(run.line)
	end
	launchReady()
end

local function tick()
	checkLines()
	for _, run in runs do
		runOn(run)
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
		checkLines()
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
