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
local Style = require(script.Parent:WaitForChild("Style"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local ClassUi = {}

local WIDTH, HEIGHT = 880, 520
local TOP = 62
local LIST_W = 300
local ROW_H = 50
local X = LIST_W + 34 -- the right page
local W = WIDTH - X - 18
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

local function names(list: string, words: { [string]: string }): string
	local out = {}
	for _, id in string.split(list, "|") do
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
	place(title, 18, 12, 300, 32)
	place(
		button(window, "X", Style.CLOSE, function()
			show(false)
		end),
		WIDTH - 50,
		12,
		32,
		32
	)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = window
	local HINT = "Changing class is free. Each class keeps its own level, abilities and gear."
	local foot = text(window, HINT, 14, Style.DIM)
	place(foot, 18, HEIGHT - 32, WIDTH - 36, 20)

	local classes: { HubModel.ClassView } = {}
	local how: { [string]: string }, earned: { [string]: boolean }, all = {}, {}, false
	local looking = ""
	local openedAt: Vector3? = nil
	local noteUntil = 0
	local draw: () -> ()

	local function row(c: HubModel.ClassView, y: number)
		local b = button(body, "", if c.id == looking then Style.ACCENT else Style.SLOT, function()
			Audio.play("ui_click")
			looking = c.id
			draw()
		end)
		place(b, 18, y, LIST_W, ROW_H - 6)
		local open = all or earned[c.id]
		place(text(b, c.name, 17, if open then nil else Style.DIM), 14, 0, 160, ROW_H - 6)
		local side = text(
			b,
			if c.selected then `Playing · level {c.level}` elseif open then `Level {c.level}` else "Locked",
			13,
			if c.selected then Style.GOLD else Style.INK
		)
		side.TextXAlignment = Enum.TextXAlignment.Right
		place(side, LIST_W - 134, 0, 120, ROW_H - 6)
	end

	local function page(c: HubModel.ClassView)
		local class = Db.classes[c.id]
		local card = Widgets.well(body, X, TOP, W, HEIGHT - TOP - 44)
		local name = text(card, c.name, 28)
		name.Font = Style.TITLE_FONT
		place(name, 20, 14, W - 40, 34)
		place(text(card, c.role, 14, Style.GOLD), 20, 48, W - 40, 18)
		place(wrapped(card, class.about, 16), 20, 76, W - 40, 44)

		local toNext = if c.xpToNext > 0
			then `Level {c.level}  ·  {c.xp} of {c.xpToNext} XP`
			else `Level {c.level}  ·  as high as it goes`
		place(text(card, toNext, 14, Style.DIM), 20, 128, W - 40, 18)
		Widgets.bar(card, 20, 150, W - 40, c.progress, Style.ACCENT)

		local first = Db.stalls.hub.progression.starters[c.id]
		local rules = Db.abilities.abilities
		local bar = {}
		for _, id in first.abilities do
			table.insert(bar, rules[id].name)
		end
		local y = 172
		local function fact(label: string, value: string, h: number)
			place(text(card, label, 13, Style.DIM), 20, y, 100, 18)
			place(wrapped(card, value, 14), 122, y, W - 142, h)
			y += h + 6
		end
		fact("Health", `{class.base_health}`, 18)
		fact("Starts with", table.concat(bar, ", "), 36)
		fact("Ultimate", rules[first.ultimate].name, 18)
		fact("Wears", names(class.armor_families, WEARS), 18)
		fact("Fights with", names(class.weapon_families, WIELDS), 36)

		local low = HEIGHT - TOP - 44 - 56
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
			local hint = wrapped(
				card,
				if all then `Open while we test. Later: {how[c.id]}.` else `{how[c.id]} to unlock it.`,
				14,
				Style.GOLD
			)
			hint.TextYAlignment = Enum.TextYAlignment.Center
			place(
				hint,
				272 + (if c.selected then 132 else 0),
				low,
				W - 292 - (if c.selected then 132 else 0),
				42
			)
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
		for i, c in classes do
			row(c, TOP + (i - 1) * ROW_H)
			if c.id == looking then
				page(c)
			end
		end
	end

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
