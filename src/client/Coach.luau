--!strict
-- First steps in the beginners' dungeon: a short list at the side of the screen that ticks itself off. The server sets
-- the player attribute Lessons (RaidPlayers.lesson); without it nothing shows.
local Players = game:GetService("Players")

local Keys = require(script.Parent:WaitForChild("Keys"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))

local Coach = {}

-- `bit` as in RaidPlayers.LESSONS; the last step has none, because taking it leaves the dungeon.
type Step = { bit: number, text: (touch: boolean) -> string }
local STEPS: { Step } = {
	{
		bit = 1,
		text = function(touch)
			return if touch
				then "Beat a monster: tap Attack, hold Block"
				else `Beat a monster: {Keys.label("attack")} hits, {Keys.label("block")} blocks`
		end,
	},
	{
		bit = 2,
		text = function(touch)
			return if touch
				then "Search a chest: hold the button that appears beside it"
				else `Search a chest: hold {Keys.label("interact")} beside it`
		end,
	},
	{
		bit = 0,
		text = function(touch)
			return if touch
				then "Climb out by a rope, in pale light, to keep your loot"
				else `Climb out by a rope, in pale light: hold {Keys.label("extract")} to keep your loot`
		end,
	},
}

function Coach.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterCoach"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = Instance.new("Frame")
	panel.BackgroundColor3 = Style.PANEL
	panel.BackgroundTransparency = 0.25
	panel.BorderSizePixel = 0
	panel.Size = UDim2.fromOffset(330, 124)
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.Parent = gui
	Style.round(panel, 12)
	Style.outline(panel)
	Screen.fit(panel, 8)
	local function line(y: number, height: number, size: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position, l.Size = UDim2.fromOffset(14, y), UDim2.new(1, -28, 0, height)
		l.Font, l.TextSize = Style.FONT, size
		l.TextColor3 = Style.INK
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = panel
		return l
	end
	line(6, 22, 18).Text = "First steps"
	local lines = { line(32, 24, 14), line(56, 24, 14), line(80, 36, 14) }

	local function draw()
		local done = player:GetAttribute("Lessons") :: number?
		gui.Enabled = done ~= nil and player:GetAttribute("Place") == "raid"
		local touch = Screen.touch()
		-- below the top bar; on a phone the thumbstick owns the lower left
		local phone = Screen.phone()
		panel.Position = UDim2.fromOffset(if phone then 8 else 16, if Screen.small() then 60 else 110)
		panel.Size = if phone
			then UDim2.fromOffset(190, 138)
			elseif touch then UDim2.fromOffset(280, 146)
			else UDim2.fromOffset(330, 124)
		for i, step in STEPS do
			local ticked = step.bit > 0 and bit32.band(done or 0, step.bit) ~= 0
			local y, tall = 32 + (i - 1) * 24, if i == 3 then 36 else 24
			if phone then
				y, tall = 28 + (i - 1) * 32, 32
			elseif touch then
				y, tall = 32 + (i - 1) * 36, 32 -- narrower, so every step takes two lines
			end
			lines[i].Position = UDim2.fromOffset(if phone then 10 else 14, y)
			lines[i].Size = UDim2.new(1, if phone then -20 else -28, 0, tall)
			lines[i].TextSize = if phone then 12 else 14
			lines[i].Text = (if ticked then "✓  " else "○  ") .. step.text(touch)
			lines[i].TextColor3 = if ticked then Style.STAMINA else Style.INK
		end
	end
	player:GetAttributeChangedSignal("Lessons"):Connect(draw)
	player:GetAttributeChangedSignal("Place"):Connect(draw)
	Screen.watch(draw)
	Keys.watch(draw)
end

return Coach
