--!strict
-- On-screen buttons for phones and tablets (D-029: mobile players tap instead of using keys).
-- Attack, block and sprint drive the same Input Action System actions the keyboard does, so the
-- server reads them the same way (shared/Controls). Inventory and camera call the client's own
-- toggles. Roblox's thumbstick and jump button stay as they are. Shown only on touch devices.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local TouchControls = {}

local FONT = Enum.Font.Merriweather
local INK = Color3.fromRGB(235, 225, 205)

local function button(parent: Instance, text: string, size: number, pos: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(size, size)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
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
	s.Color = Color3.fromRGB(120, 100, 70)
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
function TouchControls.start(toggles: { inventory: () -> (), view: () -> () })
	if not UserInputService.TouchEnabled then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterTouch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- right thumb: a big attack button with block, sprint and dodge around it
	local attack = button(gui, "Attack", 96, UDim2.new(1, -110, 1, -190))
	bindAction(attack, "Attack")
	local block = button(gui, "Block", 68, UDim2.new(1, -210, 1, -150))
	bindAction(block, "Block")
	local sprint = button(gui, "Sprint", 60, UDim2.new(1, -200, 1, -250))
	bindAction(sprint, "Sprint")
	-- small buttons up the right edge
	local bag = button(gui, "Bag", 52, UDim2.new(1, -46, 0.42, 0))
	bag.Activated:Connect(function()
		toggles.inventory()
	end)
	local view = button(gui, "View", 52, UDim2.new(1, -46, 0.42, 62))
	view.Activated:Connect(function()
		toggles.view()
	end)

	-- hide the fight buttons while a window is open, so taps reach the window
	local player = Players.LocalPlayer
	local function ui()
		local open = player:GetAttribute("UiOpen") == true
		for _, b in { attack, block, sprint } do
			b.Visible = not open
		end
	end
	player:GetAttributeChangedSignal("UiOpen"):Connect(ui)
	ui()
end

return TouchControls
