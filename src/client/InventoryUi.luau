--!strict
-- Inventory screen: equipment slots on the left, the bag grid on the right, item pictures, tooltips.
--   Left-click a bag item: equip it (or use it, for bandages and draughts).
--   Right-click a bag item: drop it on the floor.
--   Click an equipped item: put it back in the bag.
--   On a touch screen a tap shows the item with buttons for all of this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Db = require(Shared.Data.Db)
local Config = require(Shared.Config)
local HubModel = require(Shared.Core.HubModel)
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
InventoryUi.LAYOUT = LAYOUT
local SLOT = 60
local BELT = 50 -- belt slot size
local BELT_ROW = BELT + 26 -- belt label and slots under the equipment
-- on a phone: the belt stands beside the equipment, and the bag gets the rest of a lower window
local PHONE_SLOT, PHONE_TOP, PHONE_BAG_X = 48, 56, 238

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

-- `action` replaces the click hint where a click does something else (a chest: take it).
local function describe(it: any, action: string?): string
	local t = Db.items.templates[it.templateId]
	if not t then
		return it.templateId
	end
	local hint = if t.belt_stack > 0
		then "Click to put on your belt"
		elseif t.slot == "loot" then "Valuable: extract with it"
		else "Click to equip"
	return HubModel.tooltip(it, Db.stalls.hub) .. "\n" .. (action or hint .. "  ·  Right-click to drop")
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
	equipArea.Size = UDim2.fromOffset(3 * SLOT + 12, 6 * SLOT)
	equipArea.Parent = frame

	local bagArea = Instance.new("Frame")
	bagArea.BackgroundColor3 = Style.WELL
	bagArea.BorderSizePixel = 0
	Style.round(bagArea, 8)
	bagArea.Parent = frame
	local bagLabel = text(frame, "Bag", 14, DIM)
	bagLabel.Size = UDim2.fromOffset(200, 16)

	local stats = text(frame, "", 14, DIM)
	stats.Size = UDim2.new(1, -32, 0, 18)
	local tip = text(frame, "Hover over an item for details · Tab or X to close", 14, DIM)
	tip.Size = UDim2.new(1, -32, 0, 20)
	local keysTip = tip.Text

	local action = Net.get("InventoryAction")

	-- the potion belt and the keyring, under the equipment
	local beltLabel = text(frame, "Belt", 14, DIM)
	beltLabel.Size = UDim2.fromOffset(200, 16)
	local beltArea = Instance.new("Frame")
	beltArea.BackgroundTransparency = 1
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

	-- What a click does; for a finger, a tap shows the item with buttons for it, so nobody drops a thing by accident or
	-- has to guess what it is.
	local function wire(button: GuiButton, it: any, click: () -> (), label: string?, drop: boolean)
		button.Activated:Connect(function()
			if not Screen.touch() then
				click()
				return
			end
			local list: { Tooltip.Action } = {}
			if label then
				table.insert(list, { label = label, color = Style.ACCENT, run = click })
			end
			if drop then
				table.insert(list, {
					label = "Drop",
					color = Style.CLOSE,
					run = function()
						action:FireServer("drop", it.uid)
					end,
				})
			end
			Tooltip.card(button, HubModel.tooltip(it, Db.stalls.hub), ItemIcon.rarityColor(it.rarity), list)
		end)
	end

	local lastSnap: any = nil
	local function render(snap: any)
		lastSnap = snap
		local phone = Screen.phone()
		local slotSize = if phone then PHONE_SLOT else SLOT
		-- a big bag has smaller cells on a phone, so all of it shows
		local CELL = if phone
			then math.floor(math.min(52, (Screen.PHONE.X - 16 - PHONE_BAG_X) / snap.bagW, 286 / snap.bagH))
			else CELL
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
			b.Size = UDim2.fromOffset(slotSize - 6, slotSize - 6)
			b.Position = UDim2.fromOffset(col * (slotSize + 4), row * slotSize)
			b.Parent = equipArea
			local it = snap.equipped[name]
			if it then
				ItemIcon.create(b, it)
				wire(b, it, function()
					action:FireServer("unequip", name)
				end, "Take off", false)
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
		frame.Size = if phone
			then UDim2.fromOffset(Screen.PHONE.X, Screen.PHONE.Y)
			else UDim2.fromOffset(3 * SLOT + 64 + math.max(7, snap.bagW) * CELL, HEIGHT)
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
			local t = Db.items.templates[it.templateId]
			local use = if not t or t.slot == "loot"
				then nil
				elseif t.belt_stack > 0 then "To belt"
				else "Equip"
			wire(b, it, function()
				action:FireServer("use", it.uid)
			end, use, true)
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
			b.Position = if phone
				then UDim2.fromOffset(0, (i - 1) * PHONE_SLOT)
				else UDim2.fromOffset((i - 1) * (BELT + 4), 0)
			if phone then
				b.Size = UDim2.fromOffset(PHONE_SLOT - 6, PHONE_SLOT - 6)
			end
			b.Parent = beltArea
			if it then
				ItemIcon.create(b, it)
				wire(b, it, function()
					action:FireServer("frombelt", i)
				end, "Back in bag", false)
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
		local ring = text(
			beltArea,
			string.format(if phone then "Keys\n%d" else "Keyring: %d", #keys),
			if phone then 13 else 14,
			if #keys > 0 then INK else DIM
		)
		if phone then
			ring.Position = UDim2.fromOffset(0, 5 * PHONE_SLOT)
			ring.Size = UDim2.fromOffset(PHONE_SLOT - 6, PHONE_SLOT - 6)
			ring.TextXAlignment = Enum.TextXAlignment.Center
		else
			ring.Position = UDim2.fromOffset(5 * (BELT + 4) + 10, 0)
			ring.Size = UDim2.fromOffset(180, BELT)
		end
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

	Screen.watch(function()
		local phone, touch = Screen.phone(), Screen.touch()
		local head = if phone then 40 else 30
		local side = Screen.closeSize(30)
		local y = if side > 30 then 6 else 10
		close.Size, close.Position = UDim2.fromOffset(side, side), UDim2.new(1, -side - 10, 0, y)
		controls.Size = UDim2.fromOffset(100, if touch then 40 else 30)
		controls.Position = UDim2.new(1, -side - 118, 0, y)
		title.Position = UDim2.fromOffset(if phone then Screen.headerLeft() else 16, if phone then 10 else 8)
		local bagX, top = 3 * SLOT + 48, 48
		if phone then
			bagX, top = PHONE_BAG_X, PHONE_TOP
		end
		equipArea.Position = UDim2.fromOffset(16, top)
		bagArea.Position = UDim2.fromOffset(bagX, top)
		bagLabel.Position = if phone
			then UDim2.fromOffset(Screen.headerLeft() + 130, 20)
			else UDim2.fromOffset(bagX, head)
		beltLabel.Visible = not phone
		beltLabel.Position = UDim2.fromOffset(16, 48 + 6 * SLOT + 2)
		beltArea.Position = if phone
			then UDim2.fromOffset(16 + 3 * (PHONE_SLOT + 4) + 12, top)
			else UDim2.fromOffset(16, 48 + 6 * SLOT + 20)
		stats.Position = UDim2.new(0, 16, 1, if phone then -48 else -50)
		tip.Position = UDim2.new(0, 16, 1, if phone then -26 else -28)
		tip.Text = if touch then "Tap an item to see it and what you can do with it" else keysTip
		if lastSnap then
			render(lastSnap)
		end
	end)
	-- the belt shows its keys
	Keys.watch(function()
		if lastSnap then
			render(lastSnap)
		end
	end)

	return { frame = frame, render = render }
end

return InventoryUi
