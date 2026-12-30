--!strict
-- A fallen player's way back (Core/Souls). When someone dies while a teammate still stands in the dungeon, their body
-- and everything on it stays, and so does their soul: a light over the body that only their own party can pick up. They
-- watch a teammate until that light reaches a Shrine of Return (ShrineService), or until they choose to go home.
--   Player attributes: Fallen, Watching (user id), SoulWith (who carries their soul, by name).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Souls = require(Shared.Core.Souls)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)

type RaidPlayer = RaidPlayers.RaidPlayer
type Light = { part: BasePart, at: Vector3 } -- at: where it was last, for when its carrier is suddenly gone

local SoulService = {}
local book = Souls.new()
local lights: { [number]: Light } = {}
local alone: { [number]: number } = {} -- since when nobody of their party stands

local COLOR = Color3.fromRGB(200, 160, 255)
local ALONE_S = 1.5 -- a teammate may be between two characters just now

local floorRay = RaycastParams.new()
floorRay.FilterType = Enum.RaycastFilterType.Include

local function of(userId: number): RaidPlayer?
	local player = Players:GetPlayerByUserId(userId)
	return player and RaidPlayers.get(player)
end

local function rootOf(rp: RaidPlayer?): BasePart?
	local c = rp and rp.state == "alive" and rp.combatant
	return if c and not c.fighter.dead then c.model:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- Everyone of a party who is on their feet in the dungeon, in a fixed order.
local function standing(party: string?): { number }
	local out: { number } = {}
	for player, rp in RaidPlayers.all() do
		if party ~= nil and rp.party == party and rp.place == "raid" and rootOf(rp) then
			table.insert(out, player.UserId)
		end
	end
	table.sort(out)
	return out
end

local function tellParty(party: string?, text: string)
	for _, id in standing(party) do
		RaidPlayers.notify(Players:GetPlayerByUserId(id) :: Player, text)
	end
end

-- The light itself --------------------------------------------------------------------------------

local take: (Player, number) -> ()

local function douse(owner: number)
	local l = lights[owner]
	if l then
		l.part:Destroy()
		lights[owner] = nil
	end
end

local function kindle(owner: number, size: number, at: Vector3): BasePart
	douse(owner)
	local p = Instance.new("Part")
	p.Name = "Soul"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * size
	p.Color, p.Material = COLOR, Enum.Material.Neon
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
	p.CFrame = CFrame.new(at)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = COLOR, 14, 2.5, false
	l.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(COLOR)
	e.Size = NumberSequence.new(0.35, 0.05)
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(0.6, 1.6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate, e.LightEmission = 12, 1
	e.Parent = p
	lights[owner] = { part = p, at = at }
	return p
end

-- It lies here for the party to find.
local function lie(owner: number, at: Vector3)
	local rp, soul = of(owner), book.souls[owner]
	if not (rp and soul) then
		return
	end
	local map = workspace:FindFirstChild("Map")
	floorRay.FilterDescendantsInstances = if map then { map } else {}
	local hit = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -24, 0), floorRay)
	local spot = (if hit then hit.Position else at - Vector3.new(0, 3, 0)) + Vector3.new(0, 3.2, 0)
	local p = kindle(owner, 1.3, spot)
	p.Anchored = true
	p:SetAttribute("Party", soul.party) -- client/FallenUi shows the prompt and the name to this party only
	p:SetAttribute("Owner", rp.player.DisplayName)
	CollectionService:AddTag(p, "Soul")
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Take the soul"
	pp.ObjectText = rp.player.DisplayName
	pp.KeyboardKeyCode, pp.GamepadKeyCode = Enum.KeyCode.G, Enum.KeyCode.ButtonY -- F searches the body
	pp.HoldDuration = 0.8
	pp.MaxActivationDistance = Config.LootRange
	pp.RequiresLineOfSight = false
	pp.UIOffset = Vector2.new(0, -40)
	pp.Parent = p
	pp.Triggered:Connect(function(player)
		take(player, owner)
	end)
	p.Parent = workspace
	rp.player:SetAttribute("SoulWith", nil)
end

-- It floats behind whoever carries it, for all to see.
local function follow(owner: number, root: BasePart)
	local count = 0
	for _, soul in
		Souls.carried(book, (Players:GetPlayerFromCharacter(root.Parent :: Model) :: Player).UserId)
	do
		count += if soul.owner == owner then 0 else 1
	end
	local at = root.CFrame * CFrame.new(1.3 - count * 1.3, 2.4, 1.5)
	local p = kindle(owner, 0.8, at.Position)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = root, p
	w.Parent = p
	p.Parent = workspace
end

take = function(player: Player, owner: number)
	local rp, l = RaidPlayers.get(player), lights[owner]
	local root = rootOf(rp)
	if not (rp and l and root) or (root.Position - l.part.Position).Magnitude > Config.LootRange + 3 then
		return
	end
	local why = Souls.take(book, owner, player.UserId, rp.party)
	if why == "not_yours" then
		RaidPlayers.notify(player, "This soul belongs to another party.")
	elseif why == nil then
		follow(owner, root)
		local fallen = of(owner)
		if fallen then
			fallen.player:SetAttribute("SoulWith", player.DisplayName)
			RaidPlayers.notify(
				player,
				`You carry {fallen.player.DisplayName}'s soul. Bring it to a Shrine of Return.`
			)
		end
	end
end

-- Watching ----------------------------------------------------------------------------------------

local function watch(rp: RaidPlayer, mates: { number }, stay: boolean)
	local player = rp.player
	local current = player:GetAttribute("Watching") :: number?
	local id = Souls.watch(mates, current, stay)
	local mate = if id then of(id) else nil
	local root = rootOf(mate)
	if not (mate and root) then
		return
	end
	if id ~= current then
		player:SetAttribute("Watching", id)
	end
	if player.ReplicationFocus ~= root then
		player.ReplicationFocus = root -- the world around their teammate streams in, and nowhere else
	end
	local floor = mate.player:GetAttribute("Floor")
	if player:GetAttribute("Floor") ~= floor then
		player:SetAttribute("Floor", floor)
	end
end

local function stopWatching(player: Player)
	player.ReplicationFocus = nil
	player:SetAttribute("Fallen", nil)
	player:SetAttribute("Watching", nil)
	player:SetAttribute("SoulWith", nil)
end

local function forget(owner: number)
	Souls.gone(book, owner)
	douse(owner)
	alone[owner] = nil
end

-- For ShrineService --------------------------------------------------------------------------------

-- The fallen teammate this player would bring back next.
function SoulService.next(player: Player): RaidPlayer?
	for _, soul in Souls.carried(book, player.UserId) do
		local rp = of(soul.owner)
		if rp and rp.state == "fallen" then
			return rp
		end
	end
	return nil
end

-- Stand them up at `at`. True if it worked; the new character appears a moment later.
function SoulService.raise(rp: RaidPlayer, at: CFrame, floor: number, health: number): boolean
	if rp.state ~= "fallen" then
		return false
	end
	forget(rp.player.UserId)
	task.spawn(function()
		RaidPlayers.bringBack(rp, at, floor, health)
		stopWatching(rp.player)
		RaidPlayers.notify(rp.player, "You're back! Your things are still on your body.")
	end)
	return true
end

-- Every now and then: souls whose carrier is gone, fallen who left or have nobody left, and what they see.
function SoulService.step(now: number)
	for owner, soul in table.clone(book.souls) do
		local rp = of(owner)
		if rp == nil or rp.state ~= "fallen" then
			forget(owner)
			continue
		end
		local mates = standing(soul.party)
		if #mates == 0 then
			alone[owner] = alone[owner] or now
			if now - alone[owner] >= ALONE_S then
				forget(owner)
				stopWatching(rp.player)
				RaidPlayers.giveUp(
					rp,
					"Nobody is left to bring you back. What you carried stays in the dungeon."
				)
			end
			continue
		end
		alone[owner] = nil
		local l = lights[owner]
		if soul.carrier and l then
			local root = rootOf(of(soul.carrier))
			if root then
				l.at = root.Position
				if not l.part.Parent then
					follow(owner, root) -- it was lost with the old body of someone who changed floors
				end
			else
				Souls.drop(book, owner)
				lie(owner, l.at)
				tellParty(soul.party, `{rp.player.DisplayName}'s soul has been dropped.`)
			end
		end
		watch(rp, mates, true)
	end
end

function SoulService.start()
	RaidPlayers.onFall = function(rp: RaidPlayer, character: Model): boolean
		local party = rp.party
		if party == nil or #standing(party) == 0 then
			return false
		end
		local id = rp.player.UserId
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		Souls.fall(book, id, party)
		lie(id, if root then root.Position else character:GetPivot().Position)
		rp.player:SetAttribute("Fallen", true)
		tellParty(party, `{rp.player.DisplayName} has fallen! Carry their soul to a Shrine of Return.`)
		return true
	end
	local last: { [Player]: number } = {}
	Net.get("Fallen").OnServerEvent:Connect(function(player, action)
		local now = os.clock()
		local rp = RaidPlayers.get(player)
		local soul = book.souls[player.UserId]
		if not rp or rp.state ~= "fallen" or not soul or now - (last[player] or 0) < 0.2 then
			return
		end
		last[player] = now
		if action == "next" then
			watch(rp, standing(soul.party), false)
		elseif action == "leave" then
			forget(player.UserId)
			stopWatching(player)
			tellParty(soul.party, `{player.DisplayName} went back to the village.`)
			RaidPlayers.giveUp(rp, "You leave the dungeon. What you carried stays there.")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return SoulService
