--!strict
-- Gameplay input through the Input Action System, so the server can read it inside the simulation
-- (required by Server Authority). The server builds one InputContext per player under the Player.
local Controls = {}

local ACTIONS = {
	{ name = "Attack", keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 } },
	{ name = "Block", keys = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 } },
	{ name = "Sprint", keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 } },
	{ name = "Dodge", keys = { Enum.KeyCode.C, Enum.KeyCode.ButtonB } },
}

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
