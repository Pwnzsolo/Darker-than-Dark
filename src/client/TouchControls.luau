--!strict
-- On-screen buttons for phones and tablets (D-029: mobile players tap instead of using keys).
-- Attack, block and sprint drive the same Input Action System actions the keyboard does, so the
-- server reads them the same way (shared/Controls). Inventory and camera call the client's own
-- toggles. Roblox's thumbstick and jump button stay as they are. Shown only on touch devices.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Screen = require(script.Parent:WaitForChild("Screen"))

local TouchControls = {}

local Style = require(script.Parent:WaitForChild("Style"))
local FONT = Style.FONT
local INK = Style.INK

local function button(parent: Instance, text: string, size: number, pos: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(size, size)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.BackgroundColor3 = Style.WELL
	b.BackgroundTransparency = 0.35
	b.AutoButtonColor = true
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = INK
	b.Text = text
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = Style.LINE
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.22, 0), UDim.new(0.22, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.12, 0), UDim.new(0.12, 0)
	pad.Parent = b
	b.Parent = parent
	return b
end

-- Hold-to-press: bind the button to the named action. A binding made here lives only on this client,
-- which is where the Input Action System reads input; the server sees the action's state as usual.
local function bindAction(b: GuiButton, actionName: string)
	local player = Players.LocalPlayer
	task.spawn(function()
		local ctx = player:WaitForChild("Controls", 30)
		local action = ctx and ctx:WaitForChild(actionName, 10)
		if not (action and action:IsA("InputAction")) then
			warn("[Lewter] touch: no action", actionName)
			return
		end
		local ok = pcall(function()
			local binding = Instance.new("InputBinding")
			binding.Name = "Touch"
			(binding :: any).UIButton = b
			binding.Parent = action
		end)
		if not ok then
			-- older engines: press and release the action by hand
			b.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					pcall(function()
						(action :: any):Fire(true)
					end)
				end
			end)
			b.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					pcall(function()
						(action :: any):Fire(false)
					end)
				end
			end)
		end
	end)
end

-- `toggles`: client actions the buttons call (open the bag, switch camera).
function TouchControls.start(toggles: { inventory: () -> (), view: () -> (), emote: () -> () })
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterTouch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- right thumb: everything sits in an arc around Roblox's jump button. Offsets are from its centre.
	local attack = button(gui, "Attack", 88, UDim2.new())
	bindAction(attack, "Attack")
	local block = button(gui, "Block", 64, UDim2.new())
	bindAction(block, "Block")
	local sprint = button(gui, "Sprint", 56, UDim2.new())
	bindAction(sprint, "Sprint")
	local dodge = button(gui, "Roll", 56, UDim2.new())
	bindAction(dodge, "Dodge")
	local bag = button(gui, "Bag", 48, UDim2.new())
	bag.Activated:Connect(function()
		toggles.inventory()
	end)
	local view = button(gui, "View", 48, UDim2.new())
	view.Activated:Connect(function()
		toggles.view()
	end)
	local emote = button(gui, "Emote", 44, UDim2.new())
	emote.Activated:Connect(function()
		toggles.emote()
	end)
	local places: { { b: TextButton, size: number, x: number, y: number } } = {
		{ b = attack, size = 88, x = -92, y = -38 },
		{ b = block, size = 64, x = -4, y = -92 },
		{ b = sprint, size = 56, x = -82, y = -124 },
		{ b = dodge, size = 56, x = -170, y = -70 },
		{ b = bag, size = 48, x = 24, y = -156 },
		{ b = view, size = 48, x = -34, y = -164 },
		{ b = emote, size = 44, x = -92, y = -178 },
	}
	Screen.watch(function()
		gui.Enabled = Screen.touch()
		-- where Roblox puts the jump button: 70 px in the corner on phones, 120 px further in on tablets
		local small = Screen.small()
		local jump = if small then Vector2.new(-60, -55) else Vector2.new(-110, -150)
		local spread, grow = if small then 1 else 1.5, if small then 1 else 1.35
		for _, p in places do
			p.b.Position = UDim2.new(1, jump.X + p.x * spread, 1, jump.Y + p.y * spread)
			p.b.Size = UDim2.fromOffset(p.size * grow, p.size * grow)
		end
	end)

	-- A chest at your feet puts its prompt behind the hotbar, which would take the tap: lift prompts above it.
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if Screen.touch() and Screen.small() then
			-- a door has two prompts, one above the other: keep their distance
			local own = (prompt:GetAttribute("OwnOffset") :: number?) or prompt.UIOffset.Y
			prompt:SetAttribute("OwnOffset", own)
			prompt.UIOffset = Vector2.new(0, own + 90)
		end
	end)

	-- hide the fight buttons while a window is open, so taps reach the window
	local player = Players.LocalPlayer
	local function ui()
		local open = player:GetAttribute("UiOpen") == true
		for _, b in { attack, block, sprint, dodge, view } do
			b.Visible = not open
		end
	end
	player:GetAttributeChangedSignal("UiOpen"):Connect(ui)
	ui()
end

return TouchControls
