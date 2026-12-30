-- The client's screens with something on them, on a FakeRoblox device: a fight in the dungeon, and every window. Used by
-- tests/specs/TouchUi.spec and by tools/touch/shots, which draws them.
local FakeRoblox = require("./FakeRoblox")
local roblox = require("@lune/roblox")
local Color3, UDim2, Vector3 = roblox.Color3, roblox.UDim2, roblox.Vector3

local TouchScene = {}

TouchScene.DEVICES = {
	{ name = "small phone", w = 640, h = 360, touch = true, menu = 104 },
	{ name = "iPhone SE", w = 667, h = 375, touch = true, menu = 104 },
	{ name = "iPhone 14", w = 844, h = 390, notch = 47, touch = true, menu = 104 },
	{ name = "big phone", w = 932, h = 430, notch = 59, touch = true, menu = 150 },
	{ name = "small tablet", w = 1024, h = 768, touch = true, menu = 104 },
	{ name = "iPad Pro", w = 1366, h = 1024, touch = true, menu = 104 },
} :: { FakeRoblox.Device }
TouchScene.PC = { name = "PC", w = 1280, h = 720, touch = false, menu = 104 } :: FakeRoblox.Device

local UI = {
	"Keys",
	"Hud",
	"Darkness",
	"BossUi",
	"Hotbar",
	"AbilityBar",
	"PartyUi",
	"StallUi",
	"BuildUi",
	"FallenUi",
	"PerilFx",
	"ClassUi",
	"QuestUi",
	"TradeUi",
	"Coach",
	"EmoteUi",
}

-- Anything at all: every field is another one, and calling it does nothing.
local function nobody(): any
	local t = {}
	return setmetatable(t, {
		__index = function()
			return nobody()
		end,
		__call = function() end,
	})
end

local function character(world: any, at: Vector3): any
	local c = world.make("Model", "Tester", world.service("Workspace"))
	local root = world.make("Part", "HumanoidRootPart", c)
	root.Position = at
	local hum = world.make("Humanoid", "Humanoid", c)
	hum.MaxHealth, hum.Health, hum.MoveDirection = 120, 120, Vector3.new()
	world.player.Character = c
	return c
end

function TouchScene.new(device: FakeRoblox.Device): any
	local world = FakeRoblox.new(device)
	for _, name in { "Impact", "Moves", "Spells", "Camera" } do
		world.stub(name, nobody())
	end
	world.loaded[world.service("ReplicatedStorage").Shared.Audio] = nobody()
	local Db = world.shared("Data/Db")
	-- pictures of items need parts and joints
	world.stub("ItemIcon", {
		rarityColor = function(r)
			return Color3.fromHex(Db.rarities[r].color_hex)
		end,
		displayName = function(it)
			return Db.items.templates[it.templateId].name
		end,
		create = function(parent, it)
			local f = world.make("Frame", "Icon", parent)
			f.Size, f.Position = UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2)
			f.BackgroundColor3 = Color3.fromRGB(72, 64, 112)
			local s = world.make("UIStroke", "UIStroke", f)
			s.Color, s.Thickness = Color3.fromHex(Db.rarities[it.rarity].color_hex), 2
			return f
		end,
	})
	world.stub("PerilFx", {
		start = function()
			return
		end,
	})
	local player = world.player
	player:SetAttribute("Place", "town")
	character(world, Vector3.new())
	local ctx = world.make("InputContext", "Controls", player)
	for _, name in { "Attack", "Block", "Sprint", "Dodge" } do
		world.make("InputAction", name, ctx).State = false
	end
	-- Roblox's jump button, where its scripts put it
	if device.touch then
		local gui = world.make("ScreenGui", "TouchGui", player.PlayerGui)
		local frame = world.make("Frame", "TouchControlFrame", gui)
		frame.Size, frame.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		local jump = world.make("TextButton", "JumpButton", frame)
		local small = math.min(device.w, device.h) <= 500
		local size = if small then 70 else 120
		jump.Size, jump.Text = UDim2.fromOffset(size, size), "Jump"
		jump.Position = if small then UDim2.new(1, -95, 1, -90) else UDim2.new(1, -170, 1, -210)
		jump.BackgroundTransparency = 0.6
	end
	world.game:GetService("ReplicatedStorage")
	for _, name in UI do
		world.spawn(world.require(name).start)
	end
	world.spawn(world.require("TouchControls").start, {
		inventory = world.require("Hud").toggleBag,
		view = function()
			table.insert(world.fired, { "view" })
		end,
		emote = world.require("EmoteUi").toggle,
	})
	-- as Main.client does
	world.require("Hotbar").pressed = function(kind: string, index: number)
		if kind == "ability" then
			world.shared("Net").get("AbilityUse"):FireServer(index)
		else
			world.shared("Net").get("InventoryAction"):FireServer("usebelt", index)
		end
	end
	world.pass(1)
	return world
end

local function item(uid: string, templateId: string, rarity: number?, quantity: number?): any
	return { uid = uid, templateId = templateId, rarity = rarity or 1, quantity = quantity or 1 }
end

local LOOT = {
	{ "wpn_arming_sword", 3 },
	{ "arm_gambeson", 2 },
	{ "use_bandage", 1, 3 },
	{ "arm_leather_cap", 2 },
	{ "bag_satchel", 1 },
	{ "wpn_longsword", 4 },
	{ "off_heater_shield", 2 },
	{ "use_torch", 1 },
	{ "use_healing_draught", 1, 2 },
	{ "wpn_short_bow", 3 },
	{ "arm_robe", 1 },
	{ "wpn_dirk", 1 },
	{ "mat_linen", 1, 5 },
	{ "mat_iron", 1, 4 },
	{ "arm_mail_coif", 2 },
	{ "wpn_flanged_mace", 2 },
}

-- A saved player with a full stash and some gear on.
function TouchScene.hub(world: any, classId: string, level: number): any
	local Db, Profile, HubModel =
		world.shared("Data/Db"), world.shared("Core/Profile"), world.shared("Core/HubModel")
	local p = Profile.new(1, Db.stalls.hub.profile)
	p.gold, p.classId = 12480, classId
	for _, c in p.classes do
		c.level = level
	end
	for i, l in LOOT do
		local it: any = item("i" .. i, l[1] :: any, l[2] :: any, l[3] :: any)
		if string.match(it.templateId, "^wpn") or string.match(it.templateId, "^arm") then
			it.wear = 40
		end
		p.items[it.uid] = it
	end
	local fixed, _, why = Profile.repair(p, Db.stalls.hub.profile)
	assert(fixed, why)
	local hub = HubModel.open(fixed, Db.stalls.hub)
	for uid in fixed.items do
		hub = HubModel.equip(hub, uid, nil, Db.stalls.hub) or hub
	end
	return hub
end

-- In a fight, with everything on screen that can be there at once.
function TouchScene.raid(world: any, classId: string)
	local Db = world.shared("Data/Db")
	local c = character(world, Vector3.new())
	local first = Db.stalls.hub.progression.starters[classId]
	for i, id in first.abilities do
		c:SetAttribute("Ability" .. i, id)
	end
	local n = #first.abilities
	for id, a in Db.abilities.abilities do -- a player of a higher level has all four
		if a.class == classId and a.slot ~= "ultimate" and n < 4 and not table.find(first.abilities, id) then
			n += 1
			c:SetAttribute("Ability" .. n, id)
		end
	end
	c:SetAttribute("Ability5", first.ultimate)
	c:SetAttribute("UltCharge", 40)
	c:SetAttribute("AbilityReady1", world.now + 9)
	c:SetAttribute("Health", 83)
	c:SetAttribute("MaxStamina", 100)
	c:SetAttribute("Stamina", 70)
	c:SetAttribute("MaxPower", 100)
	c:SetAttribute("Power", 55)
	c:SetAttribute("Casting", first.abilities[1])
	world.player:SetAttribute("Place", "raid")
	local boss = world.make("Model", "Boss", world.service("Workspace"))
	boss:SetAttribute("Awake", true)
	boss:SetAttribute("Boss", "Countess Velmora")
	boss:SetAttribute("MaxHealth", 100)
	boss:SetAttribute("Health", 60)
	boss:SetAttribute("Monster", "en_troll_king")
	local bossRoot = world.make("Part", "HumanoidRootPart", boss)
	bossRoot.Position, bossRoot.Size = Vector3.new(0, 0, -20), Vector3.new(2, 2, 1)
	world.tags.Boss = { boss }
	local map = world.make("Folder", "Map", world.service("Workspace"))
	local floor = world.make("Folder", "Floor1", world.make("Folder", "Dungeon", map))
	floor:SetAttribute("DarkState", "waiting")
	floor:SetAttribute("DarkLeft", 272)
	world.say("InventoryChanged", TouchScene.snap(world, 7, 5))
	world.say("QuestTasks", {
		{ id = "a", goal = "Beat ghouls", have = 2, need = 6 },
		{ id = "b", goal = "Bring out candles", have = 1, need = 3 },
		{ id = "c", goal = "Escape by rope", have = 1, need = 1 },
		{ id = "d", goal = "Open chests", have = 3, need = 5 },
	})
	world.pass(0.1)
	world.say("BossFx", "cast", boss, "Earthbreaker", 1.3, "quake")
	world.say("Notice", "The Shrine of Vigour blesses you.")
	world.pass(0.5)
end

function TouchScene.prompt(world: any, action: string, object: string, hold: number, kind: string): any
	local part = world.make("Part", "Handle", world.service("Workspace"))
	local pp = world.make("ProximityPrompt", "Prompt")
	pp.ActionText, pp.ObjectText, pp.HoldDuration = action, object, hold
	pp.KeyboardKeyCode = if kind == "extract" then roblox.Enum.KeyCode.G else roblox.Enum.KeyCode.F
	pp.Parent = part
	world.service("ProximityPromptService").PromptShown:Fire(pp)
	return pp
end

function TouchScene.snap(world: any, w: number, h: number): any
	local Db = world.shared("Data/Db")
	local Inventory = world.shared("Core/Inventory")
	local bag = {}
	local grid = Inventory.grid.new(w, h)
	for i, l in LOOT do
		local t = Db.items.templates[l[1] :: any]
		local it = item("b" .. i, l[1] :: any, l[2] :: any, l[3] :: any)
		local done = false
		for y = 1, h - t.grid_h + 1 do
			for x = 1, w - t.grid_w + 1 do
				local free = true
				for _, o in bag do
					if x < o.x + o.w and o.x < x + t.grid_w and y < o.y + o.h and o.y < y + t.grid_h then
						free = false
					end
				end
				if free and not done then
					done = true
					it.x, it.y, it.w, it.h, it.rotated = x, y, t.grid_w, t.grid_h, false
					table.insert(bag, it)
				end
			end
		end
	end
	assert(grid)
	return {
		equipped = {
			head = item("e1", "arm_leather_cap", 2),
			chest = item("e2", "arm_gambeson", 3),
			primary = item("e3", "wpn_arming_sword", 4),
			offhand = item("e4", "off_heater_shield", 1),
		},
		bag = bag,
		belt = {
			item("u1", "use_bandage", 1, 3),
			item("u2", "use_healing_draught", 1, 2),
			item("u3", "use_stamina_draught"),
			item("u4", "use_antidote"),
			item("u5", "use_bandage", 1, 2),
		},
		keys = {},
		bagW = w,
		bagH = h,
		weightKg = 12.4,
		armor = 31,
		weaponDamage = 24,
		speed = 290,
	}
end

-- Where windows use their phone layout.
local function onPhone(world: any): boolean
	return world.device.touch and math.min(world.device.w, world.device.h) <= 500
end

-- Every window, by name. Each opens on a player in the village unless it belongs in the dungeon.
TouchScene.WINDOWS = {} :: { { name: string, open: (any) -> () } }
local function window(name: string, open: (any) -> ())
	table.insert(TouchScene.WINDOWS, { name = name, open = open })
end

local function town(world: any): (any, any, any, any)
	local hub = TouchScene.hub(world, "necromancer", 12)
	return world.shared("Core/TownModel"), hub, world.shared("Data/Db").stalls, hub.profile
end
local function button(world: any, text: string): any
	for _, v in world.visible() do
		if v.i.ClassName == "TextButton" and v.i.Text == text then
			return v.i
		end
	end
	error("no button " .. text)
end
TouchScene.button = button

local function merchant(id: string): (any) -> ()
	return function(world)
		local TownModel, hub, db = town(world)
		local state: any = { stall = "merchant", gold = hub.profile.gold, show = true, merchants = {} }
		state.view = TownModel.merchantView(TownModel.new(hub.profile), id, 5000 * 3600, {}, db)
		for _, m in db.merchant.merchants do
			table.insert(state.merchants, { id = m.id, title = m.title })
		end
		world.say("TownState", state)
	end
end

local function pickFirst(world: any)
	for _, v in world.visible() do
		if v.i.ClassName == "TextButton" and v.i.Text == "" and v.i.Parent.ClassName == "ScrollingFrame" then
			world.tap(v.i)
			return
		end
	end
	error("no row to pick")
end

window("market", merchant("provisioner"))
window("market, buying", function(world)
	merchant("provisioner")(world)
	pickFirst(world)
end)
window("market, selling", function(world)
	merchant("outfitter")(world)
	if onPhone(world) then
		world.tap(button(world, "Sell yours"))
	end
	pickFirst(world)
end)
window("smith", function(world)
	local TownModel, hub, db = town(world)
	local t = TownModel.new(hub.profile)
	world.say("TownState", {
		stall = "smith",
		gold = 12480,
		show = true,
		view = TownModel.smithView(t, {}, db),
		repairAll = TownModel.repairAllCost(t, db),
	})
	pickFirst(world)
end)
window("crafter", function(world)
	local TownModel, hub, db = town(world)
	world.say("TownState", {
		stall = "crafter",
		gold = 12480,
		show = true,
		view = TownModel.crafterView(TownModel.new(hub.profile), db),
	})
	pickFirst(world)
end)
local function stash(world: any)
	local _, hub, db = town(world)
	local v = world.shared("Core/HubModel").view(hub, db.hub)
	local belt = {}
	for i = 1, 5 do
		belt[i] = v.belt[i] or false
	end
	world.say("TownState", {
		stall = "stash",
		gold = 12480,
		show = true,
		view = {
			stash = v.stash,
			overflow = v.overflow,
			equipped = v.equipped,
			belt = belt,
			keys = v.keys,
			classes = v.classes,
			kit = false,
		},
	})
end
window("stash", stash)
window("stash, worn", function(world)
	stash(world)
	if onPhone(world) then
		world.tap(button(world, "Worn"))
	end
end)
local function build(world: any)
	local _, hub, db = town(world)
	world.say("TownState", {
		stall = "build",
		gold = 12480,
		show = true,
		view = world.shared("Core/HubModel").build(hub, db.hub),
	})
end
local function tab(world: any, name: string)
	for _, v in world.visible() do
		if
			v.i.ClassName == "TextButton"
			and string.sub(v.i.Text, 1, #name) == name
			and v.gui.Name ~= "LewterTouch"
		then
			world.tap(v.i)
			return
		end
	end
	error("no tab " .. name)
end
window("abilities", function(world)
	build(world)
	tab(world, "Abilities")
end)
window("talents", function(world)
	build(world)
	tab(world, "Talents")
end)
window("class book", function(world)
	local _, hub, db = town(world)
	local how, earned = {}, {}
	for _, row in world.shared("Data/Db").unlocks do
		how[row.class], earned[row.class] = row.how, row.class == "warrior"
	end
	world.say("TownState", {
		stall = "classes",
		gold = 0,
		show = true,
		view = {
			classes = world.shared("Core/HubModel").view(hub, db.hub).classes,
			how = how,
			earned = earned,
			all = true,
		},
	})
end)
local function quests(world: any)
	local _, hub, db = town(world)
	local QuestModel = world.shared("Core/QuestModel")
	local p = QuestModel.refresh(hub.profile, 5000 * 86400, 3, db)
	world.say("TownState", {
		stall = "quests",
		gold = 0,
		show = true,
		view = QuestModel.view(p, 5000 * 86400, db),
	})
end
window("quests", quests)
window("daily quests", function(world)
	quests(world)
	if onPhone(world) then
		world.tap(button(world, "Daily quests"))
	end
end)
window("party", function(world)
	world.say("PartyState", {
		mine = { id = "1", leader = 1, members = { 1, 2 }, open = false },
		leading = true,
		max = 4,
		invites = {},
		board = {},
		check = "none",
		checkLeft = 0,
		ready = {},
		names = { ["1"] = "Tester", ["2"] = "Brambleknight", ["3"] = "Moss" },
		people = { 3 },
		open = true,
	})
end)
window("question", function(world)
	world.say("PartyState", {
		leading = false,
		max = 4,
		invites = { { id = "9", leader = 2, members = { 2 }, open = true } },
		board = {},
		check = "none",
		checkLeft = 0,
		ready = {},
		names = { ["1"] = "Tester", ["2"] = "Brambleknight" },
		people = {},
	})
end)
window("trade", function(world)
	local _, hub, db = town(world)
	local rows = {}
	for _, it in world.shared("Core/HubModel").view(hub, db.hub).stash.items do
		table.insert(rows, {
			uid = it.uid,
			templateId = it.templateId,
			rarity = it.rarity,
			quantity = it.quantity,
			have = it.quantity,
			name = it.name,
			color = it.color,
			stats = "Level 2",
			tooltip = it.name,
		})
	end
	world.say("TradeState", "table", {
		with = "Brambleknight",
		purse = 12480,
		stash = rows,
		give = { rows[1], rows[2], rows[3] },
		get = { rows[4] },
		giveGold = 100,
		getGold = 0,
		ready = false,
		theyReady = true,
		rev = 1,
		wait = 0,
		busy = false,
	})
end)
window("bag", function(world)
	TouchScene.raid(world, "cleric")
	world.require("Hud").toggleBag()
end)
window("biggest bag", function(world)
	TouchScene.raid(world, "cleric")
	world.say("InventoryChanged", TouchScene.snap(world, 10, 6))
	world.require("Hud").toggleBag()
end)
window("chest", function(world)
	TouchScene.raid(world, "cleric")
	local snap = TouchScene.snap(world, 7, 5)
	world.say("LootOpened", "box", "Iron Chest", snap.bag, nil)
end)
window("controls", function(world)
	world.require("Hud").openControls()
end)
window("beginner", function(world)
	world.player:SetAttribute("Lessons", 1)
	TouchScene.raid(world, "cleric")
end)
window("emotes", function(world)
	world.require("EmoteUi").toggle()
end)
window("fallen", function(world)
	TouchScene.raid(world, "cleric")
	world.player:SetAttribute("Fallen", true)
end)

return TouchScene
