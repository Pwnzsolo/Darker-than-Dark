--!strict
-- The Class Book in the village (T-073): every class on the left, the one that is looked at on the right, and the
-- button that switches to it. TownService decides; this draws the state it sends.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local HubModel = require(Shared.Core.HubModel)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local ClassUi = {}

local WIDTH, HEIGHT = 880, 520
local TOP = 62
local LIST_W = 300
local ROW_H = 50
local X = LIST_W + 34 -- the right page
local W = WIDTH - X - 18
local LOW = 44 -- under the page, for the line at the bottom
local phone = false

local function measure()
	phone = Screen.phone()
	if phone then
		WIDTH, HEIGHT, TOP, LIST_W, LOW = Screen.PHONE.X, Screen.PHONE.Y, 56, 222, 28
	else
		WIDTH, HEIGHT, TOP, LIST_W, LOW = 880, 520, 62, 300, 44
	end
	X = LIST_W + 34
	W = WIDTH - X - 18
end
local place, text, wrapped, button = Widgets.place, Widgets.text, Widgets.wrapped, Widgets.button

local WEARS = { cloth = "cloth", leather = "leather", mail = "mail", plate = "plate" }
local WIELDS = {
	sword = "swords",
	sword_2h = "greatswords",
	axe = "axes",
	mace = "maces",
	mace_2h = "great maces",
	shield = "shields",
	shield_light = "light shields",
	staff = "staves",
	focus = "focuses",
	tome = "tomes",
	dagger = "daggers",
	crossbow = "crossbows",
	bow = "bows",
	bow_heavy = "war bows",
}

local player = Players.LocalPlayer

local function act(...: any)
	Net.get("TownAction"):FireServer(...)
end

local function names(list: { string }, words: { [string]: string }): string
	local out = {}
	for _, id in list do
		table.insert(out, words[id] or id)
	end
	return table.concat(out, ", ")
end

local function where(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

function ClassUi.start()
	local gui = Widgets.gui("LewterClasses")
	local window, showWindow = Widgets.window(gui, "Classes", WIDTH, HEIGHT)
	local function show(on: boolean)
		if window.Visible ~= on then
			Audio.play(if on then "bag_open" else "bag_close")
			showWindow(on)
		end
	end
	local title = text(window, "Class Book", 24)
	title.Font = Style.TITLE_FONT
	Widgets.close(window, function()
		return if Screen.phone() then Screen.PHONE.X else 880
	end, function()
		show(false)
	end)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = window
	local HINT = "Changing class is free. Each class keeps its own level, abilities and gear."
	local foot = text(window, HINT, 14, Style.DIM)

	local classes: { HubModel.ClassView } = {}
	local how: { [string]: string }, earned: { [string]: boolean }, all = {}, {}, false
	local looking = ""
	local openedAt: Vector3? = nil
	local noteUntil = 0
	local draw: () -> ()

	local scrolled = Vector2.zero
	local function row(parent: Instance, c: HubModel.ClassView, x: number, y: number)
		local b = button(parent, "", if c.id == looking then Style.ACCENT else Style.SLOT, function()
			Audio.play("ui_click")
			looking = c.id
			draw()
		end)
		place(b, x, y, LIST_W, ROW_H - 6)
		local open = all or earned[c.id]
		place(
			text(b, c.name, 17, if open or c.id == looking then nil else Style.DIM),
			14,
			0,
			if phone then 120 else 160,
			ROW_H - 6
		)
		local side = text(
			b,
			if c.selected
				then (if phone then `Playing · {c.level}` else `Playing · level {c.level}`)
				elseif open then `Level {c.level}`
				else "Locked",
			13,
			if c.selected then Style.GOLD else Style.INK
		)
		side.TextXAlignment = Enum.TextXAlignment.Right
		place(side, LIST_W - 124, 0, 110, ROW_H - 6)
	end

	local function page(c: HubModel.ClassView)
		local class = Db.classes[c.id]
		local card = Widgets.well(body, X, TOP, W, HEIGHT - TOP - LOW)
		local name = text(card, c.name, 28)
		name.Font = Style.TITLE_FONT
		local role = text(card, c.role, 14, Style.GOLD)
		if phone then -- the role beside the name, and everything closer together
			name.TextSize = 22
			place(name, 16, 8, 150, 28)
			role.TextXAlignment = Enum.TextXAlignment.Right
			role.TextSize = 13
			place(role, 166, 8, W - 182, 28)
			place(wrapped(card, class.about, 14), 16, 38, W - 32, 34)
		else
			place(name, 20, 14, W - 40, 34)
			place(role, 20, 48, W - 40, 18)
			place(wrapped(card, class.about, 16), 20, 76, W - 40, 44)
		end

		local toNext = if c.xpToNext > 0
			then `Level {c.level}  ·  {c.xp} of {c.xpToNext} XP`
			else `Level {c.level}  ·  as high as it goes`
		place(text(card, toNext, 14, Style.DIM), 20, if phone then 74 else 128, W - 40, 18)
		Widgets.bar(card, 20, if phone then 94 else 150, W - 40, c.progress, Style.ACCENT)

		local first = Db.stalls.hub.progression.starters[c.id]
		local rules = Db.abilities.abilities
		local bar = {}
		for _, id in first.abilities do
			table.insert(bar, rules[id].name)
		end
		local y = if phone then 108 else 172
		local function fact(label: string, value: string, h: number)
			place(text(card, label, 13, Style.DIM), 20, y, 100, 18)
			place(wrapped(card, value, 14), 122, y, W - 142, h)
			y += h + (if phone then 1 else 6)
		end
		fact("Health", `{class.base_health}`, 18)
		fact("Starts with", table.concat(bar, ", "), 36)
		fact("Ultimate", rules[first.ultimate].name, 18)
		fact("Wears", names(class.armor_families, WEARS), 18)
		fact("Fights with", names(class.weapon_families, WIELDS), 36)

		local low = HEIGHT - TOP - LOW - (if phone then 50 else 56)
		local go = button(
			card,
			if c.selected
				then "You play this class"
				elseif all or earned[c.id] then `Play as {c.name}`
				else "Locked",
			Widgets.GREEN,
			if c.selected or not (all or earned[c.id])
				then nil
				else function()
					Audio.play("ui_click")
					act("class", c.id)
				end
		)
		place(go, 20, low, 240, 42)
		if not earned[c.id] then
			local line = if all
				then (if phone then "Later: " else "Open while we test. Later: ") .. `{how[c.id]}.`
				else `{how[c.id]} to unlock it.`
			place(text(card, line, 14, Style.GOLD), 20, low - (if phone then 22 else 27), W - 40, 20)
		end
		if c.selected then
			place(
				button(card, "Abilities", Style.ACCENT, function()
					Audio.play("ui_click")
					act("build")
				end),
				272,
				low,
				120,
				42
			)
		end
	end

	function draw()
		Widgets.clear(body)
		local list: Instance, x, top = body, 18, TOP
		if phone then
			local s = Instance.new("ScrollingFrame")
			place(s, 18, TOP, LIST_W + 8, HEIGHT - TOP - LOW)
			s.BackgroundTransparency, s.BorderSizePixel, s.ScrollBarThickness = 1, 0, 5
			s.ScrollingDirection = Enum.ScrollingDirection.Y
			s.CanvasSize = UDim2.fromOffset(0, #classes * ROW_H - 6)
			s.Parent = body
			s.CanvasPosition = scrolled
			s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				scrolled = s.CanvasPosition
			end)
			list, x, top = s, 0, 0
		end
		for i, c in classes do
			row(list, c, x, top + (i - 1) * ROW_H)
			if c.id == looking then
				page(c)
			end
		end
	end

	Screen.watch(function()
		measure()
		window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
		place(title, if phone then Screen.headerLeft() else 18, if phone then 10 else 12, 300, 32)
		place(foot, 18, HEIGHT - (if phone then 24 else 32), WIDTH - 36, 20)
		if window.Visible then
			draw()
		end
	end)
	Net.get("TownState").OnClientEvent:Connect(function(s: any)
		if s.stall ~= "classes" then
			if s.show then
				show(false) -- another window took its place
			end
			return
		end
		if not (s.show or window.Visible) then
			return
		end
		classes, how, earned, all = s.view.classes, s.view.how, s.view.earned, s.view.all
		if s.show then
			openedAt = where()
			for _, c in classes do
				if c.selected then
					looking = c.id
				end
			end
		end
		draw()
		if s.show then
			show(true)
		end
	end)
	-- the HUD's messages are behind the window, so repeat them in it
	Net.get("Notice").OnClientEvent:Connect(function(s: string)
		if window.Visible then
			foot.Text, foot.TextColor3 = s, Style.GOLD
			noteUntil = os.clock() + 4
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if os.clock() > noteUntil and foot.Text ~= HINT then
				foot.Text, foot.TextColor3 = HINT, Style.DIM
			end
			local from, at = openedAt, where()
			if window.Visible and from and at and (at - from).Magnitude > 14 then
				show(false) -- walked away
			end
		end
	end)
	player:GetAttributeChangedSignal("Place"):Connect(function()
		if player:GetAttribute("Place") ~= "town" then
			show(false)
		end
	end)
end

return ClassUi
