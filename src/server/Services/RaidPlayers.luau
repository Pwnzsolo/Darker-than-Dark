--!strict
-- Player lifecycle in the raid: starting kit, inventory, fighter, input, movement speed, death.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
local Contracts = require(Shared.Core.Contracts)
local Inventory = require(Shared.Core.Inventory)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Controls = require(Shared.Controls)
local Net = require(Shared.Net)
local Keybinds = require(Shared.Core.Keybinds)
local Combatants = require(script.Parent.Combatants)
local AbilityService = require(script.Parent.AbilityService)
local Abilities = require(Shared.Core.Abilities)
local Effects = require(Shared.Core.Effects)
local Noise = require(script.Parent.Noise)
local ProjectileService = require(script.Parent.ProjectileService)
local SaveService = require(script.Parent.SaveService)
local Tracks = require(script.Parent.Tracks)
local WornGear = require(script.Parent.WornGear)
local Hollowed = require(Shared.Core.Hollowed)
local Dodge = require(Shared.Core.Dodge)
local Carry = require(Shared.Core.Carry)
local HubModel = require(Shared.Core.HubModel)
local Profile = require(Shared.Core.Profile)
local Progression = require(Shared.Core.Progression)
local QuestModel = require(Shared.Core.QuestModel)
local RaidClaims = require(Shared.Core.RaidClaims)
local Trophies = require(Shared.Core.Trophies)
local Unlocks = require(Shared.Core.Unlocks)
local Saves = require(Shared.Core.Saves)
local Upgrade = require(Shared.Core.Upgrade)
local TownSquare = require(script.Parent.Parent.TownSquare)

export type RaidPlayer = {
	player: Player,
	inventory: Inventory.Inventory,
	combatant: Combatants.Combatant?,
	-- fallen: dead, but a teammate may still bring them back (SoulService); closed: the server is closing
	state: "alive" | "fallen" | "dead" | "extracted" | "town" | "closed",
	place: "town" | "raid", -- where the next character spawns
	party: string?, -- who they are in the raid with: no harm between them (MatchService)
	dungeon: string?, -- the dungeon they are in, or in which they just died (Data/Raid/dungeons.csv)
	corner: number, -- which corner entrance their party uses, on every floor
	hub: HubModel.Hub, -- stash, gold and what they wear (Core/HubModel); saved by SaveService
	visit: Saves.Visit,
	claims: RaidClaims.Claims?, -- the raid they are in, or were in last
	entering: Inventory.Inventory?, -- what they take along, until their character stands in the raid
	settling: boolean?, -- on the way out: what they keep is being settled
	gearStamina: number, -- what worn affixes add to the fighter's stamina now
	worn: boolean?, -- something just wore out: refresh after the simulation step
	attackWasHeld: boolean,
	dodgeWasHeld: boolean?,
	roll: { path: Dodge.Path, start: number, root: BasePart }?, -- a dodge roll in progress (ms)
	nextStep: number,
	speed: number?,
	enteredAt: number, -- when this raid began for them
	fellAt: number?, -- when they fell; the time spent waiting for help earns nothing
	returning: { at: CFrame, floor: number, health: number }?, -- brought back: where, and with what share of health
	kills: { [string]: number }, -- enemy id -> how many they or a teammate beside them killed
	quests: QuestModel.Raid?, -- what this raid did for their quests so far
	questsSent: string?, -- the list their screen has
	trading: boolean?, -- at a table with someone (TradeService): nothing else may change their things
	news: string?, -- what the raid was worth, told in town
	trophyNews: string?,
}

local RaidPlayers = {}
local progression = Db.stalls.hub.progression
local DEBUG = game:GetService("RunService"):IsStudio()
local byPlayer: { [Player]: RaidPlayer } = {}
local invChanged = Net.get("InventoryChanged")
local notice = Net.get("Notice")

-- Hooks set by other services (avoids require cycles).
RaidPlayers.onDeath = nil :: ((RaidPlayer, Model) -> ())?
-- Set by SoulService: they died here. True if they stay for a teammate to bring them back.
RaidPlayers.onFall = nil :: ((RaidPlayer, Model) -> boolean)?
-- Set by TradeService: they are leaving for the dungeon, so get up from the table. May wait.
RaidPlayers.beforeRaid = nil :: ((RaidPlayer) -> ())?

function RaidPlayers.newUid(): string
	return HttpService:GenerateGUID(false)
end

function RaidPlayers.get(player: Player): RaidPlayer?
	return byPlayer[player]
end

function RaidPlayers.all(): { [Player]: RaidPlayer }
	return byPlayer
end

function RaidPlayers.notify(player: Player, text: string)
	notice:FireClient(player, text)
end

-- Everyone alive on one floor of the dungeon.
function RaidPlayers.tellFloor(layer: number, text: string)
	for player, rp in byPlayer do
		if rp.state == "alive" and ((player:GetAttribute("Floor") :: number?) or 1) == layer then
			RaidPlayers.notify(player, text)
		end
	end
end

-- What a client may know about an item.
function RaidPlayers.itemView(it: Inventory.Item): any
	return {
		uid = it.uid,
		templateId = it.templateId,
		rarity = it.rarity,
		quantity = it.quantity,
		affixes = it.affixes,
		wear = it.wear,
		lent = it.lent,
	}
end
local itemView = RaidPlayers.itemView

local function snapshot(inv: Inventory.Inventory)
	local equipped = {}
	for slot, it in inv.equipped do
		equipped[slot] = itemView(it)
	end
	local bag = {}
	for _, p in inv.bag.placed do
		local view = itemView(p.item)
		view.x, view.y, view.w, view.h, view.rotated = p.x, p.y, p.w, p.h, p.rotated
		table.insert(bag, view)
	end
	local belt = {}
	for slot = 1, 5 do
		local it = inv.belt[slot]
		belt[slot] = if it then itemView(it) else false -- keeps the array dense for the remote
	end
	local keys = {}
	for _, it in inv.keys do
		table.insert(keys, itemView(it))
	end
	local s = Inventory.stats(inv)
	return {
		equipped = equipped,
		bag = bag,
		belt = belt,
		keys = keys,
		bagW = inv.bag.w,
		bagH = inv.bag.h,
		weightKg = s.weightKg,
		armor = s.armorPhys,
		weaponDamage = s.weaponDamage,
		speed = s.speed,
	}
end

-- A carried torch is a real light everyone can see (and a beacon for everyone hunting you).
local function updateTorch(rp: RaidPlayer, character: Model)
	local hasTorch, carried = false, nil :: string?
	for slot, it in rp.inventory.equipped do
		if
			slot:sub(1, 7) == "utility" and (it.templateId == "use_torch" or it.templateId == "use_lantern")
		then
			hasTorch, carried = true, it.templateId
		end
	end
	-- a Lampwraith snuffed it: it can't be relit for a while (Core/Lampwraith)
	if ((character:GetAttribute("SnuffedUntil") :: number?) or 0) > os.clock() then
		hasTorch = false
	end
	local hand = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
	if not hand then
		return
	end
	local light = hand:FindFirstChild("TorchLight") :: PointLight?
	if hasTorch and not light then
		local l = Instance.new("PointLight")
		l.Name = "TorchLight"
		l.Color = Color3.fromRGB(255, 170, 90)
		l.Range = 28
		l.Brightness = 0.6
		l.Shadows = false -- a hand-held light would cast the carrier's own body over everything
		l.Parent = hand
	elseif not hasTorch and light then
		light:Destroy()
	end
	character:SetAttribute("TorchLit", hasTorch)
	character:SetAttribute("TorchTemplate", if hasTorch then carried else nil) -- what the hand shows
end

-- Put out a carried torch; it can't be relit for this long.
function RaidPlayers.snuff(character: Model, seconds: number)
	local player = Players:GetPlayerFromCharacter(character)
	local rp = player and byPlayer[player]
	if not rp then
		return
	end
	local until_ = os.clock() + seconds
	character:SetAttribute(
		"SnuffedUntil",
		math.max(until_, (character:GetAttribute("SnuffedUntil") :: number?) or 0)
	)
	updateTorch(rp, character)
	task.delay(seconds + 0.1, function()
		if character.Parent then
			updateTorch(rp, character)
		end
	end)
end

-- A player's bow, crossbow, staff or rod goes off: at what the crosshair is on.
local function shoot(c: Combatants.Combatant, _now: number)
	local missile = Combatants.missile(c.weaponFamily)
	local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local attack = c.fighter.attack
	if not (missile and root and attack) then
		return
	end
	local look = root.CFrame.LookVector
	local from = root.Position + Vector3.new(0, 1.5, 0) + look
	local at = c.aim
	if not at or (at - from):Dot(look) <= 0 then
		at = from + look * 100
	end
	ProjectileService.fire(
		c,
		missile,
		from,
		ProjectileService.aim(missile, from, at :: Vector3),
		c.weaponDamage * attack.damage_mult * (c.shotPower or 1),
		nil,
		c.swing
	)
end

-- The quest list on this player's screen, when it changed (client/QuestUi). Empty outside a raid.
local questEvent = Net.get("QuestTasks")
local function showQuests(rp: RaidPlayer)
	local tasks = if rp.quests and rp.state == "alive"
		then QuestModel.tasks(rp.quests, rp.inventory, Db.stalls)
		else {}
	local bits = {}
	for _, t in tasks do
		table.insert(bits, `{t.id} {t.have}`)
	end
	local now = table.concat(bits, " ")
	if now ~= rp.questsSent then
		rp.questsSent = now
		questEvent:FireClient(rp.player, tasks)
	end
end

-- Something a quest may count: a monster beaten, a chest opened.
function RaidPlayers.quest(rp: RaidPlayer, event: Contracts.Event)
	if rp.quests and rp.state == "alive" then
		if #Contracts.event(rp.quests.tracker, event, Db.stalls.merchant.contracts) > 0 then
			showQuests(rp)
		end
	end
end

-- Push inventory to the owner and refresh everything gear affects (armour, weapon, speed).
function RaidPlayers.refresh(rp: RaidPlayer)
	local s = Inventory.stats(rp.inventory)
	local c = rp.combatant
	if c then
		c.fighter.armor = s.armorPhys
		c.fighter.plate = s.plate
		local w = rp.inventory.equipped.primary
		c.weaponFamily, c.weaponDamage, c.reachStuds =
			Combatants.weapon(if w then Db.items.templates[w.templateId] else nil)
		if w then
			c.weaponDamage = s.weaponDamage -- with its rarity, affixes and wear
		end
		c.ranged = Combatants.missile(c.weaponFamily) ~= nil
		local class, f = rp.inventory.class, c.fighter
		f.maxHealth = class.base_health + s.maxHealth
		f.health = math.min(f.health, f.maxHealth)
		f.maxStamina += s.maxStamina - rp.gearStamina
		rp.gearStamina = s.maxStamina
		f.stamina = math.min(f.stamina, f.maxStamina)
		f.regenPerS = class.stamina_regen * (1 + s.staminaRegenPct / 100)
		c.model:SetAttribute("MaxStamina", f.maxStamina)
		local hum = c.model:FindFirstChildOfClass("Humanoid")
		if hum and hum.MaxHealth ~= f.maxHealth then
			hum.MaxHealth = f.maxHealth
		end
		c.model:SetAttribute("BaseSpeed", s.speed / 100 * Config.StudsPerMetre)
		c.model:SetAttribute("CarryKg", s.weightKg)
		c.model:SetAttribute("ArmorNoise", s.noise)
		c.model:SetAttribute("WeaponTemplate", if w then w.templateId else nil)
		local off = rp.inventory.equipped.offhand
		c.model:SetAttribute("OffhandTemplate", if off then off.templateId else nil)
		updateTorch(rp, c.model)
		WornGear.apply(c.model, rp.inventory.equipped)
	end
	invChanged:FireClient(rp.player, snapshot(rp.inventory))
	showQuests(rp)
end

-- A monster died: it counts for whoever killed it and for teammates close by. PvP gives nothing.
function RaidPlayers.credit(by: Combatants.Combatant?, enemyId: string)
	local player = by and by.player
	local killer = player and byPlayer[player]
	local root = by and by.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (killer and root) or not progression.enemyXp[enemyId] then
		return
	end
	local reach = progression.p.share_range_m * Config.StudsPerMetre
	for _, rp in byPlayer do
		local mate = rp ~= killer and rp.party ~= nil and rp.party == killer.party and rp.state == "alive"
		local mRoot = rp.combatant and rp.combatant.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rp == killer or (mate and mRoot and (mRoot.Position - root.Position).Magnitude <= reach) then
			rp.kills[enemyId] = (rp.kills[enemyId] or 0) + 1
			RaidPlayers.quest(rp, { kind = "kill", enemy = enemyId })
			RaidPlayers.lesson(rp, "fight")
		end
	end
end

-- The first steps, ticked off on a beginner's screen (client/Coach): the player attribute Lessons is their list so far.
local LESSONS = { fight = 1, chest = 2 }
function RaidPlayers.lesson(rp: RaidPlayer, what: string)
	local done = rp.player:GetAttribute("Lessons") :: number?
	local bit = LESSONS[what]
	if done and bit32.band(done, bit) == 0 then
		rp.player:SetAttribute("Lessons", bit32.bor(done, bit))
	end
end

-- Are they in a dungeon that lends them their gear?
local function onLoan(rp: RaidPlayer): boolean
	return rp.dungeon ~= nil and Db.dungeons[rp.dungeon].lent_gear == 1
end

-- What these are worth in gold.
function RaidPlayers.worth(items: { any }): number
	local value = 0
	for _, it in items do
		local t = Db.items.templates[it.templateId]
		local r = Db.rarities[it.rarity]
		value += (if t then t.base_value else 0) * it.quantity * (if r then r.value_mult else 1)
	end
	return math.floor(value)
end

local function ownItems(inv: Inventory.Inventory): { Inventory.Item }
	local out = {}
	for _, item in Inventory.allItems(inv) do
		if not item.lent then
			table.insert(out, item)
		end
	end
	return out
end

-- Everyone may see what is on a player's trophy wall (client/TrophyWall).
local function showTrophies(rp: RaidPlayer)
	rp.player:SetAttribute("Trophies", Trophies.mask(Db.trophies, rp.hub.profile.cosmetics))
end

-- They got out alive: what goes on their wall for it?
local function award(rp: RaidPlayer, inv: Inventory.Inventory, healthPct: number)
	local dungeon = rp.dungeon or "mansion"
	local won = Trophies.earned(Db.trophies, rp.hub.profile.cosmetics, {
		dungeon = dungeon,
		floor = (rp.player:GetAttribute("Floor") :: number?) or 1,
		kills = rp.kills,
		value = RaidPlayers.worth(ownItems(inv)),
		healthPct = healthPct,
		season = if dungeon == "mansion" then workspace:GetAttribute("Season") :: string? else nil,
	})
	if #won == 0 then
		return
	end
	local profile = table.clone(rp.hub.profile)
	profile.cosmetics = table.clone(profile.cosmetics)
	local names = {}
	for _, row in won do
		profile.cosmetics[row.id] = true
		table.insert(names, row.name)
	end
	rp.hub = table.clone(rp.hub)
	rp.hub.profile = profile
	showTrophies(rp)
	rp.trophyNews = `New on your trophy wall: {table.concat(names, ", ")}!`
end

-- Classes that open now: `raid` is what they did, if they got out.
local function unlock(rp: RaidPlayer, raid: Unlocks.Raid?)
	local won = Unlocks.earned(Db.unlocks, rp.hub.profile, raid)
	if #won == 0 then
		return
	end
	local profile = table.clone(rp.hub.profile)
	profile.unlocked = table.clone(profile.unlocked)
	local names = {}
	for _, id in won do
		profile.unlocked[id] = true
		table.insert(names, Db.classes[id].name)
	end
	rp.hub = table.clone(rp.hub)
	rp.hub.profile = profile
	local text = `New in the Class Book: {table.concat(names, " and ")}!`
	rp.news = if rp.news then `{text} {rp.news}` else text
end

-- What the raid taught the class they played (Core/Progression).
local function learnFrom(rp: RaidPlayer, extracted: boolean)
	local classId = rp.hub.classId
	local raid = { extracted = extracted, seconds = time() - rp.enteredAt, kills = rp.kills }
	rp.kills, rp.enteredAt = {}, time()
	local xp = Progression.xpFor(raid, progression) or 0
	local profile, levels, why = Progression.gain(rp.hub.profile, classId, raid, progression)
	if not profile then
		warn("[Lewter] no XP for", rp.player.Name, why)
		return
	end
	rp.hub = HubModel.withProfile(rp.hub, profile, Db.stalls.hub)
	local top = levels[#levels]
	if top then
		local choice = false
		for _, l in levels do
			choice = choice or l.choice
		end
		rp.news = `Your {Db.classes[classId].name} is now level {top.level}! `
			.. (if choice then "Choose a new ability and a talent" else "Choose a talent")
			.. " at the training board."
	elseif xp > 0 then
		rp.news = `Your {Db.classes[classId].name} gained {xp} experience.`
	end
end

-- Save this player now. Waits; true once it has arrived. Then what they brought into their raid is settled, if they are
-- out of it.
function RaidPlayers.save(rp: RaidPlayer): boolean
	local claims, out = rp.claims, rp.hub.profile.activeRaid == nil
	local ok = SaveService.save(rp.visit, HubModel.save(rp.hub))
	if ok and claims and out then
		SaveService.settled(claims, rp.visit.userId)
	end
	return ok
end
local save = RaidPlayers.save

-- The raid ended without them doing anything wrong: they get back what they brought, and nothing else (D-007).
local function giveBack(rp: RaidPlayer)
	local raidId = rp.hub.profile.activeRaid
	if raidId then
		local left = if rp.claims then rp.claims.left else {}
		local profile = Profile.returnFromRaid(rp.hub.profile, Db.stalls.hub.profile, raidId, left)
		rp.hub = HubModel.withProfile(rp.hub, profile, Db.stalls.hub)
		rp.quests = nil
	end
end

-- The raid is over for this player: with what they carry, the way they got out and how healthy they were, or with
-- nothing. Returns the gold banked, and whether it went well: if not, they have back what they brought.
local function settle(
	rp: RaidPlayer,
	inv: Inventory.Inventory?,
	how: string?,
	healthPct: number?
): (number, boolean)
	local hub, gold, why, faults = Carry.leave(rp.hub, inv, Db.stalls.hub, Db.stalls.merchant, onLoan(rp))
	if hub then
		rp.hub = hub
		local raid = if inv then { kills = rp.kills, value = RaidPlayers.worth(ownItems(inv)) } else nil
		if inv then
			award(rp, inv, healthPct or 100)
		end
		learnFrom(rp, inv ~= nil)
		if inv and how and rp.quests then
			local profile, text = QuestModel.leave(rp.hub.profile, rp.quests, inv, how, Db.stalls)
			rp.hub = HubModel.withProfile(rp.hub, profile, Db.stalls.hub)
			if text then
				rp.news = if rp.news then `{text} {rp.news}` else text
			end
		end
		unlock(rp, raid)
	else
		warn("[Lewter] raid result refused for", rp.player.Name, why)
		if inv then -- they got out: our mistake must not cost them their own things too
			giveBack(rp)
		end
	end
	for _, fault in faults do
		warn("[Lewter] left out of the raid result for", rp.player.Name, fault)
	end
	rp.quests = nil
	task.spawn(save, rp)
	return gold, hub ~= nil
end

-- Back to the Town Square after a raid ends (extracted or dead).
-- Set by FloorService: a player starts a raid.
RaidPlayers.onEnter = nil :: ((RaidPlayer) -> ())?

local function sendToTown(rp: RaidPlayer, delay: number)
	rp.place = "town"
	task.delay(delay, function()
		if rp.player.Parent then
			rp.player:LoadCharacter()
		end
	end)
end

local function welcome(rp: RaidPlayer): string
	local name = Db.classes[rp.hub.classId].name
	if Carry.needsKit(rp.hub) and RaidPlayers.level(rp) == 1 then
		return `Welcome! You are a {name}. New here? Try The Old Cellars by the inn: the gear is lent and nothing is lost.`
	end
	return `You are a {name}. The Class Book in the village has the others.`
end

-- A character in town: no fighting, no kit; it stands by the fountain.
local function inTown(rp: RaidPlayer, character: Model)
	rp.state = "town"
	rp.combatant = nil
	rp.player:SetAttribute("Place", "town") -- the client switches to daylight (client/Ambience)
	rp.player:SetAttribute("Party", nil)
	rp.party = nil
	if rp.hub.profile.activeRaid ~= nil then
		settle(rp, nil) -- back without extracting: what they took is gone
	end
	rp.dungeon = nil
	rp.player:SetAttribute("Lessons", nil)
	rp.inventory = Inventory.new(Db.items, Db.classes[rp.hub.classId])
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if root then
		character:PivotTo(TownSquare.arrival())
	end
	RaidPlayers.refresh(rp)
	RaidPlayers.notify(
		rp.player,
		if rp.trophyNews then rp.trophyNews .. " " .. (rp.news or "") else rp.news or welcome(rp)
	)
	rp.news, rp.trophyNews = nil, nil
end

-- Another class, in the village only. Each class keeps its own loadout.
function RaidPlayers.pickClass(rp: RaidPlayer, classId: string): string?
	if rp.state ~= "town" or rp.place ~= "town" then
		return "not_in_town"
	end
	if not (Config.AllClasses or Unlocks.isOpen(Db.unlocks, rp.hub.profile.unlocked, classId)) then
		return "class_locked"
	end
	local hub, why = HubModel.pickClass(rp.hub, classId)
	if not hub then
		return why
	end
	rp.hub = hub
	rp.inventory = Inventory.new(Db.items, Db.classes[classId])
	RaidPlayers.refresh(rp)
	return nil
end

-- The level of the class they play now.
function RaidPlayers.level(rp: RaidPlayer): number
	local class = rp.hub.profile.classes[rp.hub.classId]
	return if class then class.level else 1
end

local claimsNow: { [string]: RaidClaims.Claims } = {} -- by dungeon

-- A new raid begins in this dungeon (MatchService).
function RaidPlayers.newRaid(dungeon: string)
	claimsNow[dungeon] = RaidClaims.new(RaidPlayers.newUid())
end

function RaidPlayers.endRaid(dungeon: string)
	local claims = claimsNow[dungeon]
	if claims then
		SaveService.raidOver(claims)
		claimsNow[dungeon] = nil
	end
end

-- Pack what they take into the raid. Their saved progress has to say so before they go: if the server then crashes
-- while someone else walks out with their sword, the save must not bring it back. Waits; false if it can't be saved.
local function pack(rp: RaidPlayer): boolean
	local dungeon = rp.dungeon or "mansion"
	local claims = claimsNow[dungeon] or RaidClaims.new(RaidPlayers.newUid())
	claimsNow[dungeon] = claims
	if rp.hub.profile.activeRaid ~= nil then
		settle(rp, nil)
	end
	local lent = onLoan(rp)
	if lent then
		RaidPlayers.notify(
			rp.player,
			"This gear is lent to you. Your own things are safe at home, and what you find is yours to keep."
		)
	elseif Carry.needsKit(rp.hub) then
		RaidPlayers.notify(
			rp.player,
			"You have no weapon, so you are lent a worn kit. Bring it back and it's yours."
		)
	end
	local before, classId = rp.hub, rp.hub.classId
	local kit = (Config.Kits :: any)[classId]
	local hub, inv, why = Carry.enter(before, claims.raidId, kit, Db.stalls.hub, RaidPlayers.newUid, lent)
	if not (hub and inv) then
		warn("[Lewter] can't take gear along for", rp.player.Name, why)
		rp.entering = Inventory.new(Db.items, Db.classes[classId])
		return true
	end
	rp.hub, rp.claims = hub, claims
	if not save(rp) or rp.visit.state ~= "open" then
		rp.hub = before
		return false
	end
	RaidClaims.enter(claims, rp.visit.userId, hub.profile.items, inv)
	rp.quests = QuestModel.enter(hub.profile, inv, Db.stalls)
	rp.entering = inv
	return true
end

-- Their next character stands at their corner of their dungeon.
local function toEntrance(rp: RaidPlayer)
	local floor = Db.dungeons[rp.dungeon or "mansion"].first_floor
	for _, sp in CollectionService:GetTagged("RaidEntrance") do
		if
			sp:IsA("SpawnLocation")
			and sp:GetAttribute("Corner") == rp.corner
			and sp:GetAttribute("Layer") == floor
		then
			rp.player.RespawnLocation = sp
		end
	end
end

-- Into the dungeon with what they wear, at the party's corner (MatchService).
function RaidPlayers.enterRaid(player: Player, dungeon: string, party: string, corner: number)
	local rp = byPlayer[player]
	if rp and rp.state == "town" then
		rp.place, rp.party, rp.corner, rp.dungeon = "raid", party, corner, dungeon
		player:SetAttribute("Party", party) -- teammates see each other's names (client/PartyUi)
		toEntrance(rp)
		if rp.trading and RaidPlayers.beforeRaid then
			RaidPlayers.beforeRaid(rp)
		end
		if not pack(rp) then
			rp.place, rp.party, rp.dungeon = "town", nil, nil
			player:SetAttribute("Party", nil)
			RaidPlayers.notify(
				player,
				"Your progress can't be saved right now, so you stay here. Try again soon."
			)
		elseif player.Parent then
			player:LoadCharacter()
		end
	end
end

-- Anyone still in this dungeon, or lying dead in it?
function RaidPlayers.inRaid(dungeon: string): boolean
	for player, rp in byPlayer do
		if rp.dungeon == dungeon and (rp.place == "raid" or player:GetAttribute("Place") == "raid") then
			return true
		end
	end
	return false
end

-- Nobody will bring this fallen player back, or they don't want to wait: their raid ends as any death does.
function RaidPlayers.giveUp(rp: RaidPlayer, why: string)
	if rp.state ~= "fallen" then
		return
	end
	rp.state = "dead"
	rp.enteredAt += time() - (rp.fellAt or time())
	rp.fellAt = nil
	settle(rp, nil)
	RaidPlayers.notify(rp.player, why)
	sendToTown(rp, 1.5)
end

-- A teammate brought them back: they stand up at `at` with a share of their health and empty hands. What they carried
-- lies on their body, still marked as theirs. Waits for the new character.
function RaidPlayers.bringBack(rp: RaidPlayer, at: CFrame, floor: number, health: number): boolean
	if rp.state ~= "fallen" or not rp.player.Parent then
		return false
	end
	rp.enteredAt += time() - (rp.fellAt or time())
	rp.fellAt = nil
	rp.entering = Inventory.new(Db.items, Db.classes[rp.hub.classId])
	rp.returning = { at = at, floor = floor, health = health }
	rp.state = "dead" -- until the new character stands: nobody can bring them back twice
	rp.player:LoadCharacter()
	return true
end

local function onCharacter(rp: RaidPlayer, character: Model)
	local back = rp.returning
	rp.returning = nil
	if rp.place == "town" then
		inTown(rp, character)
		return
	end
	local classId = rp.hub.classId
	local class = Db.classes[classId]
	character:SetAttribute("ArrivedAt", time())
	if back then
		rp.player:SetAttribute("Floor", back.floor)
	elseif RaidPlayers.onEnter then
		RaidPlayers.onEnter(rp)
	end
	if not back then
		rp.player:SetAttribute("Lessons", if onLoan(rp) then 0 else nil)
	end
	rp.player:SetAttribute("Place", "raid") -- monsters give a fresh arrival a moment (MonsterService)
	if rp.entering == nil then
		pack(rp) -- starting in the dungeon (Config.StartInTown)
	end
	rp.inventory = rp.entering or Inventory.new(Db.items, class)
	rp.entering = nil
	rp.gearStamina = 0
	if not back then
		rp.enteredAt, rp.kills = time(), {}
	end
	rp.state = "alive"
	local now = time() * 1000
	local c: Combatants.Combatant = {
		model = character,
		fighter = Combat.newFighter(class, { team = rp.party or tostring(rp.player.UserId), now = now }),
		weaponFamily = "sword",
		weaponDamage = 0,
		reachStuds = 6,
		player = rp.player,
		attackHeldSince = nil,
		wantBlock = false,
		swingDir = "left",
		checkedWall = false,
		truce = Db.dungeons[rp.dungeon or "mansion"].friendly_fire == 0,
		onDeath = function(_self, _by)
			rp.state = "dead"
			if RaidPlayers.onDeath then
				RaidPlayers.onDeath(rp, character)
			end
			if RaidPlayers.onFall and RaidPlayers.onFall(rp, character) then
				rp.state, rp.fellAt = "fallen", time()
				return -- what they brought is settled once it is clear whether they come back
			end
			settle(rp, nil)
			RaidPlayers.notify(
				rp.player,
				if onLoan(rp)
					then "You fell. Your own things are safe at home, so dust yourself off and try again!"
					else "You died. Everything you carried stays on your body."
			)
			sendToTown(rp, Config.RespawnDelayS)
		end,
	}
	c.onActive = function(self, at)
		if self.ranged then
			shoot(self, at)
		end
	end
	c.dodge = Dodge.new("stamina") -- every class pays for a roll with stamina
	AbilityService.attach(c, classId, rp.hub.loadouts[classId])
	rp.roll = nil
	rp.combatant = c
	character:WaitForChild("HumanoidRootPart", 10)
	if back then
		character:PivotTo(back.at)
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		-- Death is decided by Combat, never by Roblox's default health handling.
		hum.BreakJointsOnDeath = false
		hum.RequiresNeck = false
		-- a name over the head would give an ambush away
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	Combatants.add(c)
	RaidPlayers.refresh(rp)
	c.fighter.health, c.fighter.stamina = c.fighter.maxHealth, c.fighter.maxStamina -- with what the gear adds
	if back then
		c.fighter.health *= back.health
	end
end

-- End this character's raid without dying (extraction). `how`: a type in extractions.csv. Returns what came
-- out and the gold among it; nothing if it could not be brought home. May wait for
-- SaveService.claim, but the character is out of the raid at once.
function RaidPlayers.extract(rp: RaidPlayer, how: string): ({ Inventory.Item }?, number)
	rp.state, rp.settling = "extracted", true
	local c = rp.combatant
	local healthPct = if c then c.fighter.health / c.fighter.maxHealth * 100 else 100
	rp.combatant = nil
	if c then
		Combatants.remove(c.model)
		c.model:Destroy()
	end
	local claims = rp.claims
	if claims and SaveService.claim(claims, rp.visit.userId, rp.inventory) then
		RaidPlayers.notify(rp.player, "Some things that belonged to others could not be saved and are gone.")
	end
	local items = ownItems(rp.inventory)
	local gold, home = settle(rp, rp.inventory, how, healthPct)
	rp.settling = nil
	sendToTown(rp, 1.5)
	return if home then items else nil, gold
end

-- May they go on a raid? A stash that is too full has to be cleared first.
function RaidPlayers.ready(rp: RaidPlayer): boolean
	return #rp.hub.profile.overflow == 0
end

-- A blow wears the weapon that lands it and what it lands on: the shield if it was blocked, else a piece of armour.
-- Runs inside the simulation step, so it only changes tables.
local ARMOR_SLOTS = { "head", "chest", "hands", "legs", "feet" }
local function wearDown(rp: RaidPlayer, item: Inventory.Item?): ()
	if item and not Inventory.wornOut(Db.items, item) then
		Upgrade.wear(item :: any, Db.town.wear_per_hit, Db.stalls.merchant)
		rp.worn = rp.worn or Inventory.wornOut(Db.items, item)
	end
end

local function onResolved(c: Combatants.Combatant, target: Combatants.Combatant, kind: string)
	local by = c.player and byPlayer[c.player]
	if by and by.combatant == c then
		wearDown(by, by.inventory.equipped.primary)
	end
	local on = target.player and byPlayer[target.player]
	if on and on.combatant == target then
		local worn = on.inventory.equipped
		if kind == "hit" then
			local pieces: { Inventory.Item } = {}
			for _, slot in ARMOR_SLOTS do
				local piece = worn[slot]
				if piece then
					table.insert(pieces, piece)
				end
			end
			if #pieces > 0 then
				wearDown(on, pieces[math.random(#pieces)])
			end
		else
			wearDown(on, worn.offhand or worn.primary)
		end
	end
end

local HIDDEN_NOISE = 0.35 -- how far the steps of someone hidden carry

-- Per-step input and movement for every living player. `now` in ms, `dt` in seconds.
function RaidPlayers.step(now: number, dt: number)
	local p = Db.combat.p
	for player, rp in byPlayer do
		local c = rp.combatant
		if c and rp.state == "alive" and not c.fighter.dead then
			-- dodge roll (C): no attacking or blocking until it ends
			local dodge = Controls.held(player, "Dodge")
			local held = Effects.has(c.statuses or {}, "root", now)
			if dodge and not rp.dodgeWasHeld and c.dodge and not held and not AbilityService.dashing(c) then
				local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = c.model:FindFirstChildOfClass("Humanoid")
				if root and hum then
					local S = Config.StudsPerMetre
					local pos, mv, look = root.Position / S, hum.MoveDirection, root.CFrame.LookVector
					local chest = rp.inventory.equipped.chest
					local t = chest and Db.items.templates[chest.templateId]
					local path = Dodge.try(c.dodge, c.fighter, Db.combat, {
						from = { x = pos.X, y = pos.Y, z = pos.Z },
						move = { x = mv.X, y = 0, z = mv.Z },
						facing = { x = look.X, y = 0, z = look.Z },
					}, Dodge.weight(t and t.family), now)
					if path then
						c.attackHeldSince = if c.ranged then nil else c.attackHeldSince -- a drawn bow is let down
						rp.roll = { path = path, start = now, root = root }
						c.model:SetAttribute("Rolling", true)
						Noise.emit(root.Position, Hollowed.footstepRadius(Db.ai, 0, true), c.model)
					end
				end
			end
			rp.dodgeWasHeld = dodge
			local rolling = (c.dodge ~= nil and Dodge.rolling(c.dodge, now)) or AbilityService.dashing(c)
			local attack = Controls.held(player, "Attack") and not rolling
			if attack and not rp.attackWasHeld then
				if DEBUG then
					print("[Lewter] attack pressed by", player.Name)
				end
				Combatants.pressAttack(c, now)
			elseif not attack and rp.attackWasHeld then
				Combatants.releaseAttack(c, now)
			end
			rp.attackWasHeld = attack
			Combatants.setBlock(c, Controls.held(player, "Block") and not rolling, now)

			local hum = c.model:FindFirstChildOfClass("Humanoid")
			if hum then
				local base = (c.model:GetAttribute("BaseSpeed") :: number?) or 10
				local f = c.fighter
				local moving = hum.MoveDirection.Magnitude > 0.1
				local statuses = c.statuses or {}
				local drawing = Combatants.drawing(c)
				local sprint = Controls.held(player, "Sprint")
					and not f.casting
					and not Effects.has(statuses, "walk_only", now)
					and moving
					and not drawing
					and f.stamina > 0
					and f.phase == "idle"
				if sprint then
					Combat.spendStamina(f, Db.combat, p.sprint_stamina_per_s * dt, now)
				end
				local mult = if sprint
					then p.sprint_speed_mult
					elseif f.blocking or f.casting or f.phase ~= "idle" then 0.6
					elseif drawing then p.draw_speed_mult
					else 1
				-- a Lampwraith's chilling touch slows for a moment
				if c.model:GetAttribute("UsingItem") then
					mult *= 0.5 -- drinking or bandaging
				end
				local chill = (c.model:GetAttribute("ChillUntil") :: number?) or 0
				if chill > os.clock() then
					mult *= 1 - ((c.model:GetAttribute("ChillPct") :: number?) or 0) / 100
				end
				mult *= Effects.modifiers(statuses, now).speed
				rp.speed = base * mult
				-- footsteps: monsters (and later players' audio) hear you move
				local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
				if moving and root then
					Tracks.step(c.model, root.Position, f.health < f.maxHealth * 0.4, true)
				end
				if moving and root and now >= rp.nextStep then
					rp.nextStep = now + (if sprint then 300 else 450)
					local radius = Hollowed.footstepRadius(
						Db.ai,
						(c.model:GetAttribute("ArmorNoise") :: number?) or 0,
						sprint
					)
					if c.caster then
						radius *= 1 + Abilities.talent(c.caster, "footstep_noise_pct") / 100
						if Abilities.hidden(c.caster) then
							radius *= HIDDEN_NOISE
						end
					end
					Noise.emit(root.Position, radius, c.model)
				end
			end
		end
	end
end

local rollRay = RaycastParams.new()
rollRay.FilterType = Enum.RaycastFilterType.Exclude
rollRay.RespectCanCollide = true
local ROLL_RAYS = { 0, -2.6 } -- from the root: chest height, and knee height for chests and barrels

-- Move a rolling character along its path (outside the simulation: it writes the root's CFrame).
-- A wall in the way ends the roll there.
local function moveRoll(rp: RaidPlayer, now: number)
	local roll = rp.roll
	local c = rp.combatant
	if not (roll and c and c.dodge) then
		return
	end
	local elapsed = now - roll.start
	if not Dodge.rolling(c.dodge, now) or elapsed >= roll.path.duration or not roll.root.Parent then
		rp.roll = nil
		c.model:SetAttribute("Rolling", nil)
		return
	end
	local S = Config.StudsPerMetre
	local at = Dodge.at(roll.path, elapsed)
	local target = Vector3.new(at.x * S, roll.root.Position.Y, at.z * S)
	local from = roll.root.Position
	rollRay.FilterDescendantsInstances = { c.model }
	local step = target - from
	if step.Magnitude > 1e-3 then
		for _, y in ROLL_RAYS do
			if workspace:Raycast(from + Vector3.new(0, y, 0), step + step.Unit * 1.2, rollRay) then
				Dodge.stop(c.dodge, now)
				rp.roll = nil
				c.model:SetAttribute("Rolling", nil)
				return
			end
		end
	end
	local d = roll.path.dir
	roll.root.CFrame = roll.root.CFrame.Rotation + target -- keeps facing: a roll can go backwards
	roll.root.AssemblyLinearVelocity = Vector3.new(d.x, 0, d.z)
		* (roll.path.distance * S / (roll.path.duration / 1000))
end

-- After the simulation step: apply movement speed (not written inside simulation callbacks).
function RaidPlayers.post()
	local now = time() * 1000
	for _, rp in byPlayer do
		moveRoll(rp, now)
		if rp.worn then
			rp.worn = nil
			if rp.state == "alive" then
				RaidPlayers.notify(rp.player, "Something you wear is worn out. The smith can repair it.")
				RaidPlayers.refresh(rp)
			end
		end
		local c = rp.combatant
		local hum = c and c.model:FindFirstChildOfClass("Humanoid")
		if hum and rp.speed and hum.WalkSpeed ~= rp.speed then
			hum.WalkSpeed = rp.speed
		end
	end
end

local loading: { [Player]: boolean } = {}
local gone: { [Player]: boolean } = {} -- left while their progress was loading

-- The player left, or the server closes. Leaving in the middle of a raid counts as dying there.
local function left(player: Player)
	local rp = byPlayer[player]
	byPlayer[player] = nil
	if rp == nil then
		gone[player] = loading[player]
		return
	end
	local saved = SaveService.close(rp.visit, function()
		while rp.settling do
			task.wait(0.05)
		end
		if rp.hub.profile.activeRaid ~= nil then
			-- "town": the raid had not begun for them yet
			if rp.state == "town" or rp.state == "closed" or SaveService.serverClosed() then
				giveBack(rp)
			else
				settle(rp, nil)
			end
		end
		return HubModel.save(rp.hub)
	end)
	if saved and rp.claims then
		SaveService.settled(rp.claims, rp.visit.userId)
	end
end

function RaidPlayers.start()
	AbilityService.notify = RaidPlayers.notify
	Combatants.onResolved = onResolved
	Players.CharacterAutoLoads = false
	-- Config.StartLevel lets a test in Studio begin with levels to spend.
	local function newHub(visit: Saves.Visit): HubModel.Hub
		if not visit.new then
			return HubModel.open(visit.profile, Db.stalls.hub)
		end
		local hub = Carry.new(visit.userId, Config.Class, Db.stalls.hub)
		if DEBUG and Config.StartLevel > 1 then
			local profile = table.clone(hub.profile)
			profile.classes = {}
			for id in hub.profile.classes do
				profile.classes[id] = { level = Config.StartLevel, xp = 0, learned = {} }
			end
			hub = HubModel.withProfile(hub, profile, Db.stalls.hub)
		end
		return hub
	end
	local function added(player: Player)
		Controls.build(player)
		loading[player] = true
		local visit = SaveService.open(player)
		loading[player] = nil
		local away = gone[player] or player.Parent == nil
		gone[player] = nil
		if visit == nil then
			return
		end
		local hub = newHub(visit)
		local rp: RaidPlayer = {
			player = player,
			inventory = Inventory.new(Db.items, Db.classes[hub.classId]),
			combatant = nil,
			state = "alive",
			place = if Config.StartInTown then "town" else "raid",
			party = nil,
			dungeon = if Config.StartInTown then nil else "mansion",
			corner = 1,
			hub = hub,
			visit = visit,
			gearStamina = 0,
			attackWasHeld = false,
			nextStep = 0,
			enteredAt = time(),
			kills = {},
		}
		byPlayer[player] = rp
		showTrophies(rp)
		if away then
			left(player) -- or their save would stay locked to this server
			return
		end
		local keys = Keybinds.decode(hub.profile.settings)
		if next(Keybinds.encode(keys)) then
			Controls.apply(player, keys)
			Net.get("Keybinds"):FireClient(player, Keybinds.encode(keys))
		end
		player.CharacterAdded:Connect(function(character)
			onCharacter(rp, character)
		end)
		if rp.place == "raid" then
			toEntrance(rp)
		end
		player:LoadCharacter()
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	Players.PlayerRemoving:Connect(left)
	SaveService.start(function()
		local out = {}
		for _, rp in byPlayer do
			table.insert(out, {
				visit = rp.visit,
				save = function()
					return save(rp)
				end,
			})
		end
		return out
	end, function(underPlayers)
		for player, rp in table.clone(byPlayer) do
			if underPlayers and rp.state == "alive" then
				rp.state = "closed" -- nobody extracts or dies any more
			end
			task.spawn(left, player)
		end
	end)

	-- Controls menu: the client sends its changed keys. Decode throws out anything odd, so what the
	-- server applies is always a valid map. It is saved with the profile's settings.
	local remote = Net.get("Keybinds")
	remote.OnServerEvent:Connect(function(player, sent)
		if type(sent) ~= "table" then
			return
		end
		local clean: { [string]: string } = {}
		local n = 0
		for k, v in sent do
			n += 1
			if n > 80 then
				return
			end
			if type(k) == "string" and type(v) == "string" and #k <= 50 and #v <= 30 then
				clean[k] = v
			end
		end
		local map = Keybinds.decode(clean)
		Controls.apply(player, map)
		local rp = byPlayer[player]
		if rp then
			local profile = table.clone(rp.hub.profile)
			profile.settings = Keybinds.save(profile.settings, map)
			rp.hub = table.clone(rp.hub)
			rp.hub.profile = profile
		end
		remote:FireClient(player, Keybinds.encode(map))
	end)
end

return RaidPlayers
