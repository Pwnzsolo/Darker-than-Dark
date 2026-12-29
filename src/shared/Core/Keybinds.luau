--!strict
-- Rebindable controls (K-15, D-029, SPEC_R2_PLAYTEST_ADDITIONS section 2). Pure: keys are the names of
-- Roblox's Enum.KeyCode items, plus MouseButton1 to 3 from Enum.UserInputType. Functions return a changed
-- copy and leave the map they are given alone.
--
-- One key per action and one action per key on each device. An action may have no key.
local Keybinds = {}

export type Device = "pc" | "gamepad"
export type Map = { [string]: { [string]: string } } -- device -> action -> key

export type Action = { id: string, name: string, pc: string, gamepad: string? }

-- In the order the Controls menu lists them. A gamepad has fewer buttons than there are actions, so some
-- start without one.
Keybinds.ACTIONS = {
	{ id = "attack", name = "Attack", pc = "MouseButton1", gamepad = "ButtonR2" },
	{ id = "block", name = "Block", pc = "MouseButton2", gamepad = "ButtonL2" },
	{ id = "sprint", name = "Sprint", pc = "LeftShift", gamepad = "ButtonL3" },
	{ id = "dodge", name = "Dodge roll", pc = "C", gamepad = "ButtonB" },
	{ id = "ability1", name = "Ability 1", pc = "Q", gamepad = "ButtonL1" },
	{ id = "ability2", name = "Ability 2", pc = "E", gamepad = "ButtonR1" },
	{ id = "ability3", name = "Ability 3", pc = "R", gamepad = "ButtonY" },
	{ id = "ability4", name = "Ability 4", pc = "Z", gamepad = "DPadUp" },
	{ id = "ultimate", name = "Ultimate", pc = "X", gamepad = "ButtonR3" },
	{ id = "belt1", name = "Potion belt 1", pc = "One", gamepad = "DPadLeft" },
	{ id = "belt2", name = "Potion belt 2", pc = "Two", gamepad = "DPadRight" },
	{ id = "belt3", name = "Potion belt 3", pc = "Three" },
	{ id = "belt4", name = "Potion belt 4", pc = "Four" },
	{ id = "belt5", name = "Potion belt 5", pc = "Five" },
	{ id = "interact", name = "Interact", pc = "F", gamepad = "ButtonX" },
	{ id = "extract", name = "Extract", pc = "G", gamepad = "DPadDown" },
	{ id = "inventory", name = "Inventory", pc = "Tab", gamepad = "ButtonSelect" },
	{ id = "camera", name = "Change camera", pc = "V" },
	{ id = "emote", name = "Emotes", pc = "B" },
} :: { Action }

local DEVICES: { Device } = { "pc", "gamepad" }

local function set(names: string): { [string]: boolean }
	local out = {}
	for _, name in string.split(names, " ") do
		out[name] = true
	end
	return out
end

-- Keys the game can use. Anything else is refused, so a saved or sent name can't be nonsense.
local USABLE: { [string]: { [string]: boolean } } = {
	pc = set(
		"A B C D E F G H I J K L M N O P Q R S T U V W X Y Z "
			.. "Zero One Two Three Four Five Six Seven Eight Nine "
			.. "F1 F2 F3 F4 F5 F6 F7 F8 F10 "
			.. "KeypadZero KeypadOne KeypadTwo KeypadThree KeypadFour KeypadFive KeypadSix KeypadSeven "
			.. "KeypadEight KeypadNine KeypadPeriod KeypadDivide KeypadMultiply KeypadMinus KeypadPlus KeypadEnter "
			.. "Tab CapsLock LeftShift RightShift LeftControl RightControl LeftAlt RightAlt Return Backspace "
			.. "Insert Delete Home End PageUp PageDown Backquote Minus Equals LeftBracket RightBracket "
			.. "Semicolon Quote Comma Period BackSlash Space Up Down Left Right "
			.. "MouseButton1 MouseButton2 MouseButton3"
	),
	gamepad = set(
		"ButtonA ButtonB ButtonX ButtonY ButtonL1 ButtonL2 ButtonL3 ButtonR1 ButtonR2 ButtonR3 "
			.. "ButtonSelect DPadUp DPadDown DPadLeft DPadRight"
	),
}

-- Taken by Roblox itself (menu, chat, console, screenshots) or by moving and jumping, which aren't
-- rebindable.
local RESERVED: { [string]: { [string]: boolean } } = {
	pc = set(
		"Escape Slash F9 F11 F12 Print LeftSuper RightSuper LeftMeta RightMeta W A S D Space Up Down Left Right"
	),
	gamepad = set("ButtonStart ButtonA Thumbstick1 Thumbstick2"),
}

local byId: { [string]: Action } = {}
for _, a in Keybinds.ACTIONS do
	byId[a.id] = a
end

local function default(action: Action, device: string): string?
	return if device == "pc" then action.pc else action.gamepad
end

function Keybinds.defaults(): Map
	local map: Map = { pc = {}, gamepad = {} }
	for _, action in Keybinds.ACTIONS do
		for _, device in DEVICES do
			map[device][action.id] = default(action, device) :: any
		end
	end
	return map
end

-- The action on a key, or nil.
function Keybinds.actionFor(map: Map, device: Device, key: string): string?
	for action, bound in map[device] do
		if bound == key then
			return action
		end
	end
	return nil
end

-- Why a key can't be used for anything, or nil.
local function refuse(device: string, key: string): string?
	if USABLE[device] == nil then
		return "unknown_device"
	elseif RESERVED[device][key] then
		return "reserved"
	elseif not USABLE[device][key] then
		return "unknown_key"
	end
	return nil
end

local function copy(map: Map): Map
	return { pc = table.clone(map.pc), gamepad = table.clone(map.gamepad) }
end

-- Put an action on a key. If another action has it, returns nil, "in_use" and that action, so the menu can
-- ask; call again with `swap` and the two trade keys.
function Keybinds.bind(
	map: Map,
	device: Device,
	action: string,
	key: string,
	swap: boolean?
): (Map?, string?, string?)
	if byId[action] == nil then
		return nil, "unknown_action", nil
	end
	local problem = refuse(device, key)
	if problem then
		return nil, problem, nil
	end
	local other = Keybinds.actionFor(map, device, key)
	if other ~= nil and other ~= action and not swap then
		return nil, "in_use", other
	end
	local out = copy(map)
	if other ~= nil then
		out[device][other] = map[device][action]
	end
	out[device][action] = key
	return out, nil, nil
end

-- Leave an action without a key.
function Keybinds.clear(map: Map, device: Device, action: string): Map
	local out = copy(map)
	out[device][action] = nil
	return out
end

-- One device back to the defaults, or both.
function Keybinds.reset(map: Map, device: Device?): Map
	local fresh = Keybinds.defaults()
	if device then
		local out = copy(map)
		out[device] = fresh[device]
		return out
	end
	return fresh
end

-- Saving -----------------------------------------------------------------------------------------

local PREFIX = "key_"
local NONE = "none"

local function field(device: string, action: string): string
	return PREFIX .. device .. "_" .. action
end

-- Only what differs from the defaults, as flat strings that can go straight into Profile.settings. A
-- player who never changed a key follows the defaults if those change later.
function Keybinds.encode(map: Map): { [string]: string }
	local out = {}
	for _, action in Keybinds.ACTIONS do
		for _, device in DEVICES do
			local key = map[device][action.id]
			if key ~= default(action, device) then
				out[field(device, action.id)] = key or NONE
			end
		end
	end
	return out
end

-- Read it back from the settings, where other settings may stand next to it. Never fails: entries that
-- make no sense are ignored. A saved key wins from a default one, which then has no key.
function Keybinds.decode(settings: { [string]: any }): Map
	local map: Map = { pc = {}, gamepad = {} }
	for _, device in DEVICES do
		local taken = {}
		local open: { Action } = {}
		for _, action in Keybinds.ACTIONS do
			local key = settings[field(device, action.id)]
			if type(key) == "string" and refuse(device, key) == nil and not taken[key] then
				map[device][action.id] = key
				taken[key] = true
			elseif key ~= NONE then
				table.insert(open, action)
			end
		end
		for _, action in open do
			local key = default(action, device)
			if key and not taken[key] then
				map[device][action.id] = key
				taken[key] = true
			end
		end
	end
	return map
end

-- Put the encoded keys into a copy of the profile's settings, replacing earlier ones.
function Keybinds.save(settings: { [string]: any }, map: Map): { [string]: any }
	local out = {}
	for k, v in settings do
		if string.sub(k, 1, #PREFIX) ~= PREFIX then
			out[k] = v
		end
	end
	for k, v in Keybinds.encode(map) do
		out[k] = v
	end
	return out
end

-- Display ----------------------------------------------------------------------------------------

local LABELS: { [string]: string } = {
	MouseButton1 = "Left mouse",
	MouseButton2 = "Right mouse",
	MouseButton3 = "Middle mouse",
	Zero = "0",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
	Backquote = "`",
	Minus = "-",
	Equals = "=",
	LeftBracket = "[",
	RightBracket = "]",
	Semicolon = ";",
	Quote = "'",
	Comma = ",",
	Period = ".",
	BackSlash = "\\",
	Return = "Enter",
}

-- A short name for a key on a button or in a menu, such as "Left Shift", "3" or "RB".
function Keybinds.label(key: string?): string
	if key == nil then
		return "-"
	end
	if LABELS[key] then
		return LABELS[key]
	end
	local button = string.match(key, "^Button(.+)$")
	if button then
		local side, n = string.match(button, "^([LR])([123])$")
		if side and n then
			return side .. (if n == "1" then "B" elseif n == "2" then "T" else "S")
		end
		return button
	end
	return (string.gsub(string.gsub(key, "Pad", "-pad "), "(%l)(%u)", "%1 %2"))
end

return Keybinds
