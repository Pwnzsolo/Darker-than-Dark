--!strict
-- Parties and the dungeon queue on this client: the party window (from the party board), the questions that pop up
-- (an invitation, a ready check), the queue's strip at the top, and teammates' names in the raid. MatchService on
-- the server decides everything; this draws the state it sends and sends back what is pressed.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Hud = require(script.Parent:WaitForChild("Hud"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))

local PartyUi = {}

local player = Players.LocalPlayer
local GREEN = Color3.fromRGB(64, 160, 104)

type Row = { id: string, leader: number, members: { number }, open: boolean }
type State = {
	mine: Row?,
	leading: boolean,
	max: number,
	invites: { Row },
	board: { Row },
	check: string,
	checkLeft: number,
	ready: { [string]: boolean },
	names: { [string]: string },
	people: { number },
	queue: { name: string, parties: number, max: number, left: number, dungeon: string }?,
	going: string?, -- the dungeon the ready check is for
	open: boolean?,
}

local DOORS: { [string]: string } = { mansion = "Enter the mansion", cellar = "Beginner cellars" }

local function act(action: string, arg: any?)
	Net.get("PartyAction"):FireServer(action, arg)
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

local function button(parent: Instance, s: string, color: Color3?, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color or Style.SLOT
	b.BorderSizePixel = 0
	b.Font = Style.FONT
	b.TextSize = 16
	b.TextColor3 = Style.INK
	b.Text = s
	b.Parent = parent
	Style.round(b, 8)
	b.Activated:Connect(function()
		Audio.play("ui_click")
		onClick()
	end)
	return b
end

local function box(gui: ScreenGui, name: string, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = Style.PANEL
	f.BackgroundTransparency = 0.04
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = gui
	Style.round(f, 16)
	Style.outline(f)
	return f
end

-- A name with up to two buttons at its right end.
local function row(list: Instance, s: string, buttons: { { label: string, color: Color3?, click: () -> () } })
	local f = Instance.new("Frame")
	local tall = if Screen.touch() then 46 else 40
	f.Size = UDim2.new(1, -8, 0, tall)
	f.BackgroundColor3 = Style.WELL
	f.BorderSizePixel = 0
	f.LayoutOrder = #list:GetChildren()
	f.Parent = list
	Style.round(f, 8)
	local l = text(f, s, 16)
	l.Position = UDim2.fromOffset(12, 0)
	l.Size = UDim2.new(1, -20 - #buttons * 84, 1, 0)
	for i, b in buttons do
		local e = button(f, b.label, b.color, b.click)
		e.TextSize = 14
		e.Size = UDim2.fromOffset(78, tall - 10)
		e.Position = UDim2.new(1, -84 * (#buttons - i + 1), 0, 5)
	end
end

local function column(parent: Frame, x: number, w: number): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(x, 52)
	list.Size = UDim2.new(0, w, 1, -118)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder -- in the order they are added
	layout.Parent = list
	return list
end

local function heading(list: Instance, s: string)
	local l = text(list, s, 14, Style.DIM)
	l.Size = UDim2.new(1, -8, 0, 20)
	l.LayoutOrder = #list:GetChildren()
end

local function clear(list: Instance)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- Teammates' names and health over their heads, seen through walls, so a healer knows who needs help. Nobody else has
-- a name in the dungeon.
local function watchNames(gui: ScreenGui)
	local tags: { [Player]: BillboardGui } = {}
	local function strip(tag: BillboardGui, name: string, color: Color3): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Parent = tag
		Style.round(f, 3)
		return f
	end
	task.spawn(function()
		while true do
			task.wait(0.15)
			local party = player:GetAttribute("Party")
			for _, p in Players:GetPlayers() do
				local head = p.Character and p.Character:FindFirstChild("Head")
				local mate = p ~= player and party ~= nil and p:GetAttribute("Party") == party and head ~= nil
				local tag = tags[p]
				if mate and not tag then
					local new = Instance.new("BillboardGui")
					new.Name = "Teammate"
					new.Size = UDim2.fromOffset(140, 30)
					new.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
					new.AlwaysOnTop = true
					new.Parent = gui
					tag = new
					local l = text(new, p.DisplayName, 16, Style.ACTIVE)
					l.Size = UDim2.new(1, 0, 0, 20)
					l.TextXAlignment = Enum.TextXAlignment.Center
					l.TextStrokeTransparency = 0.5
					local back = strip(new, "Back", Style.WELL)
					back.Position, back.Size = UDim2.new(0.5, -40, 0, 22), UDim2.fromOffset(80, 6)
					local rest = strip(new, "Health", Style.HEALTH)
					rest.Parent = back
					local shield = strip(new, "Shield", Style.ACTIVE)
					shield.Parent = back
					tags[p] = new
				end
				if tag then
					local m, back = p.Character, tag:FindFirstChild("Back") :: any
					if mate and m and back then
						tag.Adornee = head :: BasePart
						local hum = m:FindFirstChildOfClass("Humanoid")
						local most = if hum then hum.MaxHealth else 100
						local hp = (m:GetAttribute("Health") :: number?) or most
						back.Health.Size = UDim2.fromScale(math.clamp(hp / most, 0, 1), 1)
						local shield = (m:GetAttribute("Shield") :: number?) or 0
						back.Shield.Size = UDim2.new(math.clamp(shield / most, 0, 1), 0, 0, 3)
					end
					tag.Enabled = mate
				end
			end
			for p, tag in tags do
				if not p.Parent then
					tag:Destroy()
					tags[p] = nil
				end
			end
		end
	end)
end

function PartyUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterParty"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	watchNames(gui)

	-- the window
	local window = box(gui, "Party", 660, 380)
	Screen.fit(window, 8)
	local title = text(window, "Party", 24)
	title.Font = Style.TITLE_FONT
	title.Position, title.Size = UDim2.fromOffset(18, 10), UDim2.fromOffset(300, 32)
	local function show(frame: Frame, on: boolean)
		if frame.Visible ~= on then
			frame.Visible = on
			Hud.windowsChanged()
		end
	end
	local close = button(window, "X", Style.CLOSE, function()
		show(window, false)
	end)
	Screen.watch(function()
		local side = Screen.closeSize(32)
		close.Size, close.Position =
			UDim2.fromOffset(side, side), UDim2.new(1, -side - 8, 0, if side > 32 then 6 else 10)
		title.Position = UDim2.fromOffset(if Screen.phone() then Screen.headerLeft(660, 380) else 18, 10)
	end)
	local left, right = column(window, 18, 306), column(window, 340, 306)
	local leave = button(window, "Leave party", nil, function()
		act("leave")
	end)
	leave.Size, leave.Position = UDim2.fromOffset(140, 40), UDim2.new(0, 18, 1, -54)
	local isOpen = false
	local open = button(window, "", nil, function()
		act("open", not isOpen)
	end)
	open.Size, open.Position = UDim2.fromOffset(160, 40), UDim2.new(0, 166, 1, -54)
	local quit = button(window, "Stop looking", Style.ACCENT, function()
		act("queue")
	end)
	quit.Size, quit.Position = UDim2.fromOffset(298, 40), UDim2.new(0, 340, 1, -54)
	local doors = {}
	local wide = 298 / #Db.dungeonRows
	for i, d in Db.dungeonRows do
		local b = button(window, DOORS[d.id] or d.name, if i == 1 then Style.ACCENT else GREEN, function()
			act("queue", d.id)
		end)
		b.Size = UDim2.fromOffset(wide - 4, 40)
		b.Position = UDim2.new(0, 340 + (i - 1) * (wide + 2), 1, -54)
		table.insert(doors, b)
	end

	-- the question
	local ask = box(gui, "Question", 420, 150)
	Screen.fit(ask, 8)
	local question = text(ask, "", 18)
	question.TextWrapped, question.TextXAlignment = true, Enum.TextXAlignment.Center
	question.Position, question.Size = UDim2.fromOffset(20, 14), UDim2.new(1, -40, 0, 64)
	local onAnswer: ((boolean) -> ())? = nil
	local function answer(yes: boolean)
		show(ask, false)
		if onAnswer then
			onAnswer(yes)
		end
	end
	local yes = button(ask, "Yes", GREEN, function()
		answer(true)
	end)
	yes.Size, yes.Position = UDim2.fromOffset(170, 44), UDim2.new(0.5, -180, 1, -58)
	local no = button(ask, "No", nil, function()
		answer(false)
	end)
	no.Size, no.Position = UDim2.fromOffset(170, 44), UDim2.new(0.5, 10, 1, -58)

	-- the queue
	local strip = box(gui, "Queue", 520, 44)
	strip.AnchorPoint = Vector2.new(0.5, 0)
	local waiting = text(strip, "", 16)
	waiting.Position, waiting.Size = UDim2.fromOffset(16, 0), UDim2.new(1, -110, 1, 0)
	local stop = button(strip, "Stop", nil, function()
		act("queue")
	end)
	stop.Size, stop.Position = UDim2.fromOffset(76, 36), UDim2.new(1, -82, 0, 4)
	Screen.watch(function()
		local touch = Screen.touch()
		strip.Position = UDim2.new(0.5, 0, 0, if Screen.phone() then 62 elseif touch then 100 else 48)
		stop.Visible = touch -- with a mouse the pointer is held; the dungeon's door does the same
	end)
	table.insert(Hud.windows, window)
	table.insert(Hud.windows, ask)

	local drawn = ""
	local asked: string? = nil -- the question already put to the player
	local function draw(s: State)
		local function name(id: number): string
			return s.names[tostring(id)] or "?"
		end
		local function leaderOf(r: Row): string
			return string.format("%s's party (%d of %d)", name(r.leader), #r.members, s.max)
		end
		clear(left)
		clear(right)
		local mine = s.mine
		local members = if mine then mine.members else { player.UserId }
		heading(left, string.format("Your party (%d of %d)", #members, s.max))
		for _, id in members do
			local extra = if mine and mine.leader == id then "  · leader" else ""
			if s.check == "waiting" then
				extra = if s.ready[tostring(id)] then "  · ready" else "  · …"
			end
			local buttons = {}
			if s.leading and id ~= player.UserId then
				table.insert(buttons, {
					label = "Remove",
					click = function()
						act("kick", id)
					end,
				})
			end
			row(left, name(id) .. extra, buttons :: any)
		end
		for _, r in s.invites do
			heading(right, "Invitation")
			row(right, leaderOf(r), {
				{
					label = "Join",
					color = GREEN,
					click = function()
						act("accept", r.id)
					end,
				},
				{
					label = "Decline",
					click = function()
						act("decline", r.id)
					end,
				} :: any,
			})
		end
		if (mine == nil or s.leading) and #members < s.max then
			heading(right, if #s.people > 0 then "In the village" else "Nobody else is free in the village.")
			for _, id in s.people do
				row(right, name(id), {
					{
						label = "Invite",
						color = Style.ACCENT,
						click = function()
							act("invite", id)
						end,
					},
				})
			end
		end
		if mine == nil and #s.board > 0 then
			heading(right, "Open parties")
			for _, r in s.board do
				row(right, leaderOf(r), {
					{
						label = "Join",
						color = GREEN,
						click = function()
							act("join", r.id)
						end,
					},
				})
			end
		end
		leave.Visible = mine ~= nil
		isOpen = mine ~= nil and mine.open
		open.Visible = mine == nil or s.leading
		open.Text = if isOpen then "Anyone can join" else "Friends only"
		quit.Visible = s.queue ~= nil
		for _, b in doors do
			b.Visible = s.queue == nil and (mine == nil or s.leading)
		end
	end

	local function put(key: string, words: string, yesText: string, onYesNo: (boolean) -> ())
		if asked ~= key then
			asked = key
			question.Text, yes.Text, onAnswer = words, yesText, onYesNo
			show(ask, true)
		end
	end

	Net.get("PartyState").OnClientEvent:Connect(function(s: State)
		local q = s.queue
		strip.Visible = q ~= nil
		if q then
			local parties = string.format("%s · %d of %d parties", q.name, q.parties, q.max)
			waiting.Text = if q.dungeon == "raid"
				then parties .. " · waiting for the last raid"
				elseif q.dungeon == "building" then parties .. " · preparing a new dungeon"
				else string.format("%s · starting in %d s", parties, q.left)
		end
		-- redraw only when something changed, or a press could land on a button that is just being replaced
		local now = HttpService:JSONEncode({
			s.mine or false,
			s.invites,
			s.board,
			s.check,
			s.ready,
			s.names,
			s.people,
			q ~= nil,
		} :: { any })
		if now ~= drawn then
			drawn = now
			draw(s)
		end
		if s.check == "waiting" and not s.ready[tostring(player.UserId)] then
			local mine = s.mine :: Row
			put(
				"ready " .. mine.id,
				`Your party is about to go to {s.going or "a dungeon"}. Ready?`,
				"Ready",
				function(ok)
					act("ready", ok)
				end
			)
		elseif s.invites[1] and not s.queue then
			local r = s.invites[1]
			local from = s.names[tostring(r.leader)] or "Someone"
			put("invite " .. r.id, from .. " invites you to their party.", "Join", function(ok)
				act(if ok then "accept" else "decline", r.id)
			end)
		else
			asked = nil
			show(ask, false)
		end
		if s.open then
			show(window, true)
		end
	end)

	player:GetAttributeChangedSignal("Place"):Connect(function()
		if player:GetAttribute("Place") ~= "town" then
			strip.Visible = false
			asked = nil
			show(window, false)
			show(ask, false)
		end
	end)
end

return PartyUi
