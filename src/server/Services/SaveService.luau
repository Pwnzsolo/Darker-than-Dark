--!strict
-- Keeps players' progress in Roblox's DataStores (D-046). The rules are in Core/Saves; this gives them the real stores,
-- and says when: RaidPlayers calls it, a loop saves everyone once a minute, and a closing server saves everyone at once.
--
-- Where it can't save (an unpublished place, or Studio) the same code runs on a store in this server's memory, so
-- everything plays as it does online and is gone when the server closes.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Profile = require(Shared.Core.Profile)
local RaidClaims = require(Shared.Core.RaidClaims)
local Saves = require(Shared.Core.Saves)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)

local SaveService = {}

local CLOSE_S = 27 -- Roblox gives a closing server 30 s
local rules = Db.stalls.hub.profile.p
local notice = Net.get("Notice")

-- Studio never touches the stores of the live game.
SaveService.real = game.GameId ~= 0 and not RunService:IsStudio()

local function memoryStore(): Saves.Store
	local values: { [string]: string } = {}
	return {
		update = function(key, change)
			local before = values[key]
			local after = change(if before then HttpService:JSONDecode(before) else nil)
			if after ~= nil then
				values[key] = HttpService:JSONEncode(after)
			end
			return true
		end,
		remove = function(key)
			values[key] = nil
			return true
		end,
	}
end

local function dataStore(name: string): Saves.Store
	local store = DataStoreService:GetDataStore(name)
	return {
		update = function(key, change, userId)
			local ok, why = pcall(function()
				store:UpdateAsync(key, function(before)
					local after = change(before)
					-- the user id lets Roblox tell us whose data to erase on request
					return after, if userId and userId > 0 then { userId } else nil
				end)
			end)
			if not ok then
				warn("[Lewter] saving:", key, why)
			end
			return ok
		end,
		remove = function(key)
			return (pcall(function()
				store:RemoveAsync(key)
			end))
		end,
	}
end

local env: Saves.Env = {
	players = if SaveService.real then dataStore("Players") else memoryStore(),
	raids = if SaveService.real then dataStore("Raids") else memoryStore(),
	deals = if SaveService.real then dataStore("Deals") else memoryStore(),
	now = function()
		return os.time()
	end,
	wait = function(s)
		task.wait(s)
	end,
	newId = function()
		return HttpService:GenerateGUID(false)
	end,
	log = function(text)
		warn("[Lewter] " .. text)
	end,
	db = Db.stalls.hub.profile,
}

local SORRY: { [string]: string } = {
	busy = "Your last visit is still being saved. Please join again in a few minutes.",
	newer = "Your progress was saved by a newer version of the game. Please join again to get a new server.",
	broken = "Your progress couldn't be read. It is kept safe and nothing was changed. Please tell us.",
	unavailable = "Roblox can't load your progress right now. Nothing is lost. Please try again in a few minutes.",
}

local closing: Enum.CloseReason? = nil
local atWork = 0 -- players still being opened or closed

-- The server is going away under its players, who did nothing wrong. An empty server closes because they left.
local function closingUnderPlayers(): boolean
	return closing ~= nil and closing ~= Enum.CloseReason.ServerEmpty
end

-- After someone vanished mid-raid: did the server close (true), or did they leave (false)? Waits a little, because the
-- news of both can come in either order.
function SaveService.serverClosed(): boolean
	local by = os.clock() + rules.leave_wait_s
	while closing == nil and os.clock() < by do
		task.wait(0.1)
	end
	return closingUnderPlayers()
end

-- A player's saved progress, or a new one. Waits; nil if they left or had to be sent away.
function SaveService.open(player: Player): Saves.Visit?
	atWork += 1
	local slow = task.delay(3, function()
		notice:FireClient(
			player,
			"Loading your progress. This can take a few minutes after a server problem."
		)
	end)
	local visit, why = Saves.open(env, player.UserId, function()
		return player.Parent == nil or closing ~= nil
	end)
	pcall(task.cancel, slow)
	atWork -= 1
	if visit == nil and why and SORRY[why] and player.Parent then
		player:Kick(SORRY[why])
	end
	return visit
end

local function checkLost(visit: Saves.Visit)
	if visit.state == "lost" then
		local player = Players:GetPlayerByUserId(visit.userId)
		if player then
			player:Kick("You are playing on another server now.")
		end
	end
end

-- Save this now. Waits; true once it has arrived.
function SaveService.save(visit: Saves.Visit, profile: Profile.Profile): boolean
	local ok = Saves.save(env, visit, profile)
	checkLost(visit)
	return ok
end

-- Carry out a trade between two players (Core/Saves). Waits; nothing else may change their things meanwhile.
function SaveService.deal(
	id: string,
	parties: { Saves.Party },
	halves: { Profile.Profile }
): "done" | "off" | "unknown"
	return Saves.deal(env, id, parties, halves)
end

-- The player is gone: `last` settles what is open and returns the profile to save. The server stays up for it.
function SaveService.close(visit: Saves.Visit, last: () -> Profile.Profile): boolean
	atWork += 1
	local ran, ok = pcall(function()
		local profile = last()
		local by = os.clock() + rules.lock_stale_s
		return Saves.close(env, visit, profile, function()
			return os.clock() > by
		end)
	end)
	atWork -= 1
	if not ran then
		warn("[Lewter] closing the progress of", visit.userId, ok)
	end
	return ran and ok
end

-- Before a player keeps what they carry out: see Core/RaidClaims. Takes away what can't be theirs, and says if there was
-- any. Waits only when something came from a player whose own save doesn't show it yet.
function SaveService.claim(claims: RaidClaims.Claims, userId: number, inv: any): boolean
	local need = RaidClaims.need(claims, userId, inv)
	if need == nil then
		return false
	end
	local refused = Saves.claim(env, claims.raidId, need)
	RaidClaims.drop(claims, inv, need, refused)
	RaidClaims.granted(claims, need, refused)
	return next(refused) ~= nil
end

-- The owner's save shows the end of their raid.
function SaveService.settled(claims: RaidClaims.Claims, userId: number)
	RaidClaims.settled(claims, userId)
	if claims.over and claims.asked and RaidClaims.done(claims) then
		claims.asked = false
		Saves.forgetRaid(env, claims.raidId)
	end
end

-- The last player is out of this raid.
function SaveService.raidOver(claims: RaidClaims.Claims)
	claims.over = true
	SaveService.settled(claims, 0)
end

-- `current` lists every open visit and how to save it. `leave` is called when the server closes: it has to send every
-- player's visit through SaveService.close, those in a raid with their own things back if `underPlayers`.
function SaveService.start(
	current: () -> { { visit: Saves.Visit, save: () -> boolean } },
	leave: (underPlayers: boolean) -> ()
)
	print("[Lewter] progress is " .. if SaveService.real then "saved" else "kept until this server closes")

	local due: { [string]: number } = {}
	local told: { [string]: boolean } = {}
	task.spawn(function()
		while closing == nil do
			task.wait(1)
			local now = os.clock()
			local open: { [string]: boolean } = {}
			for _, c in current() do
				local v = c.visit
				open[v.id] = true
				if due[v.id] == nil then
					due[v.id] = now + rules.autosave_s * (0.5 + math.random() / 2) -- not everyone at once
				elseif now >= due[v.id] then
					due[v.id] = now + rules.autosave_s
					task.spawn(function()
						if c.save() then
							told[v.id] = nil
						elseif not told[v.id] and os.time() - v.savedAt > 2 * rules.autosave_s then
							told[v.id] = true
							local player = Players:GetPlayerByUserId(v.userId)
							if player then
								notice:FireClient(
									player,
									"Roblox has trouble saving right now. Your newest progress may not be kept."
								)
							end
						end
					end)
				end
			end
			for id in due do
				if not open[id] then
					due[id], told[id] = nil, nil
				end
			end
		end
	end)

	game:BindToClose(function(reason: Enum.CloseReason)
		closing = reason
		local by = os.clock() + CLOSE_S
		leave(closingUnderPlayers())
		while atWork > 0 and os.clock() < by do
			task.wait(0.1)
		end
		if atWork > 0 then
			warn("[Lewter] the server closes with", atWork, "players not saved")
		end
	end)
end

return SaveService
