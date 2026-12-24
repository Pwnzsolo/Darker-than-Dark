local Keybinds = require("../../src/shared/Core/Keybinds")
local Rng = require("../../src/shared/Core/Rng")
local rules = {}
for _, r in require("../../src/shared/Data/Generated/Profile/Rules") do
	rules[r.param] = r.value
end

local DEVICES = { "pc", "gamepad" }

local function same(a: any, b: any): boolean
	for _, device in DEVICES do
		for _, action in Keybinds.ACTIONS do
			if a[device][action.id] ~= b[device][action.id] then
				return false
			end
		end
	end
	return true
end

-- One action per key on each device.
local function distinct(map: any): boolean
	for _, device in DEVICES do
		local seen = {}
		for _, key in map[device] do
			if seen[key] then
				return false
			end
			seen[key] = true
		end
	end
	return true
end

return function(T)
	T.test("keybinds: defaults match the spec, are all allowed and don't clash", function()
		local map = Keybinds.defaults()
		for action, key in
			{ dodge = "C", ability1 = "Q", ability2 = "E", ability3 = "R", ability4 = "Z", ultimate = "X" }
		do
			T.eq(map.pc[action], key)
		end
		T.eq(map.pc.interact, "F")
		T.eq(map.pc.extract, "G")
		T.eq(map.pc.belt5, "Five")
		T.ok(distinct(map))
		for _, device in DEVICES do
			for action, key in map[device] do
				T.ok(Keybinds.bind(map, device :: any, action, key), device .. " " .. action)
			end
		end
	end)

	T.test("keybinds: bind to a free key", function()
		local map = Keybinds.defaults()
		local new: any = Keybinds.bind(map, "pc", "dodge", "LeftControl")
		T.eq(new.pc.dodge, "LeftControl")
		T.eq(map.pc.dodge, "C", "the original is left alone")
		T.eq(Keybinds.actionFor(new, "pc", "C"), nil)
		T.eq(new.gamepad.dodge, "ButtonB", "the other device is untouched")
	end)

	T.test("keybinds: a key in use is reported, then swapped", function()
		local map = Keybinds.defaults()
		local new, why, other = Keybinds.bind(map, "pc", "dodge", "Q")
		T.eq(new, nil)
		T.eq(why, "in_use")
		T.eq(other, "ability1")
		local swapped: any = Keybinds.bind(map, "pc", "dodge", "Q", true)
		T.eq(swapped.pc.dodge, "Q")
		T.eq(swapped.pc.ability1, "C")
		T.ok(distinct(swapped))
		-- an action without a key takes one over: the other is left without
		swapped = Keybinds.bind(map, "gamepad", "camera", "ButtonY", true)
		T.eq(swapped.gamepad.camera, "ButtonY")
		T.eq(swapped.gamepad.ability3, nil)
	end)

	T.test("keybinds: reserved and unknown keys are refused", function()
		local map = Keybinds.defaults()
		local function why(device: any, action: string, key: string): string?
			return (select(2, Keybinds.bind(map, device, action, key, true)))
		end
		for _, key in { "Escape", "Slash", "F9", "W", "Space" } do
			T.eq(why("pc", "dodge", key), "reserved", key)
		end
		T.eq(why("gamepad", "dodge", "ButtonStart"), "reserved")
		T.eq(why("pc", "dodge", "ButtonB"), "unknown_key", "wrong device")
		T.eq(why("pc", "dodge", "Banana"), "unknown_key")
		T.eq(why("pc", "dance", "K"), "unknown_action")
		T.eq(why("toaster", "dodge", "K"), "unknown_device")
	end)

	T.test("keybinds: clear and reset", function()
		local map: any = Keybinds.bind(Keybinds.defaults(), "pc", "dodge", "K")
		map = Keybinds.bind(map, "gamepad", "dodge", "ButtonY", true)
		T.eq(Keybinds.clear(map, "pc", "dodge").pc.dodge, nil)
		local pc = Keybinds.reset(map, "pc")
		T.eq(pc.pc.dodge, "C")
		T.eq(pc.gamepad.dodge, "ButtonY")
		T.ok(same(Keybinds.reset(map), Keybinds.defaults()))
	end)

	T.test("keybinds: only changes are saved, next to other settings", function()
		local map = Keybinds.defaults()
		T.eq(next(Keybinds.encode(map)), nil)
		map = Keybinds.bind(map, "pc", "dodge", "K") :: any
		map = Keybinds.clear(map, "gamepad", "ultimate")
		local settings = Keybinds.save({ volume = 0.5, key_pc_sprint = "J" }, map)
		T.eq(settings.volume, 0.5)
		T.eq(settings.key_pc_sprint, nil, "an old change that was undone")
		T.eq(settings.key_pc_dodge, "K")
		T.eq(settings.key_gamepad_ultimate, "none")
		T.ok(same(Keybinds.decode(settings), map))
	end)

	T.test("keybinds: bad saves are ignored, and a saved key wins from a default", function()
		local map = Keybinds.decode({
			key_pc_dodge = 7,
			key_pc_sprint = "Escape",
			key_pc_block = "Banana",
			key_pc_flying = "K",
			key_pc_interact = "Q",
		})
		T.eq(map.pc.dodge, "C")
		T.eq(map.pc.sprint, "LeftShift")
		T.eq(map.pc.block, "MouseButton2")
		T.eq(map.pc.interact, "Q")
		T.eq(map.pc.ability1, nil, "its default was taken")
		T.ok(distinct(Keybinds.decode({ key_pc_dodge = "K", key_pc_sprint = "K" })))
	end)

	T.test("keybinds: labels are short and readable", function()
		for key, label in
			{
				LeftShift = "Left Shift",
				One = "1",
				Q = "Q",
				MouseButton1 = "Left mouse",
				ButtonR2 = "RT",
				ButtonL1 = "LB",
				ButtonX = "X",
				ButtonSelect = "Select",
				DPadUp = "D-pad Up",
				F5 = "F5",
			}
		do
			T.eq(Keybinds.label(key), label)
		end
		T.eq(Keybinds.label(nil), "-")
	end)

	T.test("keybinds: 5,000 random changes never clash, survive saving and fit the profile", function()
		local rng = Rng.new(15)
		local keys = {
			"K",
			"Q",
			"E",
			"C",
			"Escape",
			"F5",
			"Tab",
			"One",
			"ButtonB",
			"ButtonY",
			"DPadUp",
			"MouseButton3",
		}
		local map, most = Keybinds.defaults(), 0
		for _ = 1, 5000 do
			local device: any = DEVICES[rng:int(1, 2)]
			local action = Keybinds.ACTIONS[rng:int(1, #Keybinds.ACTIONS)].id
			if rng:int(1, 8) == 1 then
				map = Keybinds.clear(map, device, action)
			else
				map = Keybinds.bind(map, device, action, keys[rng:int(1, #keys)], rng:int(1, 2) == 1) or map
			end
			assert(distinct(map))
			local saved = Keybinds.encode(map)
			assert(same(Keybinds.decode(saved), map))
			local n = 0
			for _ in saved do
				n += 1
			end
			most = math.max(most, n)
		end
		T.ok(2 * #Keybinds.ACTIONS < rules.max_settings, "every change fits in the saved settings")
		T.ok(most > 20)
	end)
end
