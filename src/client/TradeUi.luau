--!strict
-- Trading with another player (D-054): the question that pops up, and the table with what each side gives. TradeService
-- decides everything; this draws the state it sends and sends back what is pressed. With trading off it stays silent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
local ItemIcon = require(script.Parent:WaitForChild("ItemIcon"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))
local Tooltip = require(script.Parent:WaitForChild("Tooltip"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local TradeUi = {}

local WIDTH, HEIGHT = 940, 500
local COL_W = 294
local TOP = 58
local LIST_H = HEIGHT - TOP - 118

local function measure()
	if Screen.phone() then
		WIDTH, HEIGHT, COL_W = Screen.PHONE.X, Screen.PHONE.Y, 220
	else
		WIDTH, HEIGHT, COL_W = 940, 500, 294
	end
	LIST_H = HEIGHT - TOP - 118
end
local place, text, button = Widgets.place, Widgets.text, Widgets.button

local player = Players.LocalPlayer

local function act(...: any)
	Net.get("TradeAction"):FireServer(...)
end

local function row(parent: Instance, v: any, onClick: (() -> ())?): TextButton
	local b = button(parent, "", Style.SLOT, nil)
	if onClick then
		Tooltip.tap(b, onClick)
	end
	b.AutoButtonColor = onClick ~= nil
	b.Size = UDim2.fromOffset(COL_W - 28, 48)
	b.LayoutOrder = #parent:GetChildren()
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	place(holder, 2, 2, 44, 44)
	holder.Parent = b
	ItemIcon.create(holder, v)
	place(text(b, v.name, 15, Color3.fromHex(v.color)), 54, 5, COL_W - 90, 20)
	place(text(b, v.stats, 12, Style.DIM), 54, 26, COL_W - 90, 16)
	Tooltip.attach(b, function()
		return v.tooltip
	end, Color3.fromHex(v.color))
	return b
end

function TradeUi.start()
	local gui = Widgets.gui("LewterTrade")
	local window, show = Widgets.window(gui, "Trade", WIDTH, HEIGHT)
	local ask, showAsk = Widgets.window(gui, "TradeQuestion", 420, 150)

	local title = text(window, "", 22)
	title.Font = Style.TITLE_FONT
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = window

	local question = Widgets.wrapped(ask, "", 18)
	question.TextXAlignment = Enum.TextXAlignment.Center
	place(question, 20, 20, 380, 60)
	local function answer(yes: boolean)
		showAsk(false)
		act("answer", yes)
	end
	place(
		button(ask, "Trade", Widgets.GREEN, function()
			answer(true)
		end),
		30,
		92,
		170,
		44
	)
	place(
		button(ask, "No", nil, function()
			answer(false)
		end),
		220,
		92,
		170,
		44
	)

	local state: any = nil
	local readyAt = 0
	local note = ""
	local scrolled: { [string]: Vector2 } = {}
	local typing: TextBox? = nil
	local draw: () -> ()

	local function column(id: string, i: number, heading: string): ScrollingFrame
		local x = 18 + (i - 1) * (COL_W + 11)
		local f = Widgets.well(body, x, TOP, COL_W, LIST_H + 34)
		place(text(f, heading, 14, Style.DIM), 12, 6, COL_W - 24, 18)
		local list = Widgets.scroll(f, 10, 28, COL_W - 14, LIST_H)
		task.defer(function() -- the rows are in by then
			list.CanvasPosition = scrolled[id] or Vector2.zero
			list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				scrolled[id] = list.CanvasPosition
			end)
		end)
		return list
	end

	Screen.watch(function()
		measure()
		window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
		place(title, if Screen.phone() then Screen.headerLeft() else 18, 10, 500, 32)
		if state and window.Visible then
			draw()
		end
	end)
	function draw()
		local s = state
		Tooltip.hide()
		Widgets.clear(body)
		title.Text = `Trade with {s.with}`

		local stash = column("stash", 1, "Your stash  ·  tap to add")
		for _, v in s.stash do
			row(stash, v, function()
				act("put", v.uid, v.have)
			end)
		end
		local give = column("give", 2, "You give  ·  tap to take back")
		for _, v in s.give do
			local b = row(give, v, function()
				act("put", v.uid, 0)
			end)
			if v.have > 1 then -- part of a stack
				b.Size = UDim2.fromOffset(COL_W - 28, 88)
				local function to(units: number): (() -> ())?
					local n = math.clamp(units, 1, v.have)
					return if n == v.quantity
						then nil
						else function()
							act("put", v.uid, n)
						end
				end
				local x = if Screen.phone() then 10 else 54
				place(button(b, "-", Style.WELL, to(v.quantity - 1)), x, 48, 44, 34)
				local n = text(b, `{v.quantity} of {v.have}`, 14)
				n.TextXAlignment = Enum.TextXAlignment.Center
				place(n, x + 46, 48, 74, 34)
				place(button(b, "+", Style.WELL, to(v.quantity + 1)), x + 122, 48, 44, 34)
			end
		end
		local get = column("get", 3, `{s.with} gives`)
		for _, v in s.get do
			row(get, v, nil)
		end

		-- the line under the lists: gold, and whether each side agrees
		local y = HEIGHT - 76
		place(text(body, `You have {s.purse} gold`, 15, Style.GOLD), 22, y + 4, COL_W - 8, 20)
		local x2, x3 = 18 + COL_W + 11, 18 + 2 * (COL_W + 11)
		place(text(body, "Gold you give", 15, Style.GOLD), x2 + 4, y, 120, 28)
		local box = Instance.new("TextBox")
		box.BackgroundColor3 = Style.SLOT
		box.BorderSizePixel = 0
		box.Font = Style.FONT
		box.TextSize = 16
		box.TextColor3 = Style.INK
		box.Text = tostring(s.giveGold)
		box.ClearTextOnFocus = true
		place(box, x2 + 130, y, COL_W - 134, 28)
		box.Parent = body
		Style.round(box, 8)
		box.Focused:Connect(function()
			typing = box
		end)
		box.FocusLost:Connect(function()
			typing = nil
			local n = tonumber(box.Text)
			act("gold", if n then math.clamp(math.floor(n), 0, state.purse) else state.giveGold)
		end)
		place(text(body, `and {s.getGold} gold`, 15, Style.GOLD), x3 + 4, y, COL_W - 8, 28)

		local by = HEIGHT - 42
		local left = math.ceil(readyAt - os.clock())
		local status = if s.busy
			then "Carrying out the trade…"
			elseif note ~= "" then note
			elseif s.ready then `Waiting for {s.with}…`
			elseif s.theyReady then `{s.with} agrees. Look closely before you do.`
			else "Both of you have to agree. Any change starts over."
		local line = text(body, status, 14, if note ~= "" or s.theyReady then Style.GOLD else Style.DIM)
		if Screen.phone() then
			line.TextSize, line.TextWrapped = 12, true
		end
		place(line, 22, by, WIDTH - 520, 32)
		place(
			button(
				body,
				"Cancel",
				Style.CLOSE,
				if s.busy
					then nil
					else function()
						act("cancel")
					end
			),
			WIDTH - 468,
			by,
			130,
			32
		)
		local label = if s.ready then "Wait, not yet" elseif left > 0 then `Look first… {left}` else "Agree"
		local click: (() -> ())? = nil
		if not s.busy and (s.ready or left <= 0) then
			click = function()
				act("ready", not s.ready, s.rev)
			end
		end
		place(
			button(body, label, if s.ready then Style.SLOT else Widgets.GREEN, click),
			WIDTH - 318,
			by,
			300,
			32
		)
	end

	local askToken = 0
	Net.get("TradeState").OnClientEvent:Connect(function(kind: string, a: any, b: any)
		if kind == "ask" then
			askToken += 1
			local mine = askToken
			question.Text = `{a} wants to trade with you.`
			showAsk(true)
			task.delay(b, function()
				if askToken == mine then
					showAsk(false)
				end
			end)
		elseif kind == "table" then
			state = a
			readyAt = os.clock() + a.wait
			if typing == nil then
				draw()
			end
			if not window.Visible then
				scrolled, note = {}, ""
				for _, w in { ask } do
					w.Visible = false
				end
				show(true)
			end
		else
			state = nil
			typing = nil
			show(false)
		end
	end)
	Net.get("Notice").OnClientEvent:Connect(function(s: string)
		if window.Visible and state then
			note = s
			task.delay(4, function()
				if note == s then
					note = ""
				end
			end)
		end
	end)
	-- counts down "Look first", and closing the window (Tab, Esc) ends the trade
	task.spawn(function()
		local drawn = ""
		while true do
			task.wait(0.25)
			local s = state
			if s then
				if not window.Visible and not s.busy then
					state = nil
					act("cancel")
				elseif typing == nil then
					local now = `{math.max(0, math.ceil(readyAt - os.clock()))} {note}`
					if now ~= drawn then
						drawn = now
						draw()
					end
				end
			end
		end
	end)

	-- nobody trades with themselves
	local function hideOwn(character: Model)
		local function check(d: Instance)
			if d.Name == "TradePrompt" and d:IsA("ProximityPrompt") then
				d.Enabled = false
			end
		end
		for _, d in character:GetDescendants() do
			check(d)
		end
		character.DescendantAdded:Connect(check)
	end
	if player.Character then
		hideOwn(player.Character)
	end
	player.CharacterAdded:Connect(hideOwn)
end

return TradeUi
