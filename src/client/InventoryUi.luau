--!strict
-- Inventory screen: equipment slots on the left, the bag grid on the right, item pictures, tooltips.
--   Left-click a bag item: equip it (or use it, for bandages and draughts).
--   Right-click a bag item: drop it on the floor.
--   Click an equipped item: put it back in the bag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local Inventory = require(Shared.Core.Inventory)
local ItemIcon = require(script.Parent.ItemIcon)
local Tooltip = require(script.Parent.Tooltip)
local Screen = require(script.Parent.Screen)
local Keys = require(script.Parent.Keys)

local InventoryUi = {}

local CELL = 52
local Style = require(script.Parent:WaitForChild("Style"))
local FONT = Style.FONT
local INK = Style.INK
local DIM = Style.DIM
local PANEL = Style.PANEL
local SLOT_BG = Style.SLOT

-- Equipment layout: slot name, label, column, row (in slot-sized steps).
local LAYOUT = {
	{ "head", "Head", 1, 0 },
	{ "neck", "Neck", 2, 0 },
	{ "chest", "Chest", 1, 1 },
	{ "back", "Bag", 2, 1 },
	{ "hands", "Hands", 0, 1 },
	{ "legs", "Legs", 1, 2 },
	{ "feet", "Feet", 1, 3 },
	{ "primary", "Weapon", 0, 2 },
	{ "offhand", "Off-hand", 2, 2 },
	{ "secondary", "Second", 0, 3 },
	{ "ring1", "Ring", 2, 3 },
	{ "ring2", "Ring", 2, 4 },
	{ "utility1", "Utility", 0, 4 },
	{ "utility2", "Utility", 0, 5 },
	{ "utility3", "Utility", 1, 5 },
}
local SLOT = 60
local BELT = 50 -- belt slot size
local BELT_ROW = BELT + 26 -- belt label and slots under the equipment

local function text(parent: Instance, s: string, size: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextSize = size
	l.TextColor3 = color or INK
	l.Text = s
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local DROP_HINT = if game:GetService("UserInputService").TouchEnabled
		and not game:GetService("UserInputService").MouseEnabled
	then "Hold to drop"
	else "Right-click to drop"

-- `action` replaces the click hint where a click does something else (a chest: take it).
local function describe(it: any, action: string?): string
	local t = Db.items.templates[it.templateId]
	if not t then
		return it.templateId
	end
	local bits = {}
	if t.damage > 0 then
		table.insert(bits, string.format("Damage %d", t.damage))
	end
	if t.armor_phys > 0 then
		table.insert(bits, string.format("Armour %d", t.armor_phys))
	end
	if t.slot == "back" then
		local w, h = Inventory.bagSize(Db.items, it)
		table.insert(bits, string.format("Holds %d × %d", w, h))
	end
	table.insert(bits, string.format("%.1f kg", t.weight_kg * (it.quantity or 1)))
	if t.classes[1] ~= "any" then
		table.insert(bits, "Classes: " .. table.concat(t.classes, ", "))
	end
	local hint = if t.belt_stack > 0
		then "Click to put on your belt"
		elseif t.slot == "loot" then "Valuable: extract with it"
		else "Click to equip"
	return ItemIcon.displayName(it)
		.. "\n"
		.. table.concat(bits, "  ·  ")
		.. "\n"
		.. (action or hint .. "  ·  " .. DROP_HINT)
end
InventoryUi.describe = describe

export type Ui = { frame: Frame, render: (any) -> () }

function InventoryUi.create(gui: ScreenGui, onClose: () -> (), onControls: () -> ()): Ui
	local frame = Instance.new("Frame")
	frame.Name = "Inventory"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	local HEIGHT = 6 * SLOT + 104 + BELT_ROW
	frame.Size = UDim2.fromOffset(3 * SLOT + 64 + 7 * CELL, HEIGHT)
	frame.BackgroundColor3 = PANEL
	frame.BackgroundTransparency = 0.04
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local border = Instance.new("UIStroke")
	border.Color = Style.LINE
	border.Thickness = 2
	border.Parent = frame

	local title = text(frame, "Backpack", 24)
	title.Font = Style.TITLE_FONT
	title.Size = UDim2.new(1, -60, 0, 32)
	title.Position = UDim2.fromOffset(16, 8)
	local close = Instance.new("TextButton")
	close.Size = UDim2.fromOffset(30, 30)
	close.Position = UDim2.new(1, -40, 0, 10)
	close.BackgroundColor3 = Style.CLOSE
	close.BorderSizePixel = 0
	Style.round(close, 8)
	close.Font = FONT
	close.TextSize = 18
	close.TextColor3 = INK
	close.Text = "X"
	close.Parent = frame
	close.Activated:Connect(function()
		onClose()
	end)
	local controls = Instance.new("TextButton")
	controls.Size = UDim2.fromOffset(100, 30)
	controls.Position = UDim2.new(1, -148, 0, 10)
	controls.BackgroundColor3 = SLOT_BG
	controls.BorderSizePixel = 0
	Style.round(controls, 8)
	controls.Font = FONT
	controls.TextSize = 15
	controls.TextColor3 = INK
	controls.Text = "Controls"
	controls.Parent = frame
	controls.Activated:Connect(function()
		onControls()
	end)

	local equipArea = Instance.new("Frame")
	equipArea.BackgroundTransparency = 1
	equipArea.Position = UDim2.fromOffset(16, 48)
	equipArea.Size = UDim2.fromOffset(3 * SLOT + 12, 6 * SLOT)
	equipArea.Parent = frame

	local bagArea = Instance.new("Frame")
	bagArea.BackgroundColor3 = Style.WELL
	bagArea.BorderSizePixel = 0
	Style.round(bagArea, 8)
	bagArea.Position = UDim2.fromOffset(3 * SLOT + 48, 48)
	bagArea.Parent = frame
	local bagLabel = text(frame, "Bag", 14, DIM)
	bagLabel.Position = UDim2.fromOffset(3 * SLOT + 48, 30)
	bagLabel.Size = UDim2.fromOffset(200, 16)

	local stats = text(frame, "", 14, DIM)
	stats.Size = UDim2.new(1, -32, 0, 18)
	stats.Position = UDim2.new(0, 16, 1, -50)
	local tip = text(frame, "Hover over an item for details · Tab or X to close", 14, DIM)
	tip.Size = UDim2.new(1, -32, 0, 20)
	tip.Position = UDim2.new(0, 16, 1, -28)
	local keysTip = tip.Text
	Screen.watch(function()
		tip.Text = if Screen.touch() then "Tap an item to equip, use or take it off" else keysTip
	end)

	local action = Net.get("InventoryAction")

	-- the potion belt and the keyring, under the equipment
	local beltLabel = text(frame, "Belt", 14, DIM)
	beltLabel.Position = UDim2.fromOffset(16, 48 + 6 * SLOT + 2)
	beltLabel.Size = UDim2.fromOffset(200, 16)
	local beltArea = Instance.new("Frame")
	beltArea.BackgroundTransparency = 1
	beltArea.Position = UDim2.fromOffset(16, 48 + 6 * SLOT + 20)
	beltArea.Size = UDim2.fromOffset(5 * (BELT + 4) + 200, BELT)
	beltArea.Parent = frame

	local function hover(button: GuiButton, it: any?, emptyText: string?, act: string?)
		Tooltip.attach(button, function()
			return if it then describe(it, act) else (emptyText or "")
		end, if it then ItemIcon.rarityColor(it.rarity) else nil)
	end

	local function clear(f: Instance)
		for _, ch in f:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
	end

	local lastSnap: any = nil
	local function render(snap: any)
		lastSnap = snap
		clear(equipArea)
		for _, s in LAYOUT do
			local name: string, label: string, col: number, row: number =
				s[1] :: any, s[2] :: any, s[3] :: any, s[4] :: any
			local b = Instance.new("TextButton")
			b.Text = ""
			b.AutoButtonColor = false
			b.BackgroundColor3 = SLOT_BG
			b.BorderSizePixel = 0
			Style.round(b, 8)
			b.Size = UDim2.fromOffset(SLOT - 6, SLOT - 6)
			b.Position = UDim2.fromOffset(col * (SLOT + 4), row * SLOT)
			b.Parent = equipArea
			local it = snap.equipped[name]
			if it then
				ItemIcon.create(b, it)
				b.Activated:Connect(function()
					action:FireServer("unequip", name)
				end)
			else
				local l = text(b, label, 11, DIM)
				l.Size = UDim2.fromScale(1, 1)
				l.TextXAlignment = Enum.TextXAlignment.Center
			end
			hover(b, it, label .. " (empty)", "Click to take off")
		end

		clear(bagArea)
		bagArea.Size = UDim2.fromOffset(snap.bagW * CELL, snap.bagH * CELL)
		-- the window is as wide as the bag needs; Screen.fit shrinks it on small screens
		frame.Size = UDim2.fromOffset(3 * SLOT + 64 + math.max(7, snap.bagW) * CELL, HEIGHT)
		for y = 0, snap.bagH - 1 do
			for x = 0, snap.bagW - 1 do
				local cell = Instance.new("Frame")
				cell.BackgroundColor3 = SLOT_BG
				cell.BorderSizePixel = 0
				Style.round(cell, 8)
				cell.Size = UDim2.fromOffset(CELL - 2, CELL - 2)
				cell.Position = UDim2.fromOffset(x * CELL + 1, y * CELL + 1)
				cell.ZIndex = 1
				cell.Parent = bagArea
			end
		end
		for _, it in snap.bag do
			local b = Instance.new("TextButton")
			b.Text = ""
			b.AutoButtonColor = false
			b.BackgroundTransparency = 1
			b.ZIndex = 2
			b.Size = UDim2.fromOffset(it.w * CELL, it.h * CELL)
			b.Position = UDim2.fromOffset((it.x - 1) * CELL, (it.y - 1) * CELL)
			b.Parent = bagArea
			local icon = ItemIcon.create(b, it, it.rotated)
			icon.ZIndex = 2
			-- touch has no right-click: a long press drops the item instead
			local pressId, dropped = 0, false
			b.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					pressId += 1
					local mine = pressId
					dropped = false
					task.delay(0.6, function()
						if pressId == mine and b.Parent then
							dropped = true
							action:FireServer("drop", it.uid)
						end
					end)
				end
			end)
			b.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					pressId += 1 -- released before the long press: cancel it
				end
			end)
			b.Activated:Connect(function()
				if dropped then
					dropped = false
					return
				end
				action:FireServer("use", it.uid)
			end)
			b.MouseButton2Click:Connect(function()
				action:FireServer("drop", it.uid)
			end)
			hover(b, it)
		end
		clear(beltArea)
		for i = 1, 5 do
			local key = Keys.label("belt" .. i)
			local it = snap.belt and snap.belt[i] or nil
			local b = Instance.new("TextButton")
			b.Text = ""
			b.AutoButtonColor = it ~= nil
			b.BackgroundColor3 = SLOT_BG
			b.BorderSizePixel = 0
			Style.round(b, 8)
			b.Size = UDim2.fromOffset(BELT, BELT)
			b.Position = UDim2.fromOffset((i - 1) * (BELT + 4), 0)
			b.Parent = beltArea
			if it then
				ItemIcon.create(b, it)
				b.Activated:Connect(function()
					action:FireServer("frombelt", i)
				end)
			else
				local l = text(b, key, 14, DIM)
				l.Size = UDim2.fromScale(1, 1)
				l.TextXAlignment = Enum.TextXAlignment.Center
			end
			hover(
				b,
				it or nil,
				"Belt slot " .. i .. ": click a potion or bandage in your bag to put it here",
				"Click to put back in the bag  ·  Key " .. key .. " to use"
			)
		end
		local keys = snap.keys or {}
		local names = {}
		for _, k in keys do
			table.insert(names, ItemIcon.displayName(k))
		end
		local ring = text(beltArea, string.format("Keyring: %d", #keys), 14, if #keys > 0 then INK else DIM)
		ring.Position = UDim2.fromOffset(5 * (BELT + 4) + 10, 0)
		ring.Size = UDim2.fromOffset(180, BELT)
		local ringButton = Instance.new("TextButton")
		ringButton.Text = ""
		ringButton.BackgroundTransparency = 1
		ringButton.Size = UDim2.fromScale(1, 1)
		ringButton.Parent = ring
		Tooltip.attach(ringButton, function()
			return if #names > 0
				then "Keyring\n" .. table.concat(names, "\n") .. "\nKeys open their locks by themselves."
				else "Keyring\nNo keys. Keys you find go here and take no bag space."
		end)

		bagLabel.Text = string.format("Bag  %d × %d", snap.bagW, snap.bagH)
		local walk = (snap.speed or 0) / 100 * Config.StudsPerMetre
		stats.Text = string.format(
			"Armour %d   ·   Weapon damage %d   ·   Carrying %.1f kg   ·   Speed %.1f",
			snap.armor or 0,
			snap.weaponDamage or 0,
			snap.weightKg or 0,
			walk
		)
	end

	-- the belt shows its keys
	Keys.watch(function()
		if lastSnap then
			render(lastSnap)
		end
	end)

	return { frame = frame, render = render }
end

return InventoryUi
