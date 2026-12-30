--!strict
-- The stalls and the stash in the village: one wide window that shows whichever is open. TownService on the server
-- decides everything; this draws the state it sends and sends back what is pressed, with the price that was shown.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Merchant = require(Shared.Core.Merchant)
local TownModel = require(Shared.Core.TownModel)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Hud = require(script.Parent:WaitForChild("Hud"))
local InventoryUi = require(script.Parent:WaitForChild("InventoryUi"))
local ItemIcon = require(script.Parent:WaitForChild("ItemIcon"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))
local Tooltip = require(script.Parent:WaitForChild("Tooltip"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local StallUi = {}

local WIDTH, HEIGHT = 900, 520
local TOP = 66 -- under the title
local FOOT = 46 -- the line at the bottom, and the space over it
local LIST_W = 300
local DETAIL_X, DETAIL_W = 642, 240
local DETAIL_Y = 194 -- where the buttons for what is picked start
local CELL = 38 -- a stash cell
local phone = false -- one list at a time and bigger things to tap, in a lower window

local function measure()
	phone = Screen.phone()
	if phone then
		WIDTH, HEIGHT, TOP, FOOT = Screen.PHONE.X, Screen.PHONE.Y, 64, 34
		LIST_W, DETAIL_X, DETAIL_W, DETAIL_Y, CELL = 440, 468, 234, 182, 42
	else
		WIDTH, HEIGHT, TOP, FOOT = 900, 520, 66, 46
		LIST_W, DETAIL_X, DETAIL_W, DETAIL_Y, CELL = 300, 642, 240, 194, 38
	end
end

local SLOT = 56
local GREEN = Color3.fromRGB(64, 160, 104)
local TITLES = { merchant = "Market", smith = "Smith", crafter = "Crafter", stash = "Your things" }

local player = Players.LocalPlayer

local function act(...: any)
	Net.get("TownAction"):FireServer(...)
end

local function text(parent: Instance, s: string, size: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Style.FONT
	l.TextSize = size
	l.TextColor3 = color or Style.INK
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = s
	l.Parent = parent
	return l
end

local function button(parent: Instance, s: string, color: Color3?, onClick: (() -> ())?): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color or Style.SLOT
	b.BorderSizePixel = 0
	b.Font = Style.FONT
	b.TextSize = 16
	b.TextColor3 = if onClick then Style.INK else Style.DIM
	b.Text = s
	b.AutoButtonColor = onClick ~= nil
	b.Parent = parent
	Style.round(b, 8)
	if onClick then
		b.Activated:Connect(function()
			Audio.play("ui_click")
			onClick()
		end)
	end
	return b
end

local function place(o: GuiObject, x: number, y: number, w: number, h: number)
	o.Position, o.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
end

local function where(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function gold(n: number): string
	return `{n} gold`
end

type Pick = { key: string, amount: number }

function StallUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterStalls"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local window = Instance.new("Frame")
	window.Name = "Stall"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	window.BackgroundColor3 = Style.PANEL
	window.BackgroundTransparency = 0.04
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	Style.round(window, 16)
	Style.outline(window)
	Screen.fit(window, 8)
	table.insert(Hud.windows, window)

	local function show(on: boolean)
		if window.Visible ~= on then
			window.Visible = on
			Audio.play(if on then "bag_open" else "bag_close")
			Hud.windowsChanged()
		end
	end

	local title = text(window, "", 24)
	title.Font = Style.TITLE_FONT
	local purse = text(window, "", 18, Style.GOLD)
	purse.TextXAlignment = Enum.TextXAlignment.Right
	Widgets.close(window, function()
		return if Screen.phone() then Screen.PHONE.X else 900
	end, function()
		show(false)
	end)
	local tabs = Instance.new("Frame") -- the merchants, or the Controls button
	tabs.BackgroundTransparency = 1
	tabs.Parent = window
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = window
	local foot = text(window, "", 14, Style.DIM)

	local state: any = nil
	local picked: Pick? = nil
	local hint = ""
	local restockAt = 0
	local openedAt: Vector3? = nil
	local scrolled: { [string]: Vector2 } = {}
	local page = "" -- on a phone: which of a stall's two lists, or of the stash's two sides, shows
	local draw: () -> ()

	local function isPicked(key: string): boolean
		local p = picked
		return p ~= nil and p.key == key
	end
	local function pick(key: string, amount: number)
		picked = { key = key, amount = amount }
		draw()
	end

	-- A scrolling list of item rows; wide ones get two columns.
	local function list(id: string, heading: string, x: number, w: number): ScrollingFrame
		local top = TOP + 8
		if heading == "" then
			top += 24 -- under the buttons that switch lists
		else
			place(text(body, heading, 14, Style.DIM), x + 2, TOP - 14, w, 18)
		end
		local f = Instance.new("ScrollingFrame")
		place(f, x, top, w, HEIGHT - top - FOOT + 8)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.ScrollBarThickness = 5
		f.AutomaticCanvasSize = Enum.AutomaticSize.Y
		f.CanvasSize = UDim2.new()
		f.Parent = body
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(LIST_W - 8, 52)
		grid.CellPadding = UDim2.fromOffset(8, 6)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = f
		task.defer(function() -- the rows are in by then
			f.CanvasPosition = scrolled[id] or Vector2.zero
			f:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				scrolled[id] = f.CanvasPosition
			end)
		end)
		return f
	end

	local function row(parent: Instance, key: string, v: any, line: string, right: string, dim: boolean?)
		local b = button(parent, "", Style.WELL, function()
			pick(key, 1)
		end)
		b.LayoutOrder = #parent:GetChildren()
		if isPicked(key) then
			Style.outline(b, Style.ACCENT)
		end
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		place(holder, 4, 4, 44, 44)
		holder.Parent = b
		ItemIcon.create(holder, v)
		local name = text(b, v.name, 16, if dim then Style.DIM else Color3.fromHex(v.color))
		place(name, 56, 6, LIST_W - 142, 20)
		local sub = text(b, line, 13, Style.DIM)
		place(sub, 56, 27, LIST_W - 142, 18)
		local r = text(b, right, 15, if dim then Style.DIM else Style.GOLD)
		r.TextXAlignment = Enum.TextXAlignment.Right
		place(r, LIST_W - 90, 0, 74, 52)
	end

	-- The panel on the right for what is picked. Returns it and the height where its buttons can start.
	local function detail(v: any?, empty: string): (Frame, number)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Style.WELL
		f.BorderSizePixel = 0
		place(f, DETAIL_X, TOP + 8, DETAIL_W, HEIGHT - TOP - FOOT)
		f.Parent = body
		Style.round(f, 12)
		if not v then
			local l = text(f, empty, 15, Style.DIM)
			l.TextWrapped, l.TextXAlignment = true, Enum.TextXAlignment.Center
			place(l, 16, 0, DETAIL_W - 32, HEIGHT - TOP - FOOT)
			return f, 0
		end
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		place(holder, 12, 12, 64, 64)
		holder.Parent = f
		ItemIcon.create(holder, v)
		local lines = string.split(v.tooltip, "\n")
		local name = text(f, v.name, 17, Color3.fromHex(v.color))
		name.TextWrapped = true
		place(name, 86, 12, DETAIL_W - 96, 64)
		local rest = text(f, table.concat(lines, "\n", 2), 14, Style.DIM)
		rest.TextWrapped, rest.TextYAlignment = true, Enum.TextYAlignment.Top
		place(rest, 14, 84, DETAIL_W - 28, DETAIL_Y - 90)
		return f, DETAIL_Y
	end

	-- "- 3 +" for an amount from 1 to `most`.
	local function stepper(f: Frame, y: number, most: number)
		local p = picked :: Pick
		local function step(by: number): (() -> ())?
			local to = math.clamp(p.amount + by, 1, most)
			return if to == p.amount
				then nil
				else function()
					pick(p.key, to)
				end
		end
		place(button(f, "-", nil, step(-1)), 14, y, 40, 36)
		place(button(f, "+", nil, step(1)), 104, y, 40, 36)
		place(button(f, "All", nil, step(most)), 154, y, 72, 36)
		local n = text(f, tostring(p.amount), 18)
		n.TextXAlignment = Enum.TextXAlignment.Center
		place(n, 54, y, 50, 36)
	end

	local function wide(f: Frame, y: number, label: string, color: Color3?, onClick: (() -> ())?): TextButton
		local b = button(f, label, if onClick then color else nil, onClick)
		b.TextWrapped = true
		place(b, 14, y, DETAIL_W - 28, 42)
		return b
	end

	-- On a phone: two buttons that say which of two lists shows.
	local function pages(
		list: { { id: string, label: string } },
		parent: Instance,
		x: number,
		y: number,
		w: number,
		h: number
	)
		for i, p in list do
			local b = button(parent, p.label, if page == p.id then Style.ACCENT else nil, function()
				page = p.id
				draw()
			end)
			place(b, x + (i - 1) * (w + 6), y, w, h)
		end
	end

	local function drawMerchant()
		local v = state.view
		local quests = button(tabs, "Quests", GREEN, function()
			act("quests")
		end)
		if phone then
			place(quests, 0, 0, 84, 40)
			page = if page == "sell" then page else "buy"
			pages(
				{ { id = "buy", label = "For sale" }, { id = "sell", label = "Sell yours" } },
				body,
				18,
				TOP - 10,
				217,
				36
			)
		else
			place(quests, -100, 0, 90, 32)
		end
		for i, m in state.merchants do
			local here = m.id == v.id
			local b = button(tabs, m.title, if here then Style.ACCENT else nil, function()
				picked, scrolled = nil, {}
				act("merchant", m.id)
			end)
			if phone then
				place(b, 90 + (i - 1) * 106, 0, 100, 40)
			else
				place(b, (i - 1) * 126, 0, 120, 32)
			end
		end
		hint = `{v.name}: "{v.description}"`
		restockAt = os.clock() + v.restockIn
		local chosen: any, selling = nil, false
		local buys = if not phone
			then list("buy", "For sale", 18, LIST_W)
			elseif page == "buy" then list("buy", "", 18, LIST_W)
			else nil
		for _, o in if buys then v.offers else {} do
			local key = "buy" .. o.index
			local line = if o.rank
				then `Unlocks at trust level {o.rank}`
				elseif o.quantity == 0 then "Sold out"
				else `{o.quantity} left  ·  {o.stats}`
			row(buys :: any, key, o, line, tostring(o.price), o.blocked ~= nil)
			if isPicked(key) then
				chosen = o
			end
		end
		local sells = if not phone
			then list("sell", "What they buy from you", 30 + LIST_W, LIST_W)
			elseif page == "sell" then list("sell", "", 18, LIST_W)
			else nil
		for _, s in if sells then v.sell else {} do
			row(sells :: any, s.uid, s, (if s.inUse then "In use  ·  " else "") .. s.stats, "+" .. s.price)
			if isPicked(s.uid) then
				chosen, selling = s, true
			end
		end
		if sells and #v.sell == 0 then
			local none = text(sells, "You have nothing they want.", 15, Style.DIM)
			none.TextXAlignment = Enum.TextXAlignment.Center
		end
		local f, y = detail(chosen, "Pick something to buy or sell.")
		local p = picked
		if not chosen or not p then
			return
		end
		if selling then
			p.amount = math.min(p.amount, chosen.quantity)
			local price = chosen.price
			if p.amount < chosen.quantity then
				-- only stacks can be split, and stacks don't wear
				local item: any = { uid = "", templateId = chosen.templateId, rarity = chosen.rarity }
				price = Merchant.sellPrice(v.id, item, p.amount, Db.stalls.merchant) or 0
			end
			if chosen.quantity > 1 then
				stepper(f, y, chosen.quantity)
			end
			if chosen.inUse then
				local warn = text(f, "You are wearing or carrying this.", 14, Style.GOLD)
				place(warn, 14, y + 44, DETAIL_W - 28, 20)
			end
			wide(
				f,
				y + 70,
				if price > 0 then `Sell for {gold(price)}` else "Too few to be worth anything",
				GREEN,
				if price > 0
					then function()
						act("sell", v.id, chosen.uid, p.amount, price)
					end
					else nil
			)
		elseif chosen.blocked then
			wide(f, y + 70, TownModel.explain(chosen.blocked), nil, nil)
		else
			p.amount = math.clamp(p.amount, 1, chosen.most)
			if chosen.most > 1 then
				stepper(f, y, chosen.most)
			end
			wide(f, y + 70, `Buy for {gold(chosen.price * p.amount)}`, Style.ACCENT, function()
				act("buy", v.id, v.period, chosen.index, p.amount, chosen.price * p.amount)
			end)
		end
	end

	local function drawSmith()
		hint = "Gear wears with every blow. Worn out, it is half as good until it is repaired."
		if state.repairAll > 0 then
			local cost = state.repairAll
			local b = button(tabs, `Repair everything for {gold(cost)}`, GREEN, function()
				act("repairAll", cost)
			end)
			place(b, 0, 0, if phone then 268 else 290, if phone then 40 else 32)
		end
		local chosen: any = nil
		local all = list("smith", "What the smith can work on", 18, if phone then LIST_W else LIST_W * 2 + 12)
		for _, it in state.view do
			local bits = `Condition {math.ceil(it.condition * 100)}%`
			row(all, it.uid, it, (if it.inUse then "In use  ·  " else "") .. bits, "")
			if isPicked(it.uid) then
				chosen = it
			end
		end
		local f, y = detail(
			chosen,
			if #state.view == 0
				then "Nothing you own needs the smith now."
				else "Pick something to repair or improve."
		)
		if not chosen then
			return
		end
		local scroll = Instance.new("ScrollingFrame")
		place(scroll, 0, y, DETAIL_W, HEIGHT - TOP - FOOT - y - 8)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 5
		scroll.CanvasSize = UDim2.fromOffset(0, (#chosen.options + 1) * 48)
		scroll.Parent = f
		-- the repair button keeps its place once it is done, so a second press can't buy an improvement
		local first = 0
		if chosen.options[1].kind ~= "repair" then
			wide(scroll :: any, 0, "In good repair", nil, nil).TextSize = 14
			first = 1
		end
		for i, o in chosen.options do
			wide(
				scroll :: any,
				(i - 1 + first) * 48,
				`{o.label}\n{gold(o.cost)}`,
				if o.kind == "repair" then GREEN else Style.ACCENT,
				if o.affordable
					then function()
						act("smith", chosen.uid, o.kind, o.affix, o.cost)
					end
					else nil
			).TextSize =
				14
		end
	end

	local function drawCrafter()
		hint = "Materials come from the dungeon, or from the market."
		local chosen: any = nil
		local all = list("craft", "Recipes", 18, if phone then LIST_W else LIST_W * 2 + 12)
		for _, r in state.view do
			local bits = {}
			for _, input in r.inputs do
				table.insert(bits, `{input.need} {input.name}`)
			end
			row(all, r.id, r, table.concat(bits, ", "), tostring(r.gold), r.blocked ~= nil)
			if isPicked(r.id) then
				chosen = r
			end
		end
		local f, y = detail(chosen, "Pick something to make.")
		local p = picked
		if not chosen or not p then
			return
		end
		p.amount = math.clamp(p.amount, 1, math.max(1, chosen.most))
		for i, input in chosen.inputs do
			local enough = input.have >= input.need * p.amount
			local l = text(
				f,
				`{input.name}  {input.have} of {input.need * p.amount}`,
				15,
				if enough then Style.STAMINA else Style.HEALTH
			)
			place(l, 14, y - 68 + i * 20, DETAIL_W - 28, 20)
		end
		if chosen.blocked then
			wide(f, y + 74, TownModel.explain(chosen.blocked), nil, nil)
			return
		end
		if chosen.most > 1 then
			stepper(f, y + 30, chosen.most)
		end
		wide(
			f,
			y + 74,
			`Make {chosen.quantity * p.amount} for {gold(chosen.gold * p.amount)}`,
			Style.ACCENT,
			function()
				act("craft", chosen.id, p.amount)
			end
		)
	end

	local function thing(parent: Instance, it: any?, empty: string, hintText: string): TextButton
		local b = button(parent, if it then "" else empty, Style.SLOT, nil)
		b.TextSize = 11
		if it then
			b.AutoButtonColor = true
			Tooltip.tap(b, function()
				Audio.play("ui_click")
				act("use", (it :: any).uid)
			end)
			ItemIcon.create(b, it, it.rotated)
			Tooltip.attach(b, function()
				return it.tooltip .. "\n" .. hintText
			end, Color3.fromHex(it.color))
		end
		return b
	end

	local function drawStash()
		local v = state.view
		local controls = button(tabs, "Controls", nil, function()
			show(false)
			Hud.openControls()
		end)
		local build = button(tabs, "Abilities", GREEN, function()
			act("build")
		end)
		build.TextSize = 15
		local who = ""
		for _, c in v.classes do
			if c.selected then
				who = `{c.name}, level {c.level}`
			end
		end
		if phone then
			page = if page == "worn" then page else "all"
			pages({ { id = "all", label = "Stash" }, { id = "worn", label = "Worn" } }, tabs, 0, 0, 86, 40)
			place(build, 196, 0, 96, 40)
			place(controls, 298, 0, 90, 40)
		else
			place(controls, 0, 0, 70, 32)
			place(build, 448, 0, 80, 32)
			place(text(tabs, who, 16), 86, -4, 350, 20)
			place(text(tabs, "Change class at the Class Book in the village", 13, Style.DIM), 86, 17, 350, 18)
		end
		local over = #v.overflow
		hint = if over > 0
			then `{over} things don't fit in your stash. Sell something at the market before your next raid.`
			elseif
				v.kit
			then "No weapon: you will be lent a worn kit for the raid. What you wear goes with you, the rest is safe here."
			else "What you wear goes into the dungeon with you. The rest is safe here."
		-- on a phone the gear and the stash take turns, with the belt beside the gear
		if not phone or page == "worn" then
			local left, slot, stepX = 40, SLOT, SLOT + 4
			if phone then
				left, slot, stepX = 200, 48, 52
			end
			place(
				text(body, if phone then `{who}  ·  Goes with you` else "Goes with you", 14, Style.DIM),
				if phone then left else 20,
				TOP - 14,
				300,
				18
			)
			for _, s in InventoryUi.LAYOUT do
				local id: string, label: string, col: number, line: number =
					s[1] :: any, s[2] :: any, s[3] :: any, s[4] :: any
				local b = thing(body, v.equipped[id], label, "Click to take off")
				place(b, left + col * stepX, TOP + 8 + line * slot, slot - 4, slot - 4)
			end
			for i = 1, 5 do
				local b = thing(body, v.belt[i] or nil, "Belt " .. i, "Click to take off the belt")
				if phone then
					place(b, left + 3 * stepX + 24, TOP + 8 + (i - 1) * slot, 44, 44)
				else
					place(b, 18 + (i - 1) * 48, TOP + 8 + 6 * SLOT + 4, 44, 44)
				end
			end
		end
		if phone and page == "worn" then
			return
		end

		local x0 = WIDTH - 18 - v.stash.w * CELL
		local kept = text(
			body,
			(if phone then who .. "  ·  " else "")
				.. (if #v.keys > 0 then `Stash  ·  {#v.keys} keys on your ring` else "Stash"),
			14,
			Style.DIM
		)
		place(kept, x0 + 2, TOP - 14, 400, 18)
		local area = Instance.new("Frame")
		area.BackgroundColor3 = Style.WELL
		area.BorderSizePixel = 0
		place(area, x0, TOP + 8, v.stash.w * CELL, v.stash.h * CELL)
		area.Parent = body
		if phone then -- more rows than fit
			local scroll = Instance.new("ScrollingFrame")
			place(scroll, x0, TOP + 8, v.stash.w * CELL + 8, HEIGHT - TOP - FOOT)
			scroll.BackgroundTransparency, scroll.BorderSizePixel = 1, 0
			scroll.ScrollBarThickness = 5
			scroll.CanvasSize = UDim2.fromOffset(0, v.stash.h * CELL)
			scroll.ScrollingDirection = Enum.ScrollingDirection.Y
			scroll.Parent = body
			scroll.CanvasPosition = scrolled.stash or Vector2.zero
			scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				scrolled.stash = scroll.CanvasPosition
			end)
			area.Position = UDim2.new()
			area.Parent = scroll
		end
		Style.round(area, 8)
		for y = 0, v.stash.h - 1 do
			for x = 0, v.stash.w - 1 do
				local cell = Instance.new("Frame")
				cell.BackgroundColor3 = Style.SLOT
				cell.BackgroundTransparency = 0.5
				cell.BorderSizePixel = 0
				place(cell, x * CELL + 1, y * CELL + 1, CELL - 2, CELL - 2)
				cell.Parent = area
				Style.round(cell, 6)
			end
		end
		for _, it in v.stash.items do
			local what = if it.slot
				then "Goes with you  ·  Click to leave it here"
				elseif it.usable then "Click to take it along"
				else "Stays in the stash"
			local b = thing(area, it, "", what)
			b.BackgroundTransparency = 1
			b.ZIndex = 2
			place(b, (it.x - 1) * CELL, (it.y - 1) * CELL, it.w * CELL, it.h * CELL)
			if it.slot then
				Style.outline(b, Style.ACTIVE, 3)
			end
		end
	end

	local DRAW: { [string]: () -> () } =
		{ merchant = drawMerchant, smith = drawSmith, crafter = drawCrafter, stash = drawStash }

	local noteUntil = 0
	Screen.watch(function()
		measure()
		window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
		place(foot, 18, HEIGHT - (if phone then 24 else 30), WIDTH - 36, 20)
		if state and window.Visible then
			draw()
		end
	end)
	function draw()
		title.Visible = not phone or state.stall == "smith" or state.stall == "crafter"
		-- beside Roblox's menu button on a phone
		local left = Screen.headerLeft()
		if phone then
			place(title, left, 8, 100, 40)
			place(tabs, if title.Visible then left + 104 else left, 8, 400, 40)
			place(purse, WIDTH - 176, 8, 112, 40)
		else
			place(title, 18, 12, 180, 32)
			place(tabs, 200, 12, 430, 32)
			place(purse, 640, 12, 190, 32)
		end
		Tooltip.hide()
		clear(body)
		clear(tabs)
		title.Text = TITLES[state.stall]
		purse.Text = gold(state.gold)
		DRAW[state.stall]()
		if os.clock() >= noteUntil then
			foot.Text, foot.TextColor3 = hint, Style.DIM
		end
	end

	Net.get("TownState").OnClientEvent:Connect(function(s: any)
		if s.stall == "build" or s.stall == "quests" or s.stall == "classes" then
			if s.show then
				show(false) -- client/BuildUi, QuestUi or ClassUi takes over
			end
			return
		end
		if s.show then
			picked, scrolled, page = nil, {}, ""
			noteUntil = 0
			openedAt = if s.stall ~= "stash" then where() else nil
		elseif not window.Visible then
			return
		end
		if not s.show and state and s.gold ~= state.gold then
			Audio.play("coins") -- bought, sold or paid for something
		end
		state = s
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
			task.delay(4.1, function()
				if os.clock() >= noteUntil then
					foot.Text, foot.TextColor3 = hint, Style.DIM
				end
			end)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			if window.Visible and state then
				local from, at = openedAt, where()
				if from and at and (at - from).Magnitude > 14 then
					show(false) -- walked away
				elseif state.stall == "merchant" and os.clock() > restockAt + 1 then
					restockAt = math.huge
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
	Hud.openStash = function()
		act("stash")
	end
end

return StallUi
