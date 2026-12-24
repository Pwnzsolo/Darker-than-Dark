--!strict
-- Player lifecycle in the raid: starting kit, inventory, fighter, input, movement speed, death.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Core.Combat)
local Inventory = require(Shared.Core.Inventory)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Controls = require(Shared.Controls)
local Net = require(Shared.Net)
local Combatants = require(script.Parent.Combatants)
local Noise = require(script.Parent.Noise)
local WornGear = require(script.Parent.WornGear)
local Hollowed = require(Shared.Core.Hollowed)
local TownSquare = require(script.Parent.Parent.TownSquare)

export type RaidPlayer = {
	player: Player,
	inventory: Inventory.Inventory,
	combatant: Combatants.Combatant?,
	state: "alive" | "dead" | "extracted" | "town",
	place: "town" | "raid", -- where the next character spawns
	stash: { Inventory.Item }, -- what this player extracted this session (saving needs publishing)
	attackWasHeld: boolean,
	nextStep: number,
	speed: number?,
}

local RaidPlayers = {}
local DEBUG = game:GetService("RunService"):IsStudio()
local byPlayer: { [Player]: RaidPlayer } = {}
local invChanged = Net.get("InventoryChanged")
local notice = Net.get("Notice")

-- Hooks set by other services (avoids require cycles).
RaidPlayers.onDeath = nil :: ((RaidPlayer, Model) -> ())?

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

local function snapshot(inv: Inventory.Inventory)
	local equipped = {}
	for slot, it in inv.equipped do
		equipped[slot] =
			{ uid = it.uid, templateId = it.templateId, rarity = it.rarity, quantity = it.quantity }
	end
	local bag = {}
	for uid, p in inv.bag.placed do
		local it = p.item
		table.insert(bag, {
			uid = uid,
			templateId = it.templateId,
			rarity = it.rarity,
			quantity = it.quantity,
			x = p.x,
			y = p.y,
			w = p.w,
			h = p.h,
			rotated = p.rotated,
		})
	end
	local s = Inventory.stats(inv)
	return {
		equipped = equipped,
		bag = bag,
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
	local hasTorch = false
	for slot, it in rp.inventory.equipped do
		if
			slot:sub(1, 7) == "utility" and (it.templateId == "use_torch" or it.templateId == "use_lantern")
		then
			hasTorch = true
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
		l.Brightness = 1.4
		l.Shadows = false -- a hand-held light would cast the carrier's own body over everything
		l.Parent = hand
	elseif not hasTorch and light then
		light:Destroy()
	end
	character:SetAttribute("TorchLit", hasTorch)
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
		c.model:SetAttribute("BaseSpeed", s.speed / 100 * Config.StudsPerMetre)
		c.model:SetAttribute("CarryKg", s.weightKg)
		c.model:SetAttribute("ArmorNoise", s.noise)
		c.model:SetAttribute("WeaponTemplate", if w then w.templateId else nil)
		updateTorch(rp, c.model)
		WornGear.apply(c.model, rp.inventory.equipped)
	end
	invChanged:FireClient(rp.player, snapshot(rp.inventory))
end

local function giveKit(inv: Inventory.Inventory)
	for _, k: any in Config.Kit do
		local item =
			{ uid = RaidPlayers.newUid(), templateId = k.template, rarity = 1, quantity = k.quantity or 1 }
		if k.bag then
			Inventory.addToBag(inv, item)
		else
			local ok, err = Inventory.equip(inv, item, k.slot)
			if not ok then
				warn("[Lewter] kit item", k.template, "not equipped:", err)
			end
		end
	end
end

-- Back to the Town Square after a raid ends (extracted or dead).
local function sendToTown(rp: RaidPlayer, delay: number)
	rp.place = "town"
	task.delay(delay, function()
		if rp.player.Parent then
			rp.player:LoadCharacter()
		end
	end)
end

-- A character in town: no fighting, no kit; it stands by the fountain.
local function inTown(rp: RaidPlayer, character: Model)
	rp.state = "town"
	rp.combatant = nil
	rp.player:SetAttribute("Place", "town") -- the client switches to daylight (client/Ambience)
	rp.inventory = Inventory.new(Db.items, Db.classes[Config.Class])
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if root then
		character:PivotTo(TownSquare.arrival())
	end
	RaidPlayers.refresh(rp)
end

-- The raid gate: the next character starts in the dungeon with a fresh kit.
function RaidPlayers.enterRaid(player: Player)
	local rp = byPlayer[player]
	if rp and rp.state == "town" then
		rp.place = "raid"
		player:LoadCharacter()
	end
end

local STALL_SOON = {
	merchant = "The merchant opens soon: buying and selling loot.",
	crafter = "The crafter opens soon: bags, potions and belt items.",
	smith = "The smith opens soon: repairs and upgrades.",
	party = "The party board opens soon: form a party of up to 4.",
}

-- A Town Square stall. Only the stash has anything yet, and only for this session.
function RaidPlayers.stall(player: Player, id: string)
	local rp = byPlayer[player]
	if not rp then
		return
	end
	if id == "stash" then
		local value = 0
		for _, it in rp.stash do
			local t = Db.items.templates[it.templateId]
			local r = Db.rarities[it.rarity]
			value += (t and t.base_value or 0) * it.quantity * (if r then r.value_mult else 1)
		end
		RaidPlayers.notify(
			player,
			string.format(
				"Your stash holds %d items worth %d gold (kept until you leave).",
				#rp.stash,
				math.floor(value)
			)
		)
	else
		RaidPlayers.notify(player, STALL_SOON[id] or "Opens soon.")
	end
end

local function onCharacter(rp: RaidPlayer, character: Model)
	if rp.place == "town" then
		inTown(rp, character)
		return
	end
	local class = Db.classes[Config.Class]
	character:SetAttribute("ArrivedAt", time())
	rp.player:SetAttribute("Place", "raid") -- monsters give a fresh arrival a moment (MonsterService)
	rp.inventory = Inventory.new(Db.items, class)
	giveKit(rp.inventory)
	rp.state = "alive"
	local now = time() * 1000
	local c: Combatants.Combatant = {
		model = character,
		fighter = Combat.newFighter(class, { team = tostring(rp.player.UserId), now = now }),
		weaponFamily = "sword",
		weaponDamage = 0,
		reachStuds = 6,
		player = rp.player,
		attackHeldSince = nil,
		wantBlock = false,
		swingDir = "left",
		checkedWall = false,
		onDeath = function(_self, _by)
			rp.state = "dead"
			if RaidPlayers.onDeath then
				RaidPlayers.onDeath(rp, character)
			end
			RaidPlayers.notify(rp.player, "You died. Everything you carried stays on your body.")
			sendToTown(rp, Config.RespawnDelayS)
		end,
	}
	rp.combatant = c
	character:WaitForChild("HumanoidRootPart", 10)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		-- Death is decided by Combat, never by Roblox's default health handling.
		hum.BreakJointsOnDeath = false
		hum.RequiresNeck = false
	end
	Combatants.add(c)
	RaidPlayers.refresh(rp)
end

-- End this character's raid without dying (extraction).
function RaidPlayers.extract(rp: RaidPlayer): { Inventory.Item }
	local items = Inventory.allItems(rp.inventory)
	rp.state = "extracted"
	local c = rp.combatant
	rp.combatant = nil
	if c then
		Combatants.remove(c.model)
		c.model:Destroy()
	end
	for _, it in items do
		table.insert(rp.stash, it)
	end
	sendToTown(rp, 1.5)
	return items
end

-- Per-step input and movement for every living player. `now` in ms, `dt` in seconds.
function RaidPlayers.step(now: number, dt: number)
	local p = Db.combat.p
	for player, rp in byPlayer do
		local c = rp.combatant
		if c and rp.state == "alive" and not c.fighter.dead then
			local attack = Controls.held(player, "Attack")
			if attack and not rp.attackWasHeld then
				if DEBUG then
					print("[Lewter] attack pressed by", player.Name)
				end
				Combatants.pressAttack(c, now)
			elseif not attack and rp.attackWasHeld then
				Combatants.releaseAttack(c, now)
			end
			rp.attackWasHeld = attack
			Combatants.setBlock(c, Controls.held(player, "Block"), now)

			local hum = c.model:FindFirstChildOfClass("Humanoid")
			if hum then
				local base = (c.model:GetAttribute("BaseSpeed") :: number?) or 10
				local f = c.fighter
				local moving = hum.MoveDirection.Magnitude > 0.1
				local sprint = Controls.held(player, "Sprint")
					and moving
					and f.stamina > 0
					and f.phase == "idle"
				if sprint then
					Combat.spendStamina(f, Db.combat, p.sprint_stamina_per_s * dt, now)
				end
				local mult = if sprint
					then p.sprint_speed_mult
					elseif f.blocking or f.phase ~= "idle" then 0.6
					else 1
				-- a Lampwraith's chilling touch slows for a moment
				local chill = (c.model:GetAttribute("ChillUntil") :: number?) or 0
				if chill > os.clock() then
					mult *= 1 - ((c.model:GetAttribute("ChillPct") :: number?) or 0) / 100
				end
				rp.speed = base * mult
				-- footsteps: monsters (and later players' audio) hear you move
				local root = c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
				if moving and root and now >= rp.nextStep then
					rp.nextStep = now + (if sprint then 300 else 450)
					local radius = Hollowed.footstepRadius(
						Db.ai,
						(c.model:GetAttribute("ArmorNoise") :: number?) or 0,
						sprint
					)
					Noise.emit(root.Position, radius, c.model)
				end
			end
		end
	end
end

-- After the simulation step: apply movement speed (not written inside simulation callbacks).
function RaidPlayers.post()
	for _, rp in byPlayer do
		local c = rp.combatant
		local hum = c and c.model:FindFirstChildOfClass("Humanoid")
		if hum and rp.speed and hum.WalkSpeed ~= rp.speed then
			hum.WalkSpeed = rp.speed
		end
	end
end

function RaidPlayers.start()
	Players.CharacterAutoLoads = false
	local function added(player: Player)
		Controls.build(player)
		local rp: RaidPlayer = {
			player = player,
			inventory = Inventory.new(Db.items, Db.classes[Config.Class]),
			combatant = nil,
			state = "alive",
			place = if Config.StartInTown then "town" else "raid",
			stash = {},
			attackWasHeld = false,
			nextStep = 0,
		}
		byPlayer[player] = rp
		player.CharacterAdded:Connect(function(character)
			onCharacter(rp, character)
		end)
		player:LoadCharacter()
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		byPlayer[player] = nil
	end)
end

return RaidPlayers
