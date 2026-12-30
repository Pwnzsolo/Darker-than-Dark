--!strict
-- Quests on this client (T-066): the window at the quest board, with each merchant's own quest and the daily ones, and
-- the short list on screen in a raid. The server decides everything; this draws what TownService and RaidPlayers send.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestModel = require(Shared.Core.QuestModel)
local Net = require(Shared.Net)
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local QuestUi = {}

local WIDTH, HEIGHT = 940, 520
local TOP = 62
local LEFT_W = 540
local CARD_H = 134
local phone = false -- then the merchants' quests and the daily ones take turns, across the whole window

local function measure()
	phone = Screen.phone()
	if phone then
		WIDTH, HEIGHT, TOP, LEFT_W = Screen.PHONE.X, Screen.PHONE.Y, 58, Screen.PHONE.X - 44
	else
		WIDTH, HEIGHT, TOP, LEFT_W = 940, 520, 62, 540
	end
end
local place, text, wrapped, button = Widgets.place, Widgets.text, Widgets.wrapped, Widgets.button

local player = Players.LocalPlayer

local function act(...: any)
	Net.get("TownAction"):FireServer(...)
end

local function hours(s: number): string
	return if s >= 3600 then `{math.ceil(s / 3600)} h` else `{math.max(1, math.ceil(s / 60))} min`
end

-- One merchant: how far they trust the player on the left, what they ask for on the right.
local function guildCard(parent: Instance, g: QuestModel.GuildView, x: number, y: number)
	local card = Widgets.well(parent, x, y, LEFT_W, CARD_H)
	place(text(card, g.name, 18), 16, 10, 190, 22)
	place(text(card, `{g.title}  ·  {g.rankName}`, 13, Style.DIM), 16, 32, 190, 16)
	local to = g.to
	local share = if to then (g.rep - g.from) / (to - g.from) else 1
	Widgets.bar(card, 16, 56, 186, share, Style.ACCENT)
	place(
		text(card, if to then `Trust level {g.rank}  ·  {g.rep} of {to}` else "Trusts you completely", 13),
		16,
		68,
		190,
		16
	)
	if #g.opens > 0 then
		local next = wrapped(card, "Next: " .. table.concat(g.opens, ", "), 12, Style.GOLD)
		place(next, 16, 87, 190, 42)
	end
	local q = g.quest
	if not q then
		local done = wrapped(card, "You did everything they asked for. Thank you!", 15, Style.DIM)
		place(done, 226, 54, LEFT_W - 242, 40)
		return
	end
	place(text(card, `Quest {g.step} of {g.steps}`, 12, Style.DIM), 226, 11, 90, 16)
	local pay = text(card, `{q.gold} gold  ·  {q.rep} trust`, 13, Style.GOLD)
	pay.TextXAlignment = Enum.TextXAlignment.Right
	place(pay, 316, 11, LEFT_W - 332, 16)
	place(text(card, q.name, 17), 226, 28, LEFT_W - 242, 22)
	place(wrapped(card, q.description, 14, Style.DIM), 226, 52, LEFT_W - 242, 48)
	Widgets.bar(card, 226, 112, LEFT_W - 312, q.have / q.need, Style.STAMINA)
	local count = text(card, `{q.have} of {q.need}`, 14)
	count.TextXAlignment = Enum.TextXAlignment.Right
	place(count, LEFT_W - 82, 106, 66, 20)
end

local function dailyCard(parent: Instance, q: QuestModel.DailyView, w: number, held: boolean, full: boolean)
	local card = Instance.new("Frame")
	card.BackgroundColor3 = if held then Style.SLOT else Style.WELL
	card.BorderSizePixel = 0
	card.Size = UDim2.fromOffset(w, 84)
	card.LayoutOrder = #parent:GetChildren()
	card.Parent = parent
	Style.round(card, 10)
	place(text(card, q.name, 15), 12, 7, w - 110, 18)
	local sub = wrapped(card, q.description, 13, Style.DIM)
	place(sub, 12, 27, w - 112, 34)
	place(
		text(card, `{q.gold} gold  ·  {q.rep} trust with {q.merchant}`, 12, Style.GOLD),
		12,
		63,
		w - 24,
		15
	)
	local b = if held
		then button(card, "Give back", Style.WELL, function()
			act("abandon", q.id)
		end)
		else button(
			card,
			if full then "Full" else "Accept",
			Widgets.GREEN,
			if full
				then nil
				else function()
					act("accept", q.id)
				end
		)
	b.TextSize = 14
	place(b, w - 94, 14, 84, if Screen.touch() then 44 else 36)
end

local function startWindow()
	local gui = Widgets.gui("LewterQuests")
	local window, show = Widgets.window(gui, "Quests", WIDTH, HEIGHT)
	local title = text(window, "Quests", 24)
	title.Font = Style.TITLE_FONT
	Widgets.close(window, function()
		return if Screen.phone() then Screen.PHONE.X else 940
	end, function()
		show(false)
	end)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = window
	local HINT = "Your quests go with you into the dungeon. They only count if you get out alive."
	local foot = text(window, HINT, 14, Style.DIM)

	local resetAt, noteUntil = math.huge, 0
	local openedAt: Vector3? = nil
	local scrolled = Vector2.zero
	local function where(): Vector3?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root.Position else nil
	end

	local tab = "merchants" -- on a phone
	local cardsAt = Vector2.zero
	local function draw(v: QuestModel.View)
		Widgets.clear(body)
		if phone then
			local left = Screen.headerLeft() + 96
			for i, t in { { "merchants", "Merchants" }, { "daily", "Daily quests" } } do
				local b = button(body, t[2], if tab == t[1] then Style.ACCENT else nil, function()
					tab = t[1]
					draw(v)
				end)
				place(b, left + (i - 1) * 146, 8, 140, 40)
			end
			if tab == "merchants" then
				local s = Instance.new("ScrollingFrame")
				place(s, 18, TOP, LEFT_W + 8, HEIGHT - TOP - 30)
				s.BackgroundTransparency, s.BorderSizePixel, s.ScrollBarThickness = 1, 0, 5
				s.ScrollingDirection = Enum.ScrollingDirection.Y
				s.CanvasSize = UDim2.fromOffset(0, #v.guilds * (CARD_H + 8) - 8)
				s.Parent = body
				for i, g in v.guilds do
					guildCard(s, g, 0, (i - 1) * (CARD_H + 8))
				end
				s.CanvasPosition = cardsAt
				s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
					cardsAt = s.CanvasPosition
				end)
				return
			end
		else
			for i, g in v.guilds do
				guildCard(body, g, 18, TOP + (i - 1) * (CARD_H + 8))
			end
		end
		local x, w = LEFT_W + 34, WIDTH - LEFT_W - 52
		if phone then
			x, w = 18, WIDTH - 36
		end
		place(text(body, `Daily quests  ·  {#v.held} of {v.most} taken`, 16), x, TOP - 2, w, 20)
		place(
			text(body, `Finish one in a single raid. New ones in {hours(v.resetIn)}.`, 13, Style.DIM),
			x,
			TOP + 18,
			w,
			16
		)
		local list = Widgets.scroll(body, x, TOP + 42, w, HEIGHT - TOP - (if phone then 72 else 80))
		for _, q in v.held do
			dailyCard(list, q, w - 10, true, false)
		end
		for _, q in v.offers do
			dailyCard(list, q, w - 10, false, #v.held >= v.most)
		end
		if #v.held + #v.offers == 0 then
			text(list, "Come back tomorrow for more.", 15, Style.DIM).Size = UDim2.fromOffset(w - 10, 40)
		end
		task.defer(function() -- the cards are in by then
			list.CanvasPosition = scrolled
			list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				scrolled = list.CanvasPosition
			end)
		end)
	end

	local last: QuestModel.View? = nil
	Screen.watch(function()
		measure()
		window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
		place(title, if phone then Screen.headerLeft() else 18, 12, if phone then 90 else 200, 32)
		place(foot, 18, HEIGHT - (if phone then 24 else 30), WIDTH - 36, 20)
		if last and window.Visible then
			draw(last)
		end
	end)
	Net.get("TownState").OnClientEvent:Connect(function(s: any)
		if s.stall ~= "quests" then
			if s.show then
				show(false) -- another window took its place
			end
			return
		end
		if not (s.show or window.Visible) then
			return
		end
		resetAt = os.clock() + s.view.resetIn
		if s.show then
			scrolled, cardsAt, openedAt = Vector2.zero, Vector2.zero, where()
			tab = "merchants"
		end
		last = s.view
		draw(s.view)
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
			if window.Visible then
				local from, at = openedAt, where()
				if from and at and (at - from).Magnitude > 14 then
					show(false) -- walked away
				elseif os.clock() > resetAt + 1 then
					resetAt = math.huge
					act("refresh")
				end
			end
		end
	end)
	player:GetAttributeChangedSignal("Place"):Connect(function()
		if player:GetAttribute("Place") ~= "town" then
			show(false)
		end
	end)
end

-- In a raid: one line for each quest at the right edge, and a gold flash when one moves on.
local function startList()
	local gui = Widgets.gui("LewterQuestList")
	gui.DisplayOrder = 0
	local list = Instance.new("Frame")
	list.AnchorPoint = Vector2.new(1, 0)
	list.BackgroundTransparency = 1
	list.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 3)
	layout.Parent = list
	local function placeList()
		local small = Screen.small()
		if Screen.phone() then
			-- the fight buttons have the right side; the beginners' list (Coach) can stand above it
			local coached = player:GetAttribute("Lessons") ~= nil
			list.AnchorPoint = Vector2.zero
			list.Position = UDim2.fromOffset(8, if coached then 204 else 60)
			list.Size = UDim2.fromOffset(190, 200)
			return
		end
		list.AnchorPoint = Vector2.new(1, 0)
		list.Position = UDim2.new(1, -12, 0, if small then 44 elseif Screen.touch() then 76 else 64)
		list.Size = UDim2.fromOffset(if small then 190 else 250, 200)
	end
	Screen.watch(placeList)
	player:GetAttributeChangedSignal("Lessons"):Connect(placeList)
	local before: { [string]: number } = {}
	Net.get("QuestTasks").OnClientEvent:Connect(function(tasks: { QuestModel.Task })
		Widgets.clear(list)
		local small = Screen.small()
		local now: { [string]: number } = {}
		for i, t in tasks do
			now[t.id] = t.have
			local done = t.have >= t.need
			local row = Instance.new("Frame")
			row.BackgroundColor3 = Style.PANEL
			row.BackgroundTransparency = 0.35
			row.BorderSizePixel = 0
			row.Size = UDim2.new(1, 0, 0, if small then 19 else 24)
			row.LayoutOrder = i
			row.Parent = list
			Style.round(row, 6)
			local size = if small then 12 else 14
			local goal = text(row, t.goal, size, if done then Style.STAMINA else Style.INK)
			goal.Position, goal.Size = UDim2.fromOffset(8, 0), UDim2.new(1, -66, 1, 0)
			local count = text(row, if done then "Get out!" else `{t.have} / {t.need}`, size, goal.TextColor3)
			count.TextXAlignment = Enum.TextXAlignment.Right
			count.Position, count.Size = UDim2.new(1, -62, 0, 0), UDim2.new(0, 54, 1, 0)
			if before[t.id] and t.have > before[t.id] then
				row.BackgroundColor3, row.BackgroundTransparency = Style.GOLD, 0.2
				task.delay(0.6, function()
					row.BackgroundColor3, row.BackgroundTransparency = Style.PANEL, 0.35
				end)
			end
		end
		before = now
	end)
	-- out of the way of the loot and bag windows
	player:GetAttributeChangedSignal("UiOpen"):Connect(function()
		list.Visible = not player:GetAttribute("UiOpen")
	end)
end

function QuestUi.start()
	startWindow()
	startList()
end

return QuestUi
