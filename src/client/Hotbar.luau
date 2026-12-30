--!strict
-- The hotbar along the bottom of the screen (D-029): four ability slots and the ultimate on
-- Q E R Z X, then the potion belt on 1-5. Slots show their key; abilities and belt contents fill in
-- once those systems are wired (partner tasks K-12 and K-14). On touch, slots are tapped instead: the
-- abilities lie around the Attack button and the belt beside them (TouchLayout).
-- Other code fills a slot with Hotbar.set(kind, index, info) and hears presses with Hotbar.pressed.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Screen = require(script.Parent:WaitForChild("Screen"))

local Keys = require(script.Parent.Keys)
local Look = require(script.Parent:WaitForChild("Look"))
local TouchLayout = require(script.Parent:WaitForChild("TouchLayout"))
local Hotbar = {}

local Style = require(script.Parent:WaitForChild("Style"))
local FONT = Style.FONT
local INK = Style.INK
local SLOT = 52
local GAP = 6

export type SlotInfo = { name: string, icon: string?, count: number? }

-- Keybinds action ids for each slot; the keys themselves come from the Controls menu (Keys).
local ABILITY_ACTIONS = { "ability1", "ability2", "ability3", "ability4", "ultimate" }
local BELT_ACTIONS = { "belt1", "belt2", "belt3", "belt4", "belt5" }
local ABILITY_LABELS = { "Q", "E", "R", "Z", "X" }

type Slot = {
	frame: TextButton,
	key: TextLabel,
	name: TextLabel,
	count: TextLabel,
	info: SlotInfo?,
	shade: Frame, -- covers the part of the slot that is still on cooldown or not charged
	timer: TextLabel,
	stroke: UIStroke,
	idle: Color3, -- the stroke when nothing is active
	corners: { UICorner },
}
local slots: { [string]: { Slot } } = { ability = {}, belt = {} }

-- Called with ("ability" | "belt", index 1-5) when a slot is used by key or tap.
Hotbar.pressed = nil :: ((string, number) -> ())?

local function makeSlot(parent: Instance, x: number, key: string, ultimate: boolean): Slot
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = true
	b.Size = UDim2.fromOffset(SLOT, SLOT)
	b.Position = UDim2.fromOffset(x, 0)
	b.BackgroundColor3 = Style.WELL
	b.BackgroundTransparency = 0.12
	b.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = if ultimate then Style.GOLD else Style.LINE
	s.Thickness = if ultimate then 2 else 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	local k = Instance.new("TextLabel")
	k.BackgroundTransparency = 1
	k.Size = UDim2.fromOffset(16, 16)
	k.Position = UDim2.fromOffset(3, 2)
	k.Font = FONT
	k.TextSize = 13
	k.TextColor3 = Style.GOLD
	k.Text = key
	k.Parent = b
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, -6, 0, 28)
	name.Position = UDim2.new(0, 3, 0.5, -10)
	name.Font = FONT
	name.TextScaled = true
	name.TextWrapped = true
	name.TextColor3 = INK
	name.Text = ""
	name.Parent = b
	local count = Instance.new("TextLabel")
	count.BackgroundTransparency = 1
	count.Size = UDim2.fromOffset(20, 14)
	count.Position = UDim2.new(1, -23, 0, 3) -- opposite the key, clear of the name
	count.Font = FONT
	count.TextSize = 13
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.TextColor3 = INK
	count.Text = ""
	count.Parent = b
	local shade = Instance.new("Frame")
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 0)
	shade.ZIndex = 2
	shade.Parent = b
	local c2 = c:Clone()
	c2.Parent = shade
	local timer = Instance.new("TextLabel")
	timer.BackgroundTransparency = 1
	timer.Size = UDim2.fromScale(1, 1)
	timer.Font = FONT
	timer.TextSize = 20
	timer.TextColor3 = INK
	timer.TextStrokeTransparency = 0.4
	timer.Text = ""
	timer.ZIndex = 3
	timer.Parent = b
	b.Parent = parent
	return {
		frame = b,
		key = k,
		name = name,
		count = count,
		info = nil,
		shade = shade,
		timer = timer,
		stroke = s,
		idle = s.Color,
		corners = { c, c2 },
	}
end

-- On touch an empty slot is only in the way, so it stays hidden until something fills it.
local function showSlot(slot: Slot)
	slot.frame.Visible = slot.info ~= nil or not Screen.touch()
end

-- Fill or empty a slot.
function Hotbar.set(kind: string, index: number, info: SlotInfo?)
	local slot = slots[kind] and slots[kind][index]
	if not slot then
		return
	end
	slot.info = info
	slot.name.Text = if info then info.name else ""
	slot.count.Text = if info and info.count and info.count > 1 then tostring(info.count) else ""
	showSlot(slot)
end

-- Show how far a slot is from ready: `wait` is the share still covered (0 to 1), `text` goes over it, and
-- `on` lights the border while the ability is active.
function Hotbar.progress(kind: string, index: number, wait: number, text: string, on: boolean)
	local slot = slots[kind] and slots[kind][index]
	if not slot then
		return
	end
	-- a round slot is covered whole while it waits: a part of it would stick out at the corners
	local round = kind == "ability" and Screen.touch()
	slot.shade.Size = UDim2.fromScale(1, if round and wait > 0 then 1 else math.clamp(wait, 0, 1))
	if slot.timer.Text ~= text then
		slot.timer.Text = text
	end
	slot.name.TextTransparency = if text ~= "" then 1 else 0 -- the number takes its place
	slot.stroke.Color = if on then Style.ACTIVE else slot.idle
end

local function press(kind: string, index: number)
	if Hotbar.pressed then
		Hotbar.pressed(kind, index)
	end
end

local bar: Frame
local SLOT_SIZE = UDim2.fromOffset(SLOT, SLOT)

-- One row at the bottom of the screen, or each slot at its own spot on a touch screen.
function Hotbar.arrange(spots: { [string]: TouchLayout.Spot }?)
	local step = SLOT + GAP
	bar.Size = if spots then UDim2.fromScale(1, 1) else UDim2.fromOffset(10 * step - GAP + 18, SLOT)
	bar.Position = UDim2.new(0.5, 0, 1, if spots then 0 else -34) -- the keyboard hint sits below
	for kind, list in slots do
		for i, slot in list do
			local spot = spots and spots[kind .. i]
			local frame = slot.frame
			slot.key.Visible = spot == nil
			if spot then
				frame.AnchorPoint = Vector2.new(0.5, 0.5)
				frame.Position = UDim2.new(1, spot.x, 1, spot.y)
				frame.Size = UDim2.fromOffset(spot.size, spot.size)
			else
				frame.AnchorPoint = Vector2.zero
				-- a wider gap between abilities and belt
				frame.Position =
					UDim2.fromOffset((i - 1) * step + (if kind == "belt" then 5 * step + 18 else 0), 0)
				frame.Size = SLOT_SIZE
			end
			for _, corner in slot.corners do
				corner.CornerRadius = if spot and kind == "ability" then UDim.new(1, 0) else UDim.new(0, 10)
			end
			showSlot(slot)
		end
	end
end

function Hotbar.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterHotbar"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Parent = gui
	for i = 1, 5 do
		local slot = makeSlot(bar, 0, ABILITY_LABELS[i], i == 5)
		slot.frame.Activated:Connect(function()
			press("ability", i)
		end)
		Look.attach(slot.frame)
		slots.ability[i] = slot
	end
	for i = 1, 5 do
		local slot = makeSlot(bar, 0, tostring(i), false)
		slot.frame.Activated:Connect(function()
			press("belt", i)
		end)
		slots.belt[i] = slot
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or player:GetAttribute("UiOpen") or Keys.capturing then
			return
		end
		local action = Keys.actionFor(input)
		if action == nil then
			return
		end
		local a = table.find(ABILITY_ACTIONS, action)
		if a then
			press("ability", a)
			return
		end
		local b = table.find(BELT_ACTIONS, action)
		if b then
			press("belt", b)
		end
	end)
	-- slot corners show the current keys
	Keys.watch(function()
		for i, slot in slots.ability do
			slot.key.Text = Keys.label(ABILITY_ACTIONS[i])
		end
		for i, slot in slots.belt do
			slot.key.Text = Keys.label(BELT_ACTIONS[i])
		end
	end)
	Hotbar.arrange(nil) -- TouchControls has the spots for a touch screen
	-- only in the dungeon, and not over an open window
	local function place()
		bar.Visible = player:GetAttribute("Place") ~= "town" and player:GetAttribute("UiOpen") ~= true
	end
	player:GetAttributeChangedSignal("Place"):Connect(place)
	player:GetAttributeChangedSignal("UiOpen"):Connect(place)
	place()
end

return Hotbar
