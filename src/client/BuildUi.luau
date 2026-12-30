--!strict
-- The build window in the village (T-058): which abilities are on the bar, a new one to choose every few levels, and
-- talents. TownService decides everything and closes this outside the village; the window draws the state it sends.
-- Bar changes are free and go at once. Talents are tried out first and paid for together with Apply.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HubModel = require(Shared.Core.HubModel)
local Net = require(Shared.Net)
local Audio = require(Shared.Audio)
local Hud = require(script.Parent:WaitForChild("Hud"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local BuildUi = {}

local WIDTH, HEIGHT = 980, 540
local TOP = 62 -- under the title
local FOOT = 56
local SIDE_W = 290 -- what is picked, on the right
local COLUMNS = 4 -- of ability cards
local phone = false

local function measure()
	phone = Screen.phone()
	if phone then
		WIDTH, HEIGHT, SIDE_W, COLUMNS = Screen.PHONE.X, Screen.PHONE.Y, 262, 3
	else
		WIDTH, HEIGHT, SIDE_W, COLUMNS = 980, 540, 290, 4
	end
end

local GREEN = Color3.fromRGB(64, 160, 104)
local ACTIONS = { "ability1", "ability2", "ability3", "ability4", "ultimate" }

local player = Players.LocalPlayer

local function act(...: any)
	Net.get("TownAction"):FireServer(...)
end

local function place(o: GuiObject, x: number, y: number, w: number, h: number)
	o.Position, o.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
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

local function wrapped(parent: Instance, s: string, size: number, color: Color3?): TextLabel
	local l = text(parent, s, size, color)
	l.TextWrapped = true
	l.TextYAlignment = Enum.TextYAlignment.Top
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

local function clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function key(slot: number): string
	return if Screen.touch() then tostring(slot) else Keys.label(ACTIONS[slot])
end

local function plural(n: number, one: string): string
	return if n == 1 then `1 {one}` else `{n} {one}s`
end

function BuildUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterBuild"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 11
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local window = Instance.new("Frame")
	window.Name = "Build"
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
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Parent = window
	local purse = text(window, "", 18, Style.GOLD)
	purse.TextXAlignment = Enum.TextXAlignment.Right
	Widgets.close(window, function()
		return if Screen.phone() then Screen.PHONE.X else 980
	end, function()
		show(false)
	end)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = window
	local foot = text(window, "", 14, Style.DIM)
	foot.TextWrapped = true

	local view: HubModel.BuildView? = nil
	local tab = "abilities"
	local picked: string? = nil
	local sure = false -- asked once whether to learn the picked ability for good
	local draft: { [string]: boolean } = {}
	local saved = "" -- the talents the draft started from
	local scrolledTo = Vector2.zero
	local cardsAt = Vector2.zero
	local hint, noteUntil = "", 0
	local draw: () -> ()

	local function note(s: string)
		foot.Text, foot.TextColor3 = s, Style.GOLD
		noteUntil = os.clock() + 4
		task.delay(4.1, function()
			if os.clock() >= noteUntil then
				foot.Text, foot.TextColor3 = hint, Style.DIM
			end
		end)
	end

	local function talents(v: HubModel.BuildView): { HubModel.TalentView }
		local out = table.clone(v.passives)
		for _, a in v.abilities do
			table.move(a.talents, 1, #a.talents, #out + 1, out)
		end
		return out
	end

	local function resetDraft(v: HubModel.BuildView)
		draft = {}
		for _, t in talents(v) do
			if t.taken then
				draft[t.id] = true
			end
		end
	end

	local function spent(): number
		local n = 0
		for _ in draft do
			n += 1
		end
		return n
	end

	-- Abilities ----------------------------------------------------------------------------------------

	-- Put an ability in a slot; whatever was there goes to where this one was.
	local function put(v: HubModel.BuildView, a: HubModel.AbilityView, slot: number)
		local bar: { string }, ultimate = {}, nil
		for _, other in v.abilities do
			if other.slot == 5 then
				ultimate = other.id
			elseif other.slot then
				bar[other.slot] = other.id
			end
		end
		if a.ultimate then
			ultimate = a.id
		else
			local from, there = a.slot, bar[slot]
			bar[slot] = a.id
			if from and there then
				bar[from] = there
			end
		end
		act("abilities", bar, ultimate)
	end

	local function abilityCard(
		parent: Instance,
		v: HubModel.BuildView,
		a: HubModel.AbilityView,
		x: number,
		y: number,
		W: number
	)
		local H = 84
		local b = button(parent, "", if a.known then Style.SLOT else Style.WELL, function()
			picked, sure = a.id, false
			draw()
		end)
		place(b, x, y, W, H)
		if picked == a.id then
			Style.outline(b, Style.ACCENT, 3)
		elseif a.slot then
			Style.outline(b, Style.ACTIVE, 2)
		end
		local name = wrapped(b, a.name, 15, if a.known then Style.INK else Style.DIM)
		place(name, 10, 8, W - 46, 34)
		local under, color = "", Style.DIM
		if a.slot then
			under, color = "On your bar", Style.ACTIVE
		elseif a.known then
			under = "Known"
		elseif v.choices > 0 then
			under, color = "You can learn this", Style.GOLD
		else
			under = "Not learned"
		end
		place(text(b, under, 12, color), 10, H - 20, W - 20, 14)
		if a.slot then
			local k = text(b, key(a.slot), 15, Style.PANEL)
			k.BackgroundTransparency, k.BackgroundColor3 = 0, Style.ACTIVE
			k.TextXAlignment = Enum.TextXAlignment.Center
			place(k, W - 32, 8, 24, 22)
			Style.round(k, 6)
		end
	end

	local function side(): Frame
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Style.WELL
		f.BorderSizePixel = 0
		place(f, WIDTH - 18 - SIDE_W, TOP, SIDE_W, HEIGHT - TOP - 18)
		f.Parent = body
		Style.round(f, 12)
		return f
	end

	local function drawAbilities(v: HubModel.BuildView)
		hint = if v.nextChoice and v.choices == 0
			then `Swapping is free in the village. You choose your next new ability at level {v.nextChoice}.`
			else "Swapping is free in the village. You can't change anything in the dungeon."
		local banner = text(
			body,
			if v.choices > 0
				then `You can learn {if v.choices == 1 then "a new ability" else v.choices .. " new abilities"}. Pick one that isn't learned yet.`
				else "Pick an ability to see what it does or to put it on your bar.",
			16,
			if v.choices > 0 then Style.GOLD else Style.DIM
		)
		banner.TextSize = if phone then 14 else 16
		place(banner, 20, TOP - 4, WIDTH - SIDE_W - 50, 22)

		local chosen: HubModel.AbilityView? = nil
		local n = { 0, 0 }
		-- on a phone the cards scroll
		local cards: Instance, x0, y0, step = body, 18, TOP + 24, 160
		local plain = 0
		for _, a in v.abilities do
			plain += if a.ultimate then 0 else 1
		end
		local ultimatesAt = if phone then math.ceil(plain / COLUMNS) * 94 + 28 else 224
		if phone then
			local s = Instance.new("ScrollingFrame")
			place(s, 18, TOP + 22, WIDTH - SIDE_W - 46, HEIGHT - FOOT - TOP - 20)
			s.BackgroundTransparency, s.BorderSizePixel, s.ScrollBarThickness = 1, 0, 5
			s.ScrollingDirection = Enum.ScrollingDirection.Y
			s.CanvasSize =
				UDim2.fromOffset(0, ultimatesAt + 28 + math.ceil((#v.abilities - plain) / COLUMNS) * 94)
			s.Parent = body
			s.CanvasPosition = cardsAt
			s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				cardsAt = s.CanvasPosition
			end)
			cards, x0, y0, step = s, 3, 0, 135
		end
		place(text(cards, "Abilities", 14, Style.DIM), x0 + 2, y0, 300, 18)
		place(text(cards, "Ultimates", 14, Style.DIM), x0 + 2, y0 + ultimatesAt, 300, 18)
		for _, a in v.abilities do
			if a.id == picked then
				chosen = a
			end
			local kind = if a.ultimate then 2 else 1
			local i = n[kind]
			n[kind] += 1
			local y = y0 + 24 + (if a.ultimate then ultimatesAt else 0) + (i // COLUMNS) * 94
			abilityCard(cards, v, a, x0 + (i % COLUMNS) * step, y, step - 10)
		end

		local f = side()
		if not chosen then
			local l = wrapped(f, "Pick an ability on the left.", 15, Style.DIM)
			l.TextXAlignment, l.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
			l.Size = UDim2.fromScale(1, 1)
			return
		end
		local a = chosen
		local name = text(f, a.name, 20)
		name.Font = Style.TITLE_FONT
		place(name, 16, 12, SIDE_W - 32, 26)
		local costs = if a.ultimate
			then "Ultimate, charged by fighting"
			else `{a.cost} {a.resource}, {a.cooldown} s to recover`
		place(text(f, costs, 14, Style.GOLD), 16, 40, SIDE_W - 32, 18)
		-- on a phone the talents are only on their own tab
		place(wrapped(f, a.description, 15, Style.INK), 16, 66, SIDE_W - 32, if phone then 164 else 140)
		if not phone then
			place(text(f, "Talents for it", 14, Style.DIM), 16, 212, SIDE_W - 32, 18)
			for i, t in a.talents do
				local y = 234 + (i - 1) * 66
				local color = if t.taken then Style.ACTIVE else Style.INK
				place(text(f, t.name, 14, color), 16, y, SIDE_W - 32, 16)
				place(wrapped(f, t.description, 13, Style.DIM), 16, y + 17, SIDE_W - 32, 46)
			end
		end
		local y = HEIGHT - TOP - 18 - 86
		if a.known and a.ultimate then
			local on = a.slot ~= nil
			place(
				button(
					f,
					if on then "On your bar" else `Put it on {key(5)}`,
					if on then nil else Style.ACCENT,
					if on
						then nil
						else function()
							put(v, a, 5)
						end
				),
				16,
				y + 28,
				SIDE_W - 32,
				44
			)
		elseif a.known then
			place(text(f, "Put it on", 14, Style.DIM), 16, y + 4, SIDE_W - 32, 18)
			for slot = 1, 4 do
				local here = a.slot == slot
				local b = button(
					f,
					key(slot),
					if here then Style.ACTIVE else Style.ACCENT,
					if here
						then nil
						else function()
							put(v, a, slot)
						end
				)
				b.TextSize = 18
				if here then
					b.TextColor3 = Style.PANEL
				end
				local each = (SIDE_W - 26) // 4
				place(b, 16 + (slot - 1) * each, y + 28, each - 6, 44)
			end
		elseif v.choices > 0 then
			if sure then
				local l = text(f, "This choice is for good.", 14, Style.GOLD)
				place(l, 16, y + 4, SIDE_W - 32, 18)
			end
			place(
				button(
					f,
					if sure then "Yes, learn it" else "Learn it",
					if sure then GREEN else Style.ACCENT,
					function()
						if sure then
							sure = false
							act("learn", a.id)
						else
							sure = true
							draw()
						end
					end
				),
				16,
				y + 28,
				SIDE_W - 32,
				44
			)
		else
			local later = if v.nextChoice
				then `Next choice at level {v.nextChoice}`
				else "You have made all your choices"
			place(button(f, later, nil, nil), 16, y + 28, SIDE_W - 32, 44)
		end
	end

	-- Talents ------------------------------------------------------------------------------------------

	local function toggle(v: HubModel.BuildView, t: HubModel.TalentView, group: { HubModel.TalentView }?)
		if draft[t.id] then
			draft[t.id] = nil
		else
			for _, other in group or {} do
				draft[other.id] = nil -- one for each ability
			end
			if spent() >= v.points then
				note(
					if v.points == 0
						then "You get your first talent point at the next level."
						else "All your points are used. Take one back first."
				)
			else
				draft[t.id] = true
			end
		end
		draw()
	end

	local function drawTalents(v: HubModel.BuildView)
		local list = Instance.new("ScrollingFrame")
		place(list, 18, TOP, WIDTH - 36, HEIGHT - TOP - FOOT - 4)
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.ScrollBarThickness = 6
		list.Parent = body
		local W, H, nameW = 384, 68, 142
		if phone then
			W, H, nameW = 286, 84, 94
		end
		local y = 0

		local function card(
			t: HubModel.TalentView,
			x: number,
			at: number,
			open: boolean,
			group: { HubModel.TalentView }?
		)
			local on = draft[t.id] == true
			local b = button(
				list,
				"",
				if on then Style.ACCENT elseif open then Style.SLOT else Style.WELL,
				if open
					then function()
						toggle(v, t, group)
					end
					else nil
			)
			place(b, x, at, W, H)
			if t.taken and not on then
				Style.outline(b, Style.GOLD, 2) -- being taken back
			end
			local name = text(b, t.name, 15, if open then Style.INK else Style.DIM)
			place(name, 12, 7, W - 98, 17)
			local d = wrapped(b, t.description, 13, if on then Style.INK else Style.DIM)
			place(d, 12, 26, W - 24, H - 30)
			local mark = if on and not t.taken
				then "New"
				elseif on then "Taken"
				elseif t.taken then "Taken back"
				else ""
			local m = text(b, mark, 13, if on then Style.INK else Style.GOLD)
			m.TextXAlignment = Enum.TextXAlignment.Right
			place(m, W - 92, 7, 80, 17)
		end

		local function heading(s: string)
			place(text(list, s, 14, Style.DIM), 2, y, WIDTH - 60, 20)
			y += 24
		end
		local function abilityRow(a: HubModel.AbilityView)
			local name = wrapped(list, a.name, 16, if a.known then Style.INK else Style.DIM)
			name.TextYAlignment = Enum.TextYAlignment.Center
			name.TextSize = if phone then 14 else 16
			place(name, 2, y, nameW - 10, H)
			for i, t in a.talents do
				card(t, nameW + (i - 1) * (W + 8), y, a.known, a.talents)
			end
			y += H + 8
		end

		heading("Abilities you know. Each can have one talent.")
		for _, a in v.abilities do
			if a.known then
				abilityRow(a)
			end
		end
		y += 6
		heading("Always on")
		for i, t in v.passives do
			card(t, nameW + ((i - 1) % 2) * (W + 8), y + ((i - 1) // 2) * (H + 8), true)
		end
		y += math.ceil(#v.passives / 2) * (H + 8) + 6
		local locked = false
		for _, a in v.abilities do
			if not a.known then
				if not locked then
					locked = true
					heading("Learn these abilities first")
				end
				abilityRow(a)
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
		list.CanvasPosition = scrolledTo
		list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			scrolledTo = list.CanvasPosition
		end)

		-- what the change costs
		local back, changed = 0, false
		local want = {}
		for _, t in talents(v) do
			if draft[t.id] then
				table.insert(want, t.id)
			end
			if t.taken and not draft[t.id] then
				back += 1
			end
			changed = changed or t.taken ~= (draft[t.id] == true)
		end
		local cost = back * v.talentGold
		local left = v.points - spent()
		hint = if back > 0
			then `Taking back {plural(back, "talent")} costs {cost} gold. New ones are free.`
			else `You get a point every level. Taking a talent back costs {v.talentGold} gold.`
		local l = text(body, `{plural(left, "point")} left`, 18, if left > 0 then Style.GOLD else Style.DIM)
		l.TextXAlignment = Enum.TextXAlignment.Right
		place(l, WIDTH - 440, HEIGHT - FOOT + 10, 130, 36)
		place(
			button(
				body,
				"Undo",
				nil,
				if changed
					then function()
						resetDraft(v)
						draw()
					end
					else nil
			),
			WIDTH - 298,
			HEIGHT - FOOT + 10,
			80,
			36
		)
		local poor = cost > v.gold
		place(
			button(
				body,
				if poor then `You need {cost} gold` elseif cost > 0 then `Apply for {cost} gold` else "Apply",
				if changed and not poor then GREEN else nil,
				if changed and not poor
					then function()
						act("talents", want, cost)
					end
					else nil
			),
			WIDTH - 210,
			HEIGHT - FOOT + 10,
			192,
			36
		)
	end

	Screen.watch(function()
		measure()
		window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
		if view and window.Visible then
			draw()
		end
	end)
	function draw()
		local v = view
		if not v then
			return
		end
		local left = Screen.headerLeft() -- beside Roblox's menu button on a phone
		title.TextSize = if phone then 14 else 24
		title.TextWrapped = phone
		if phone then
			place(title, left, 6, 94, 44)
			place(tabs, left + 98, 8, 306, 40)
			place(purse, WIDTH - 168, 8, 106, 40)
		else
			place(title, 18, 12, 250, 32)
			place(tabs, 270, 12, 420, 32)
			place(purse, WIDTH - 270, 12, 200, 32)
		end
		-- beside the points and buttons of the talents, or the picked ability
		place(
			foot,
			18,
			HEIGHT - FOOT + 10,
			if phone then WIDTH - 462 + (if tab == "talents" then 0 else 150) else 500,
			36
		)
		clear(body)
		clear(tabs)
		title.Text = `{v.className}, level {v.level}`
		purse.Text = `{v.gold} gold`
		local free = v.points - spent()
		for i, t in
			{
				{ "abilities", if v.choices > 0 then `Abilities ({v.choices} new)` else "Abilities" },
				{ "talents", if free > 0 then `Talents ({plural(free, "point")})` else "Talents" },
			}
		do
			local b = button(tabs, t[2], if tab == t[1] then Style.ACCENT else nil, function()
				tab = t[1]
				draw()
			end)
			if phone then
				b.TextSize = 15
				place(b, (i - 1) * 150, 0, 144, 40)
			else
				place(b, (i - 1) * 188, 0, 180, 32)
			end
		end
		if tab == "talents" then
			drawTalents(v)
		else
			drawAbilities(v)
		end
		if os.clock() >= noteUntil then
			foot.Text, foot.TextColor3 = hint, Style.DIM
		end
	end

	Net.get("TownState").OnClientEvent:Connect(function(s: any)
		if s.stall ~= "build" then
			if s.show then
				show(false) -- another window took its place
			end
			return
		end
		if not (s.show or window.Visible) then
			return
		end
		local v: HubModel.BuildView = s.view
		local taken = { v.classId }
		for _, t in talents(v) do
			if t.taken then
				table.insert(taken, t.id)
			end
		end
		local now = table.concat(taken, " ")
		if s.show or now ~= saved then
			saved = now
			resetDraft(v)
		end
		if s.show then
			noteUntil, scrolledTo, sure = 0, Vector2.zero, false
			cardsAt = Vector2.zero
			picked = v.abilities[1].id
			tab = if v.choices == 0 and v.points > spent() then "talents" else "abilities"
		end
		view = v
		draw()
		if s.show then
			show(true)
		end
	end)

	-- the HUD's messages are behind the window, so repeat them in it
	Net.get("Notice").OnClientEvent:Connect(function(s: string)
		if window.Visible then
			note(s)
		end
	end)
	player:GetAttributeChangedSignal("Place"):Connect(function()
		if player:GetAttribute("Place") ~= "town" then
			show(false)
		end
	end)
end

return BuildUi
