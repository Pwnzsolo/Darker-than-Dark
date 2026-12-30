--!strict
-- Prototype HUD: health and stamina, notices, hit feedback, the loot window and the bag view.
-- Greybox UI built in code; the art pass comes in R4.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local StarterGui = game:GetService("StarterGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Net = require(Shared.Net)
local Db = require(Shared.Data.Db)

local ItemIcon = require(script.Parent.ItemIcon)
local InventoryUi = require(script.Parent.InventoryUi)
local Tooltip = require(script.Parent.Tooltip)
local Hotbar = require(script.Parent.Hotbar)
local Keys = require(script.Parent.Keys)
local ControlsUi = require(script.Parent.ControlsUi)
local Screen = require(script.Parent.Screen)
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local Hud = {}
-- Windows of other modules (PartyUi): while one shows, the pointer is free and the sword stays put. Whoever shows or
-- hides one calls Hud.windowsChanged().
Hud.windows = {} :: { GuiObject }
Hud.windowsChanged = function() end
Hud.openStash = function() end -- set by StallUi: in the village the bag key opens the stash
Hud.openControls = function() end

local Style = require(script.Parent:WaitForChild("Style"))
local FONT = Style.FONT
local INK = Style.INK
local PANEL = Style.PANEL

local NOTICE_Y = 136 -- below the boss's name, bar and advice (client/BossUi)

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = INK
	l.TextScaled = true
	l.TextStrokeTransparency = 0.6 -- readable over the daylit village too
	l.Text = text
	l.Size = size
	l.Position = pos
	l.Parent = parent
	return l
end

local function bar(parent: Instance, height: number, color: Color3): Frame
	local back = Instance.new("Frame")
	back.Size = UDim2.fromOffset(260, height)
	back.BackgroundColor3 = Style.WELL
	back.BackgroundTransparency = 0.15
	back.BorderSizePixel = 0
	back.Parent = parent
	Style.round(back, height // 2)
	Style.outline(back, Style.PANEL, 2)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	Style.round(fill, height // 2)
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 200, 215))
	shine.Rotation = 90
	shine.Parent = fill
	return fill
end

local POWER: { [string]: { name: string, color: Color3 } } = {
	mage = { name = "Resonance", color = Color3.fromRGB(96, 150, 255) },
	rogue = { name = "Focus", color = Color3.fromRGB(170, 116, 245) },
	cleric = { name = "Devotion", color = Color3.fromRGB(240, 186, 70) },
	necromancer = { name = "Essence", color = Color3.fromRGB(76, 190, 104) },
	paladin = { name = "Conviction", color = Color3.fromRGB(246, 206, 96) },
	shadow_knight = { name = "Malice", color = Color3.fromRGB(190, 44, 72) },
}

local function rarityColor(r: number): Color3
	local row = Db.rarities[r]
	return if row then Color3.fromHex(row.color_hex) else INK
end

local function itemText(it: any): string
	local t = Db.items.templates[it.templateId]
	local name = if t then t.name else it.templateId
	local r = Db.rarities[it.rarity]
	local prefix = if r and it.rarity ~= 1 then r.name .. " " else ""
	return prefix .. name .. (if it.quantity > 1 then "  ×" .. it.quantity else "")
end

local function panel(gui: ScreenGui, title: string, pos: UDim2, onClose: () -> ()): (Frame, ScrollingFrame)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(320, 360)
	f.AnchorPoint = Vector2.new(1, 0.5)
	f.Position = pos
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = 0.04
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = gui
	Style.round(f, 16)
	Style.outline(f)
	local heading = label(f, title, UDim2.new(1, -64, 0, 26), UDim2.fromOffset(14, 9))
	heading.Name = "Title"
	heading.Font = Style.TITLE_FONT
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextStrokeTransparency = 1
	local close = Instance.new("TextButton")
	Screen.watch(function()
		local side = Screen.closeSize(28)
		close.Size = UDim2.fromOffset(side, side)
		close.Position = UDim2.new(1, -side - (if side > 28 then 4 else 10), 0, if side > 28 then 3 else 8)
	end)
	Style.round(close, 8)
	close.BackgroundColor3 = Style.CLOSE
	close.BorderSizePixel = 0
	close.Font = FONT
	close.TextColor3 = INK
	close.TextSize = 18
	close.Text = "X"
	close.Parent = f
	close.Activated:Connect(function()
		onClose()
	end)
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -20, 1, -58)
	list.Position = UDim2.fromOffset(12, 46)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.Parent = list
	return f, list
end

local function clear(list: Instance)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function row(list: Instance, it: any, onClick: (() -> ())?)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 48)
	b.BackgroundColor3 = Style.SLOT
	b.BorderSizePixel = 0
	b.Font = FONT
	b.TextSize = 16
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextColor3 = rarityColor(it.rarity)
	b.Text = itemText(it)
	Style.round(b)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 56)
	pad.Parent = b
	b.AutoButtonColor = onClick ~= nil
	b.Parent = list
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(46, 46)
	holder.Position = UDim2.fromOffset(-55, 1) -- sits in the row's left padding
	holder.Parent = b
	ItemIcon.create(holder, it)
	Tooltip.attach(b, function()
		return InventoryUi.describe(it, "Click to take")
	end, rarityColor(it.rarity))
	if onClick then
		Tooltip.tap(b, onClick)
	end
end

function Hud.start()
	-- Our HUD replaces Roblox's player list (it eats Tab), health bar and backpack. Chat stays.
	for _, t in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack } do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(t, false)
		end)
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	local health = bar(gui, 22, Style.HEALTH)
	local healthText = label(health.Parent :: Frame, "", UDim2.new(1, 0, 1, -6), UDim2.fromOffset(0, 3))
	local stamina = bar(gui, 14, Style.STAMINA)
	-- Focus, Resonance or Devotion, for the classes that have it
	local power = bar(gui, 14, Style.ACCENT)
	local powerText = label(power.Parent :: Frame, "", UDim2.fromScale(1, 1), UDim2.new())
	powerText.TextSize = 12
	local powerFrame = power.Parent :: Frame
	powerFrame.Visible = false
	local weight = label(gui, "", UDim2.fromOffset(260, 18), UDim2.new(0, 24, 1, -30))
	weight.TextXAlignment = Enum.TextXAlignment.Left
	local notice = label(gui, "", UDim2.new(0.6, 0, 0, 30), UDim2.new(0.2, 0, 0, NOTICE_Y))
	local hint = label(
		gui,
		"LMB attack (hold: heavy) · RMB block · Shift sprint · C dodge · V view · F use · G rope/lift/lock · Tab inventory",
		UDim2.new(0.6, 0, 0, 18),
		UDim2.new(0.2, 0, 1, -24)
	)
	hint.TextTransparency = 0.25
	-- a reminder for the first minute; after that the Controls window has it, and the screen stays clean
	local hintOver = false
	task.delay(60, function()
		hintOver = true
		hint.Visible = false
	end)
	Keys.watch(function()
		local k = Keys.label
		hint.Text = string.format(
			"%s attack (hold: heavy) · %s block · %s sprint · %s dodge · %s view (village) · %s use · %s rope/lift/lock · %s inventory",
			k("attack"),
			k("block"),
			k("sprint"),
			k("dodge"),
			k("camera"),
			k("interact"),
			k("extract"),
			k("inventory")
		)
	end)
	local crosshair = label(gui, "·", UDim2.fromOffset(20, 20), UDim2.new(0.5, -10, 0.5, -10))
	crosshair.TextTransparency = 0.3
	-- On touch the thumbstick owns the bottom left, so health and stamina go to the top middle. A phone has so little
	-- height that they are smaller there, and the weight is only in the bag window.
	local bigWord: TextLabel
	local function layout()
		local touch = Screen.touch()
		local phone = Screen.phone()
		local healthBar, staminaBar = health.Parent :: Frame, stamina.Parent :: Frame
		hint.Visible = not touch and not hintOver
		local wide = if phone then 200 else 260
		healthBar.Size = UDim2.fromOffset(wide, if phone then 18 else 22)
		staminaBar.Size = UDim2.fromOffset(wide, if phone then 8 else 14)
		powerFrame.Size = UDim2.fromOffset(wide, if phone then 12 else 14)
		weight.Visible = not phone
		notice.TextWrapped = touch
		if bigWord then
			bigWord.Position = UDim2.fromScale(0.2, if phone then 0.38 else 0.3)
			bigWord.Size = UDim2.new(0.6, 0, 0, if phone then 32 else 48)
		end
		if phone then
			healthBar.Position = UDim2.new(0.5, -100, 0, 6)
			staminaBar.Position = UDim2.new(0.5, -100, 0, 27)
			powerFrame.Position = UDim2.new(0.5, -100, 0, 38)
			-- under the darkness clock and a boss's health
			notice.Position, notice.Size = UDim2.new(0.5, -120, 0, 116), UDim2.fromOffset(240, 30)
			return
		end
		notice.Size = UDim2.new(if touch then 0.4 else 0.6, 0, 0, 30)
		healthBar.Position = if touch then UDim2.new(0.5, -130, 0, 8) else UDim2.new(0, 24, 1, -82)
		staminaBar.Position = if touch then UDim2.new(0.5, -130, 0, 35) else UDim2.new(0, 24, 1, -54)
		powerFrame.Position = if touch then UDim2.new(0.5, -130, 0, 54) else UDim2.new(0, 24, 1, -103)
		local low = if powerFrame.Visible then 72 else 53
		weight.Position = if touch then UDim2.new(0.5, -130, 0, low) else UDim2.new(0, 26, 1, -34)
		weight.Size = UDim2.fromOffset(260, if touch then 14 else 18)
		weight.TextXAlignment = if touch then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		-- on touch, under the darkness clock and a boss's health
		notice.Position = if touch then UDim2.new(0.3, 0, 0, 230) else UDim2.new(0.2, 0, 0, NOTICE_Y)
	end
	Screen.watch(layout)

	local lootFrame: Frame, lootList: ScrollingFrame, bagFrame: Frame, controlsFrame: Frame
	local openBox: string? = nil
	local openBoxPos: Vector3? = nil

	-- An invisible modal button frees the mouse while a window is open (works in first person too).
	local modal = Instance.new("TextButton")
	modal.Size = UDim2.fromOffset(0, 0)
	modal.BackgroundTransparency = 1
	modal.Text = ""
	modal.Modal = true
	modal.Visible = false
	modal.Parent = gui
	local function setUi()
		local open = lootFrame.Visible or bagFrame.Visible or controlsFrame.Visible
		for _, w in Hud.windows do
			open = open or w.Visible
		end
		player:SetAttribute("UiOpen", open)
		modal.Visible = open
		Tooltip.hide() -- a closed window sends no MouseLeave, so its tooltip would stay
		-- free the pointer this frame instead of waiting for the next render step
		UserInputService.MouseBehavior = if open
			then Enum.MouseBehavior.Default
			else Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = open
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not open) -- chat would draw over the bag
		end)
		-- clicks in a window must not swing the sword: switch gameplay input off while it's open
		local ctx = player:FindFirstChild("Controls")
		if ctx and ctx:IsA("InputContext") then
			ctx.Enabled = not open
		end
	end
	Hud.windowsChanged = setUi
	local function closeOthers(): boolean
		local any = false
		for _, w in Hud.windows do
			any = any or w.Visible
			w.Visible = false
		end
		return any
	end
	local function closeLoot()
		lootFrame.Visible = false
		openBox, openBoxPos = nil, nil
		setUi()
	end
	local function closeBag()
		bagFrame.Visible = false
		setUi()
	end
	local function closeControls()
		controlsFrame.Visible = false
		setUi()
	end
	-- Tab (and the touch Bag button): open the bag, or close whatever is open
	function Hud.toggleBag()
		if closeOthers() or bagFrame.Visible or lootFrame.Visible or controlsFrame.Visible then
			closeLoot()
			closeBag()
			closeControls()
			Audio.play("bag_close")
		elseif player:GetAttribute("Place") == "town" then
			Hud.openStash()
		else
			bagFrame.Visible = true
			setUi()
			Audio.play("bag_open")
		end
	end
	lootFrame, lootList = panel(gui, "", UDim2.new(1, -30, 0.5, 0), closeLoot)
	Screen.fit(lootFrame, 8)
	Screen.watch(function()
		lootFrame.Position = UDim2.new(1, if Screen.phone() then -8 else -30, 0.5, 0)
	end)
	local controls = ControlsUi.create(gui, closeControls)
	controlsFrame = controls.frame
	Hud.openControls = function()
		bagFrame.Visible = false
		controls.open()
		setUi()
	end
	local inventory = InventoryUi.create(gui, closeBag, Hud.openControls)
	bagFrame = inventory.frame
	Screen.fit(bagFrame, 8)

	local noticeToken = 0
	Net.get("Notice").OnClientEvent:Connect(function(text: string)
		noticeToken += 1
		local mine = noticeToken
		notice.Text = text
		task.delay(4, function()
			if noticeToken == mine then
				notice.Text = ""
			end
		end)
	end)

	Net.get("InventoryChanged").OnClientEvent:Connect(function(snap)
		inventory.render(snap)
		for i = 1, 5 do
			local it: any = snap.belt and snap.belt[i]
			Hotbar.set(
				"belt",
				i,
				if it then { name = ItemIcon.displayName(it), count = it.quantity :: number } else nil
			)
		end
		weight.Text = string.format("Carrying %.1f kg · bag %dx%d", snap.weightKg, snap.bagW, snap.bagH)
	end)

	Net.get("LootOpened").OnClientEvent
		:Connect(function(boxId: string, title: string, items: { any }, pos: Vector3?)
			if openBox ~= boxId then
				Audio.play("chest_open", nil, 0.8)
			end
			openBox, openBoxPos = boxId, pos
			lootFrame.Visible = true
			(lootFrame:FindFirstChild("Title") :: TextLabel).Text = title
			clear(lootList)
			if #items == 0 then
				label(lootList, "Empty", UDim2.new(1, -8, 0, 26), UDim2.new())
			end
			for _, it in items do
				row(lootList, it, function()
					Net.get("LootTake"):FireServer(boxId, it.uid)
				end)
			end
			setUi()
		end)
	Net.get("LootClosed").OnClientEvent:Connect(function(boxId: string)
		if openBox == boxId then
			closeLoot()
		end
	end)

	-- Perfect block: a white flash and a big word for the defender, a red one for the attacker.
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 0
	flash.Parent = gui
	local big = label(gui, "", UDim2.new(0.6, 0, 0, 48), UDim2.fromScale(0.2, 0.3))
	big.TextSize = 40
	big.TextStrokeTransparency = 0.3
	bigWord = big
	layout()
	local bigToken = 0
	local function shout(text: string, color: Color3)
		bigToken += 1
		local mine = bigToken
		big.Text, big.TextColor3 = text, color
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = 0.55
		local start = os.clock()
		task.spawn(function()
			while bigToken == mine and os.clock() - start < 1.1 do
				local t = os.clock() - start
				flash.BackgroundTransparency = math.min(1, 0.55 + t * 2.5)
				big.TextTransparency = math.max(0, (t - 0.7) / 0.4)
				task.wait()
			end
			if bigToken == mine then
				big.Text = ""
				flash.BackgroundTransparency = 1
			end
		end)
	end

	Net.get("CombatFeedback").OnClientEvent
		:Connect(function(kind: string, damage: number, target: Instance?, attacker: Instance?)
			if not target or not target:IsA("Model") then
				return
			end
			if kind == "dodged" and target == player.Character then
				shout("DODGED", Color3.fromRGB(190, 230, 255))
			elseif kind == "parried" and target == player.Character then
				shout("PERFECT BLOCK · strike back!", Color3.fromRGB(255, 245, 210))
			elseif kind == "parried" and attacker == player.Character then
				shout("PARRIED", Color3.fromRGB(255, 90, 70))
			elseif kind == "downed" and target == player.Character then
				shout("KNOCKED DOWN", Color3.fromRGB(255, 120, 80))
			elseif kind == "guard_broken" and target == player.Character then
				shout("GUARD BROKEN", Color3.fromRGB(255, 120, 80))
			end
			if kind == "staggered" or kind == "downed" then
				return -- the blow that did it has its own flash
			end
			local h = Instance.new("Highlight")
			h.FillTransparency = 0.6
			h.OutlineTransparency = 1
			h.FillColor = if kind == "parried"
				then Color3.fromRGB(255, 255, 255)
				elseif kind == "blocked" or kind == "shoved" then Color3.fromRGB(120, 140, 255)
				elseif kind == "contact" then Color3.fromRGB(255, 200, 150)
				elseif kind == "dodged" then Color3.fromRGB(190, 230, 255)
				else Color3.fromRGB(255, 40, 40)
			h.Parent = target
			task.delay(0.15, function()
				h:Destroy()
			end)
			if target == player.Character and damage > 0 then
				noticeToken += 1
				local mine = noticeToken
				notice.Text = string.format("-%d", math.floor(damage + 0.5))
				task.delay(1.2, function()
					if noticeToken == mine then
						notice.Text = ""
					end
				end)
			end
		end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if Keys.capturing then
			return
		end
		if Keys.actionFor(input) == "inventory" then
			Hud.toggleBag()
		end
	end)
	-- Roblox keeps Esc for its own menu; opening it closes our windows, so the screen is clear after.
	GuiService.MenuOpened:Connect(function()
		closeOthers()
		closeLoot()
		closeBag()
		closeControls()
		Tooltip.hide()
	end)

	RunService.RenderStepped:Connect(function()
		local c = player.Character
		if not c then
			return
		end
		local hum = c:FindFirstChildOfClass("Humanoid")
		local hp = c:GetAttribute("Health") :: number?
		if hum and hum.Health <= 0 then
			hp = 0
		end
		local maxHp = if hum then hum.MaxHealth else 100
		health.Size = UDim2.fromScale(math.clamp((hp or maxHp) / maxHp, 0, 1), 1)
		local shield = c:GetAttribute("Shield") :: number? -- what a Ward still soaks up
		healthText.Text = string.format("%d / %d", math.ceil(math.max(hp or maxHp, 0)), maxHp)
			.. (if shield then `  +{shield}` else "")
		local maxStamina = (c:GetAttribute("MaxStamina") :: number?) or 100
		local left = (c:GetAttribute("Stamina") :: number?) or maxStamina
		stamina.Size = UDim2.fromScale(math.clamp(left / maxStamina, 0, 1), 1)
		local most = c:GetAttribute("MaxPower") :: number?
		if powerFrame.Visible ~= (most ~= nil) then
			powerFrame.Visible = most ~= nil
			layout()
		end
		if most then
			local have = (c:GetAttribute("Power") :: number?) or 0
			power.Size = UDim2.fromScale(math.clamp(have / most, 0, 1), 1)
			local first = c:GetAttribute("Ability1") :: string?
			local a = first and Db.abilities.abilities[first]
			local look = a and POWER[a.class]
			if look then
				power.BackgroundColor3 = look.color
				powerText.Text = `{look.name}  {math.floor(have)}`
			end
		end
		-- walking away from a chest closes it
		if openBox and lootFrame.Visible then
			local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (openBoxPos and (root.Position - openBoxPos).Magnitude > 12) then
				closeLoot()
			end
		end
	end)
end

return Hud
