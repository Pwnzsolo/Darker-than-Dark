--!strict
-- The hotbar along the bottom of the screen (D-029): four ability slots and the ultimate on
-- Q E R Z X, then the potion belt on 1-5. Slots show their key; abilities and belt contents fill in
-- once those systems are wired (partner tasks K-12 and K-14). On touch, slots are tapped instead.
-- Other code fills a slot with Hotbar.set(kind, index, info) and hears presses with Hotbar.pressed.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Hotbar = {}

local FONT = Enum.Font.Merriweather
local INK = Color3.fromRGB(235, 225, 205)
local DIM = Color3.fromRGB(140, 130, 115)
local SLOT = 52
local GAP = 6

export type SlotInfo = { name: string, icon: string?, count: number?, cooldown: number? }

local ABILITY_KEYS = { Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.R, Enum.KeyCode.Z, Enum.KeyCode.X }
local BELT_KEYS =
	{ Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
local ABILITY_LABELS = { "Q", "E", "R", "Z", "X" }

type Slot = { frame: TextButton, name: TextLabel, count: TextLabel, info: SlotInfo? }
local slots: { [string]: { Slot } } = { ability = {}, belt = {} }

-- Called with ("ability" | "belt", index 1-5) when a slot is used by key or tap.
Hotbar.pressed = nil :: ((string, number) -> ())?

local function makeSlot(parent: Instance, x: number, key: string, ultimate: boolean): Slot
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = true
	b.Size = UDim2.fromOffset(SLOT, SLOT)
	b.Position = UDim2.fromOffset(x, 0)
	b.BackgroundColor3 = Color3.fromRGB(22, 20, 18)
	b.BackgroundTransparency = 0.25
	b.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = if ultimate then Color3.fromRGB(200, 160, 70) else Color3.fromRGB(90, 74, 54)
	s.Thickness = if ultimate then 2 else 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	local k = Instance.new("TextLabel")
	k.BackgroundTransparency = 1
	k.Size = UDim2.fromOffset(16, 16)
	k.Position = UDim2.fromOffset(3, 2)
	k.Font = FONT
	k.TextSize = 13
	k.TextColor3 = DIM
	k.Text = key
	k.Visible = UserInputService.KeyboardEnabled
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
	count.Position = UDim2.new(1, -22, 1, -16)
	count.Font = FONT
	count.TextSize = 13
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.TextColor3 = INK
	count.Text = ""
	count.Parent = b
	b.Parent = parent
	return { frame = b, name = name, count = count, info = nil }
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
end

local function press(kind: string, index: number)
	if Hotbar.pressed then
		Hotbar.pressed(kind, index)
	end
end

function Hotbar.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterHotbar"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	local width = 10 * SLOT + 9 * GAP + 18 -- a wider gap between abilities and belt
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Size = UDim2.fromOffset(width, SLOT)
	bar.Position = UDim2.new(0.5, 0, 1, -34)
	bar.Parent = gui
	for i = 1, 5 do
		local slot = makeSlot(bar, (i - 1) * (SLOT + GAP), ABILITY_LABELS[i], i == 5)
		slot.frame.Activated:Connect(function()
			press("ability", i)
		end)
		slots.ability[i] = slot
	end
	for i = 1, 5 do
		local slot = makeSlot(bar, 5 * (SLOT + GAP) + 18 + (i - 1) * (SLOT + GAP), tostring(i), false)
		slot.frame.Activated:Connect(function()
			press("belt", i)
		end)
		slots.belt[i] = slot
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or player:GetAttribute("UiOpen") then
			return
		end
		local a = table.find(ABILITY_KEYS, input.KeyCode)
		if a then
			press("ability", a)
			return
		end
		local b = table.find(BELT_KEYS, input.KeyCode)
		if b then
			press("belt", b)
		end
	end)
	-- only in the dungeon
	local function place()
		bar.Visible = player:GetAttribute("Place") ~= "town"
	end
	player:GetAttributeChangedSignal("Place"):Connect(place)
	place()
end

return Hotbar
