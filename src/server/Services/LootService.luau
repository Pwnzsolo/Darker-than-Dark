--!strict
-- Chests and bodies. Contents are rolled on the server the first time someone opens a chest, kept in
-- server memory, and shown only to players who open it. Clients ask to take an item by uid; the server
-- checks range, life and space before moving it.
--
-- Map setup: tag a Part or Model "LootContainer" and give it attributes
--   LootTable (e.g. "lt_container_small"), SourceTier (e.g. "container_small"), Layer (number, optional).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Affixes = require(Shared.Core.Affixes)
local Dungeons = require(Shared.Core.Dungeons)
local Inventory = require(Shared.Core.Inventory)
local Loot = require(Shared.Core.Loot)
local RateLimit = require(Shared.Core.RateLimit)
local Rng = require(Shared.Core.Rng)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local ItemModels = require(Shared.ItemModels)
local RaidPlayers = require(script.Parent.RaidPlayers)

type Box = {
	id: string,
	title: string,
	anchor: BasePart,
	container: Inventory.Container?,
	tableId: string?,
	tier: string?,
	layer: number,
	viewers: { [Player]: boolean },
}

local LEFT = "RaidLeftover" -- tag on what lies outside the map folder
local LootService = {}
LootService.BODY = "Body" -- the tag on every body that nobody has raised yet
-- Set by ChestService: someone searches the chest this part belongs to. False if it doesn't open just now (a trap goes
-- off first, or it was never a chest).
LootService.onSearch = nil :: ((BasePart, Player) -> boolean)?
local boxes: { [string]: Box } = {}
local rng = Rng.new(math.floor(os.clock() * 1e6) % 2 ^ 31)
local opened = Net.get("LootOpened")
local closed = Net.get("LootClosed")
local take = Net.get("LootTake")
local mayTake = RateLimit.new(10)

local function anchorOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function view(c: Inventory.Container)
	local out = {}
	for _, it in c.items do
		table.insert(out, RaidPlayers.itemView(it))
	end
	return out
end

local function show(box: Box, player: Player)
	box.viewers[player] = true
	opened:FireClient(
		player,
		box.id,
		box.title,
		view(box.container :: Inventory.Container),
		box.anchor.Position
	)
end

-- Roll a loot table into new items, with affixes for the better gear.
local function rollItems(tableId: string, tier: string, layer: number): { any }
	local items: { any } = {}
	for _, d in Loot.stacks(Db.loot, Loot.roll(Db.loot, rng, tableId, tier, layer)) do
		table.insert(items, {
			uid = RaidPlayers.newUid(),
			templateId = d.templateId,
			rarity = d.rarity,
			quantity = d.quantity,
			affixes = Affixes.roll(rng, Db.items.templates[d.templateId], d.rarity, Db.affixes),
		})
	end
	return items
end

local function contents(box: Box): Inventory.Container
	if box.container == nil then
		box.container = {
			items = if box.tableId
				then rollItems(box.tableId, box.tier or "container_small", box.layer)
				else {},
		}
	end
	return box.container :: Inventory.Container
end

local function inRange(player: Player, box: Box): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - box.anchor.Position).Magnitude <= Config.LootRange
end

-- Floor height under a point (ignoring characters and loose parts), for placing piles and bodies.
local floorRay = RaycastParams.new()
floorRay.FilterType = Enum.RaycastFilterType.Exclude
local function floorAt(position: Vector3): number
	local ignore = {}
	for _, inst in workspace:GetChildren() do
		if inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, inst)
		end
	end
	floorRay.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -20, 0), floorRay)
	return if hit then hit.Position.Y else position.Y - 3
end

local function boxOf(anchor: BasePart): Box?
	for _, box in boxes do
		if box.anchor == anchor then
			return box
		end
	end
	return nil
end

-- Show what is inside to a living player beside it.
function LootService.open(anchor: BasePart, player: Player)
	local box = boxOf(anchor)
	local rp = RaidPlayers.get(player)
	if box and rp and rp.state == "alive" and inRange(player, box) then
		contents(box)
		show(box, player)
		if box.tableId and box.tier then -- a chest, not a body
			-- a boss's hoard counts as a large chest
			local what = if box.tier == "sealed_cache"
				then "chest_large"
				else (string.gsub(box.tier, "^container_", "chest_"))
			RaidPlayers.lesson(rp, "chest")
			RaidPlayers.quest(rp, { kind = "open", id = box.id, what = what })
		end
	end
end

-- The chest this part belongs to, for ChestService: its loot is rolled as if it lay `more` floors deeper.
function LootService.enrich(anchor: BasePart, more: number)
	local box = boxOf(anchor)
	if box and box.container == nil then
		box.layer += more
	end
end

local function register(anchor: BasePart, title: string, prompt: string, container: Inventory.Container?): Box
	local id = RaidPlayers.newUid()
	local box: Box = {
		id = id,
		title = title,
		anchor = anchor,
		container = container,
		tableId = nil,
		tier = nil,
		layer = 1,
		viewers = {},
	}
	boxes[id] = box
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = prompt
	pp.KeyboardKeyCode = Enum.KeyCode.F -- E is an ability key (Q E R Z X)
	pp.ObjectText = title
	pp.HoldDuration = 0.6
	pp.MaxActivationDistance = Config.LootRange - 2
	pp.RequiresLineOfSight = false
	pp.Parent = anchor
	pp.Triggered:Connect(function(player)
		local owner = anchor.Parent
		if owner and owner:GetAttribute("Sealed") then
			RaidPlayers.notify(player, "Sealed. It opens when its owner falls.") -- a boss's hoard (BossService)
			return
		end
		if container == nil and LootService.onSearch and not LootService.onSearch(anchor, player) then
			return
		end
		LootService.open(anchor, player)
	end)
	anchor.Destroying:Connect(function()
		boxes[id] = nil
	end)
	return box
end

local function addChest(inst: Instance)
	local anchor = anchorOf(inst)
	if not anchor then
		return
	end
	local box = register(anchor, (inst:GetAttribute("Title") :: string?) or "Chest", "Search", nil)
	box.tableId = (inst:GetAttribute("LootTable") :: string?) or "lt_container_small"
	box.tier = (inst:GetAttribute("SourceTier") :: string?) or "container_small"
	box.layer = (inst:GetAttribute("Layer") :: any) or 1
end

-- Roll a loot table into a fresh container (monster drops).
function LootService.rollContainer(tableId: string, tier: string, layer: number?): Inventory.Container
	return { items = rollItems(tableId, tier, layer or 1) }
end

-- Items dropped on the floor: a small sack anyone can pick through.
function LootService.dropPile(position: Vector3, container: Inventory.Container)
	local part = Instance.new("Part")
	part.Name = "DroppedItems"
	part.Size = Vector3.new(1.4, 1, 1.4)
	part.Color = Color3.fromRGB(110, 80, 50)
	part.Material = Enum.Material.Fabric
	part.Anchored = true
	part.CanCollide = false
	part.CFrame = CFrame.new(position.X, floorAt(position) + part.Size.Y / 2, position.Z)
	CollectionService:AddTag(part, LEFT)
	part.Parent = workspace
	register(part, "Dropped items", "Pick up", container)
end

-- A lifeless copy of a character, lying on its back: keeps the look, drops everything that acts.
local function corpseOf(source: Model?, floorY: number, position: Vector3): Model?
	if not source then
		return nil
	end
	local wasArchivable = source.Archivable
	source.Archivable = true
	local ok, copy = pcall(function()
		return source:Clone()
	end)
	source.Archivable = wasArchivable
	if not ok or not copy then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if
			d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("ModuleScript")
			or d:IsA("Sound")
			or d:IsA("ProximityPrompt")
			or d:IsA("Light")
			or d:IsA("Trail")
			or d:IsA("Highlight")
		then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	-- Keep the Humanoid (Roblox only draws classic clothing on models that have one) but make it inert.
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum and source:GetAttribute("Monster") then
		hum:Destroy() -- monsters wear no clothing
	elseif hum then
		hum.EvaluateStateMachine = false
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath = false
	end
	local root = copy:FindFirstChild("HumanoidRootPart")
	if root then
		root:Destroy()
	end
	copy.Name = "Corpse"
	for _, tag in { "Monster" } do
		copy:SetAttribute(tag, nil)
	end
	local _, size = copy:GetBoundingBox()
	local yaw = math.random() * math.pi * 2
	copy:PivotTo(
		CFrame.new(position.X, floorY + 0.6, position.Z)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(math.rad(90), 0, 0)
			* CFrame.new(0, -size.Y * 0.05, 0)
	)
	-- the weapon was a client-side visual; lay a copy of it beside the body's hand
	local weaponId = source:GetAttribute("WeaponTemplate") :: string?
	local t = weaponId and Db.items.templates[weaponId]
	local hand = copy:FindFirstChild("RightHand") or copy:FindFirstChild("Right Arm")
	if t and hand and hand:IsA("BasePart") then
		local weapon = ItemModels.build(t)
		-- lay it flat on the floor beside the hand, pointing from head to feet
		local flat = Vector3.new(1, 0, 1)
		local head = copy:FindFirstChild("Head") :: BasePart?
		local lf = copy:FindFirstChild("LeftFoot") or copy:FindFirstChild("Left Leg")
		local rf = copy:FindFirstChild("RightFoot") or copy:FindFirstChild("Right Leg")
		local torso = copy:FindFirstChild("LowerTorso") or copy:FindFirstChild("Torso")
		local dir = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		if head and lf and rf and lf:IsA("BasePart") and rf:IsA("BasePart") then
			local d = (((lf.Position + rf.Position) / 2 - head.Position) * flat)
			if d.Magnitude > 0.1 then
				dir = d.Unit
			end
		end
		local side = dir:Cross(Vector3.yAxis)
		if torso and torso:IsA("BasePart") then
			local s2 = (hand.Position - torso.Position) * flat
			s2 -= dir * s2:Dot(dir)
			if s2.Magnitude > 0.1 then
				side = s2.Unit
			end
		end
		local pos = Vector3.new(hand.Position.X, floorY + 0.1, hand.Position.Z) + side * 0.7
		weapon:PivotTo(CFrame.fromMatrix(pos, dir:Cross(Vector3.yAxis), dir))
		weapon.Parent = copy
	end
	-- a dropped torch keeps guttering beside the body for a while
	local leftHand = copy:FindFirstChild("LeftHand") or copy:FindFirstChild("Left Arm")
	if source:GetAttribute("TorchLit") and leftHand and leftHand:IsA("BasePart") then
		local ember = Instance.new("PointLight")
		ember.Color = Color3.fromRGB(255, 140, 70)
		ember.Range = 12
		ember.Brightness = 0.8
		ember.Parent = leftHand
		CollectionService:AddTag(ember, "Flicker")
		task.delay(90, function()
			ember:Destroy()
		end)
	end
	copy.Parent = workspace
	-- a Humanoid makes its torso solid again as it enters the world, and bodies must not block the way
	task.delay(0.2, function()
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
			end
		end
	end)
	return copy
end

-- A dead character leaves a body holding everything they carried. With a source model the body
-- looks like the character; otherwise a plain shroud.
function LootService.dropBody(name: string, position: Vector3, container: Inventory.Container, source: Model?)
	local floorY = floorAt(position)
	local corpse = corpseOf(source, floorY, position)
	local part = Instance.new("Part")
	part.Name = "Body"
	part.Size = Vector3.new(2, 0.6, 5)
	part.Color = Color3.fromRGB(40, 34, 30)
	part.Material = Enum.Material.Fabric
	part.Anchored = true
	part.CanCollide = false
	part.CFrame = CFrame.new(position.X, floorY + part.Size.Y / 2, position.Z)
	CollectionService:AddTag(corpse or part, LEFT)
	CollectionService:AddTag(part, LootService.BODY)
	if corpse then
		part.Transparency = 1 -- invisible holder for the loot prompt; the corpse is the visual
		part.Parent = corpse
	else
		part.Parent = workspace
	end
	register(part, name, "Loot", container)
end

-- A Necromancer has used this body (ServantService): it is gone, and what it carried lies there in its shroud.
function LootService.useBody(part: BasePart)
	CollectionService:RemoveTag(part, LootService.BODY)
	local corpse = part.Parent
	if corpse and corpse:IsA("Model") then
		for _, d in corpse:GetChildren() do
			if d ~= part then
				d:Destroy()
			end
		end
	end
	-- a heap of cloth, not a slab
	part.Size = Vector3.new(2.4, 0.9, 3.6)
	part.Color = Color3.fromRGB(116, 103, 86)
	local heap = Instance.new("SpecialMesh")
	heap.MeshType = Enum.MeshType.Sphere
	heap.Parent = part
	part.Transparency = 0
end

-- Before a dungeon is built anew: the bodies and dropped things on its floors go (chests go with the map).
function LootService.reset(dungeon: Dungeons.Dungeon)
	for _, inst in CollectionService:GetTagged(LEFT) do
		local at = if inst:IsA("PVInstance") then inst:GetPivot().Position else nil
		if at and Dungeons.has(dungeon, Dungeons.floorAt(at.X, Config.FloorApart)) then
			inst:Destroy()
		end
	end
end

function LootService.start()
	for _, inst in CollectionService:GetTagged("LootContainer") do
		addChest(inst)
	end
	CollectionService:GetInstanceAddedSignal("LootContainer"):Connect(addChest)

	RaidPlayers.onDeath = function(rp: any, character: Model)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local body = Inventory.toBody(rp.inventory)
		LootService.dropBody(
			rp.player.DisplayName,
			if root then root.Position else Vector3.zero,
			body,
			character
		)
		-- the corpse copy replaces the real character until respawn
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.Transparency = 1
			end
		end
		character:SetAttribute("Hidden", true)
		RaidPlayers.refresh(rp)
	end

	take.OnServerEvent:Connect(function(player, boxId, uid)
		if typeof(boxId) ~= "string" or typeof(uid) ~= "string" then
			return
		end
		if not mayTake(player, os.clock()) then
			return
		end
		local box = boxes[boxId]
		local rp = RaidPlayers.get(player)
		if not box or not rp or rp.state ~= "alive" or not box.container then
			return
		end
		if not inRange(player, box) then
			box.viewers[player] = nil
			closed:FireClient(player, box.id)
			return
		end
		if Inventory.lootFrom(rp.inventory, box.container, uid) then
			RaidPlayers.refresh(rp)
		else
			RaidPlayers.notify(player, "No room in your bag.")
		end
		-- everyone looking at this box sees the new contents
		for viewer in box.viewers do
			if viewer.Parent and inRange(viewer, box) then
				show(box, viewer)
			else
				box.viewers[viewer] = nil
			end
		end
	end)
end

return LootService
