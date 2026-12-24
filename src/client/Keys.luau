--!strict
-- The player's keys on this client (T-043, D-029). Holds the current Keybinds map, tells client code
-- which action a key press is, relabels the F and G prompts, and sends changes to the server, which puts
-- them on the actions it reads (attack, block, sprint, dodge).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Keybinds = require(Shared.Core.Keybinds)
local Controls = require(Shared.Controls)
local Net = require(Shared.Net)

local Keys = {}

-- True while the Controls window waits for a new key, so that press does nothing else.
Keys.capturing = false

local map: Keybinds.Map = Keybinds.defaults()
local listeners: { (Keybinds.Map) -> () } = {}

-- Prompts on screen now. (Not a weak table: Luau may drop an Instance key while the prompt still exists.)
local shown: { [ProximityPrompt]: boolean } = {}

local function relabel(prompt: ProximityPrompt)
	-- which action it stands for, from the key the server gave it (F interact, G extract); remembered on the
	-- prompt, because its key changes below
	local known = prompt:GetAttribute("KeyAction") :: string?
	local action = known or (if prompt.KeyboardKeyCode == Enum.KeyCode.G then "extract" else "interact")
	if known == nil then
		prompt:SetAttribute("KeyAction", action)
	end
	local pc = Controls.keyCode(map.pc[action])
	local pad = Controls.keyCode(map.gamepad[action])
	-- mouse buttons can't drive a prompt; keep the default key then
	if pc and pc.Value < Enum.KeyCode.MouseLeftButton.Value then
		prompt.KeyboardKeyCode = pc
	end
	if pad then
		prompt.GamepadKeyCode = pad
	end
end

function Keys.map(): Keybinds.Map
	return map
end

-- Calls back now and after every change.
function Keys.watch(fn: (Keybinds.Map) -> ())
	table.insert(listeners, fn)
	fn(map)
end

local function changed()
	for _, fn in listeners do
		task.spawn(fn, map)
	end
end

-- The key name of an input, as Keybinds names it ("Q", "MouseButton1", "ButtonR1").
function Keys.nameOf(input: InputObject): string?
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 then
		return t.Name
	elseif t == Enum.UserInputType.MouseButton3 then
		return "MouseButton3"
	elseif input.KeyCode.Value ~= 0 then
		return input.KeyCode.Name
	end
	return nil
end

-- The action this press is bound to on its device, or nil.
function Keys.actionFor(input: InputObject): string?
	local name = Keys.nameOf(input)
	if name == nil then
		return nil
	end
	local device: Keybinds.Device = if string.match(input.UserInputType.Name, "^Gamepad")
		then "gamepad"
		else "pc"
	return Keybinds.actionFor(map, device, name)
end

-- The short label of an action's key, for hints and the hotbar.
function Keys.label(action: string, device: Keybinds.Device?): string
	return Keybinds.label(map[device or "pc"][action])
end

-- Use a new map: shown at once, then confirmed by the server.
function Keys.set(newMap: Keybinds.Map)
	map = newMap
	changed()
	Net.get("Keybinds"):FireServer(Keybinds.encode(map))
end

function Keys.start()
	Net.get("Keybinds").OnClientEvent:Connect(function(settings)
		map = Keybinds.decode(settings)
		changed()
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt)
		shown[prompt] = true
		relabel(prompt)
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		shown[prompt] = nil
	end)
	Keys.watch(function()
		for prompt in table.clone(shown) do
			relabel(prompt)
		end
	end)
end

return Keys
