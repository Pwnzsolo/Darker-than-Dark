--!strict
-- What kind of screen the player is using: touch or keyboard and mouse, and how big. UI modules ask
-- here so they all switch together, also when someone plugs a mouse into a tablet mid-game.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Screen = {
	-- Every window has a layout this big for phones, instead of shrinking the big one until nobody can read or hit it.
	PHONE = Vector2.new(720, 400),
}

-- Two empty layers that only measure: the screen without a phone's notch, and what Roblox's own buttons leave of the
-- strip along its top.
local safe: ScreenGui? = nil
local top: ScreenGui? = nil

local function probe(name: string, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = insets
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

local function probes(): (ScreenGui, ScreenGui)
	local s = safe or probe("LewterSafeArea", Enum.ScreenInsets.DeviceSafeInsets)
	local t = top or probe("LewterTopArea", Enum.ScreenInsets.TopbarSafeInsets)
	safe, top = s, t
	return s, t
end

-- A finger that comes down here. One that slides in from elsewhere begins on a button too, but isn't pressing it.
function Screen.pressed(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch
		and input.UserInputState == Enum.UserInputState.Begin
end

function Screen.touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function viewport(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

-- The part of the screen our windows and buttons are laid out in: all of it, except a notch.
function Screen.size(): Vector2
	local s = probes()
	return if s.AbsoluteSize.X > 0 and s.AbsoluteSize.Y > 0 then s.AbsoluteSize else viewport()
end

-- Phones have little height; Roblox's own touch controls switch to small ones at the same limit.
function Screen.small(): boolean
	local s = viewport()
	return math.min(s.X, s.Y) <= 500
end

-- A phone in someone's hands: windows and the HUD use their phone layout.
function Screen.phone(): boolean
	return Screen.touch() and Screen.small()
end

-- How wide a window's X is: a finger needs more than a pointer.
function Screen.closeSize(pointer: number): number
	return if Screen.touch() then 40 else pointer
end

-- Calls `layout` now and again whenever the input kind or screen size changes.
function Screen.watch(layout: () -> ())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	local s, t = probes()
	s:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	t:GetPropertyChangedSignal("AbsolutePosition"):Connect(layout)
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	end
	layout()
end

local function scaleFor(w: number, h: number, margin: number): number
	local s = Screen.size()
	return math.clamp(math.min((s.X - margin * 2) / w, (s.Y - margin * 2) / h), 0.3, 1)
end

-- Where the title row of a phone window can start: Roblox's menu and chat buttons cover its left end.
function Screen.headerLeft(wide: number?, tall: number?): number
	local s, t = probes()
	local w, h = wide or Screen.PHONE.X, tall or Screen.PHONE.Y
	local scale = scaleFor(w, h, 8)
	local covered = t.AbsolutePosition.X - s.AbsolutePosition.X
	local left = (Screen.size().X - w * scale) / 2
	return math.clamp(math.ceil((covered - left) / scale) + 8, 18, 140)
end

-- Shrinks a window so it always fits the screen; never enlarges it.
function Screen.fit(window: Frame, margin: number)
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local function layout()
		scale.Scale = scaleFor(window.Size.X.Offset, window.Size.Y.Offset, margin)
	end
	Screen.watch(layout)
	window:GetPropertyChangedSignal("Size"):Connect(layout)
end

-- "Click to take" is "Tap to take" for a finger.
function Screen.words(s: string): string
	if not Screen.touch() then
		return s
	end
	return (string.gsub(string.gsub(s, "Click", "Tap"), "click", "tap"))
end

return Screen
