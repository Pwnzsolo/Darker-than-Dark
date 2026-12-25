--!strict
-- What kind of screen the player is using: touch or keyboard and mouse, and how big. UI modules ask
-- here so they all switch together, also when someone plugs a mouse into a tablet mid-game.
local UserInputService = game:GetService("UserInputService")

local Screen = {}

function Screen.touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

function Screen.size(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

-- Phones have little height; Roblox's own touch controls switch to small ones at the same limit.
function Screen.small(): boolean
	local s = Screen.size()
	return math.min(s.X, s.Y) <= 500
end

-- Calls `layout` now and again whenever the input kind or screen size changes.
function Screen.watch(layout: () -> ())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	end
	layout()
end

-- Shrinks a window so it always fits the screen; never enlarges it.
function Screen.fit(window: Frame, margin: number)
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local function layout()
		local s = Screen.size()
		scale.Scale = math.clamp(
			math.min((s.X - margin * 2) / window.Size.X.Offset, (s.Y - margin * 2) / window.Size.Y.Offset),
			0.3,
			1
		)
	end
	Screen.watch(layout)
	window:GetPropertyChangedSignal("Size"):Connect(layout)
end

return Screen
