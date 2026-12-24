--!strict
-- Gameplay input through the Input Action System, so the server can read it inside the simulation
-- (required by Server Authority). The server builds one InputContext per player under the Player.
local Controls = {}

local ACTIONS = {
	{ name = "Attack", id = "attack", keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 } },
	{ name = "Block", id = "block", keys = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 } },
	{ name = "Sprint", id = "sprint", keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 } },
	{ name = "Dodge", id = "dodge", keys = { Enum.KeyCode.C, Enum.KeyCode.ButtonB } },
}

-- Keybinds names keys after Enum.KeyCode, except the mouse buttons.
local MOUSE: { [string]: Enum.KeyCode } = {
	MouseButton1 = Enum.KeyCode.MouseLeftButton,
	MouseButton2 = Enum.KeyCode.MouseRightButton,
	MouseButton3 = Enum.KeyCode.MouseMiddleButton,
}

-- The KeyCode for a Keybinds key name, or nil for no key or a name Roblox doesn't know.
function Controls.keyCode(name: string?): Enum.KeyCode?
	if name == nil then
		return nil
	end
	if MOUSE[name] then
		return MOUSE[name]
	end
	local ok, code = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok then code else nil
end

-- Put a player's keys (a Keybinds map) on the server-read actions: binding 1 is the PC key, binding 2
-- the gamepad button. An action left without a key gets KeyCode Unknown, which nothing presses.
function Controls.apply(player: Player, map: { [string]: { [string]: string } })
	local ctx = Controls.build(player)
	for _, a in ACTIONS do
		local action = ctx:FindFirstChild(a.name)
		if action then
			for i, device in { "pc", "gamepad" } do
				local b = action:FindFirstChild("Binding" .. i)
				if b and b:IsA("InputBinding") then
					b.KeyCode = Controls.keyCode(map[device][a.id]) or (Enum.KeyCode :: any).Unknown
				end
			end
		end
	end
end

function Controls.build(player: Player): InputContext
	local existing = player:FindFirstChild("Controls")
	if existing then
		return existing :: InputContext
	end
	local ctx = Instance.new("InputContext")
	ctx.Name = "Controls"
	ctx.Priority = 2000
	for _, a in ACTIONS do
		local action = Instance.new("InputAction")
		action.Name = a.name
		action.Type = Enum.InputActionType.Bool
		for i, key in a.keys do
			local b = Instance.new("InputBinding")
			b.Name = "Binding" .. i
			b.KeyCode = key
			b.Parent = action
		end
		action.Parent = ctx
	end
	ctx.Parent = player
	return ctx
end

-- Current state of a Bool action for a player (false if not built yet).
function Controls.held(player: Player, name: string): boolean
	local ctx = player:FindFirstChild("Controls")
	local action = ctx and ctx:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		return action:GetState() == true
	end
	return false
end

return Controls
