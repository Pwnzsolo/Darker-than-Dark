-- Phones and tablets (T-090): the client's own UI code on a stand-in screen (tests/FakeRoblox). Everything a player needs
-- in a fight is there, big enough and clear of everything else, windows fit, and the buttons do what they say.
local Scene = require("../TouchScene")

local CLASSES = { "warrior", "mage", "rogue", "ranger", "cleric", "necromancer", "paladin", "shadow_knight" }
local FIGHT = { "Attack", "Block", "Dodge", "Sprint", "Bag", "View", "Emote", "JumpButton" }

local function name(v: any): string
	return `{v.gui.Name}.{v.i.Name} "{v.i.Text}"`
end
local function isButton(v: any): boolean
	return v.i.ClassName == "TextButton" or v.i.ClassName == "TextBox"
end
local function round(v: any): boolean
	local c = v.i:FindFirstChildOfClass("UICorner")
	return (c ~= nil and c.CornerRadius.Scale >= 0.5) or v.i.Name == "JumpButton"
end
-- Pixels between two buttons; below zero they overlap.
local function between(a: any, b: any): number
	if round(a) and round(b) then
		local x, y = a.x + a.w / 2 - b.x - b.w / 2, a.y + a.h / 2 - b.y - b.h / 2
		return math.sqrt(x * x + y * y) - (a.w + b.w) / 2
	end
	return math.max(a.x - b.x - b.w, b.x - a.x - a.w, a.y - b.y - b.h, b.y - a.y - a.h)
end
local function inside(outer: any, i: any): boolean
	local at = i.Parent
	while at do
		if at == outer then
			return true
		end
		at = at.Parent
	end
	return false
end

return function(T: any)
	local ok, eq = T.ok, T.eq

	for _, device in Scene.DEVICES do
		local notch = device.notch or 0
		local small = math.min(device.w, device.h) <= 500

		T.test(
			`touch, {device.name}: every fight button is there, big enough and clear of the rest`,
			function()
				for _, class in if device.name == "small phone" then CLASSES else { "necromancer" } do
					local world = Scene.new(device)
					Scene.raid(world, class)
					Scene.prompt(world, "Lock", "Door", 1, "extract")
					Scene.prompt(world, "Open", "Door", 0, "interact")
					local buttons, found = {}, {}
					for _, v in world.visible() do
						if isButton(v) then
							table.insert(buttons, v)
							found[v.i.Name] = true
						end
					end
					for _, n in FIGHT do
						ok(found[n], `{class}: no {n}`)
					end
					eq(#buttons, #FIGHT + 5 + 5 + 2, `{class}: abilities, belt and prompts`)
					for i, a in buttons do
						ok(a.w >= 43 and a.h >= 43, `{name(a)} is {a.w} by {a.h}`)
						ok(a.x >= notch and a.x + a.w <= device.w - notch, `{name(a)} is under the notch`)
						ok(a.y >= 0 and a.y + a.h <= device.h, `{name(a)} is off the screen`)
						for j = i + 1, #buttons do
							local gap = between(a, buttons[j])
							ok(gap >= 3, `{class}: {name(a)} and {name(buttons[j])}: {gap}`)
						end
					end
				end
			end
		)

		T.test(`touch, {device.name}: nothing on the HUD covers anything else`, function()
			for _, lessons in { false, true } do
				local world = Scene.new(device)
				if lessons then
					world.player:SetAttribute("Lessons", 1)
				end
				Scene.raid(world, "necromancer")
				Scene.prompt(world, "Search", "Chest", 1, "interact")
				-- whole pieces: a bar with what is in it, a button, a line of words
				local pieces = {}
				for _, v in world.visible() do
					local top = v.i.Parent == v.gui or v.i.Parent.Parent == v.gui
					local plain = v.i.BackgroundTransparency >= 1 and (v.i.Text or "") == ""
					local through = v.gui.Name == "Darkness" and v.i.ClassName == "Frame"
					if top and not plain and not through and v.i.Text ~= "·" and v.w < device.w * 0.9 then
						local own = false
						for _, p in pieces do
							own = own or inside(p.i, v.i)
						end
						if not own then
							table.insert(pieces, v)
						end
					end
				end
				ok(#pieces > 15, "the HUD has its pieces")
				for i, a in pieces do
					local menu = a.x < notch + device.menu and a.y < 52
					ok(not menu, `{name(a)} is under Roblox's menu button`)
					for j = i + 1, #pieces do
						local b = pieces[j]
						-- words are drawn in the middle of a wider box
						local gap = between(a, b)
						ok(gap >= -1, `{name(a)} and {name(b)}: {gap}`)
					end
				end
			end
		end)

		T.test(`touch, {device.name}: every window fits, with buttons a finger can hit`, function()
			for _, w in Scene.WINDOWS do
				if w.name == "beginner" then
					continue
				end
				local world = Scene.new(device)
				w.open(world)
				world.pass(0.5)
				eq(world.player:GetAttribute("UiOpen"), true, w.name)
				local buttons = {}
				for _, v in world.visible() do
					local at = `{w.name}: {name(v)}`
					ok(v.gui.Name ~= "TouchGui" and v.gui.Name ~= "LewterTouch", `{at} lies over a window`)
					if isButton(v) and v.i.BackgroundTransparency < 1 then
						table.insert(buttons, v)
					end
				end
				ok(#buttons > 0, w.name)
				for i, a in buttons do
					local at = `{w.name}: {name(a)}`
					ok(
						a.x >= notch and a.x + a.w <= device.w - notch and a.y >= 0 and a.y + a.h <= device.h,
						at
					)
					ok(a.x > notch + device.menu or a.y + a.h / 2 > 52, `{at} is under Roblox's menu button`)
					-- one cut off at the end of a list scrolls into view
					if
						a.whole.h == a.h
						and a.i.Parent.ClassName ~= "ScrollingFrame"
						and a.i.AutoButtonColor ~= false
					then
						local least = if w.name == "controls" then 23 elseif w.name == "trade" then 25 else 32
						ok(a.h >= least and a.w >= least, `{at} is {a.w} by {a.h}`)
					end
					if a.i.Text == "X" then
						ok(a.w >= 34, `{at} is {a.w} wide`)
					end
					for j = i + 1, #buttons do
						local b = buttons[j]
						local nested = inside(a.i, b.i) or inside(b.i, a.i)
						ok(nested or between(a, b) >= -1, `{at} and {name(b)} overlap`)
					end
				end
			end
		end)
		ok(small or device.w >= 1024)
	end

	local function actionOf(world: any, n: string): any
		return world.player.Controls:FindFirstChild(n)
	end
	local function fight(): any
		local world = Scene.new(Scene.DEVICES[2])
		Scene.raid(world, "ranger")
		return world
	end
	local function touch(world: any, n: string): any
		return world.player.PlayerGui.LewterTouch:FindFirstChild(n)
	end

	T.test("touch: Attack stays down while the finger slides off it, and turns the camera", function()
		local world = fight()
		local camera = world.service("Workspace").CurrentCamera
		local finger = world.press(touch(world, "Attack"))
		eq(actionOf(world, "Attack"):GetState(), true)
		world.slide(finger, 4, 0)
		world.pass(0.1)
		ok(camera.CFrame.LookVector.X == 0, "a tap that slips doesn't turn")
		world.slide(finger, 20, 0)
		world.slide(finger, 45, 0)
		world.pass(0.1)
		-- a pixel is a degree, to the right
		ok(math.abs(math.deg(math.atan2(camera.CFrame.LookVector.X, -camera.CFrame.LookVector.Z)) - 45) < 0.5)
		eq(actionOf(world, "Attack"):GetState(), true, "still held")
		world.lift(finger)
		eq(actionOf(world, "Attack"):GetState(), false)
	end)

	T.test("touch: sliding onto another button doesn't press it, and the camera keeps turning", function()
		local world = fight()
		local camera = world.service("Workspace").CurrentCamera
		local finger = world.press(touch(world, "Block"))
		world.slide(finger, 20, 0)
		world.slide(finger, 20, 0, touch(world, "Dodge"))
		world.slide(finger, 20, 0, touch(world, "Attack"))
		world.pass(0.1)
		eq(actionOf(world, "Dodge"):GetState(), false)
		eq(actionOf(world, "Attack"):GetState(), false)
		eq(actionOf(world, "Block"):GetState(), true)
		ok(math.abs(math.deg(math.atan2(camera.CFrame.LookVector.X, -camera.CFrame.LookVector.Z)) - 40) < 0.5)
		world.lift(finger)
		eq(actionOf(world, "Block"):GetState(), false)
	end)

	T.test("touch: two fingers, two buttons", function()
		local world = fight()
		local a, b = world.press(touch(world, "Block")), world.press(touch(world, "Attack"))
		world.lift(b)
		eq(actionOf(world, "Block"):GetState(), true)
		eq(actionOf(world, "Attack"):GetState(), false)
		world.lift(a)
		eq(actionOf(world, "Block"):GetState(), false)
	end)

	T.test("touch: Sprint is a switch that goes off when the player stops or is out of breath", function()
		local world = fight()
		local hum = world.player.Character.Humanoid
		local sprint, action = touch(world, "Sprint"), actionOf(world, "Sprint")
		local V3 = require("@lune/roblox").Vector3
		hum.MoveDirection = V3.new(1, 0, 0)
		world.tap(sprint)
		world.pass(2)
		eq(action:GetState(), true)
		world.tap(sprint)
		eq(action:GetState(), false)
		world.tap(sprint)
		hum.MoveDirection = V3.new()
		world.pass(1)
		eq(action:GetState(), false, "stopped")
		hum.MoveDirection = V3.new(1, 0, 0)
		world.tap(sprint)
		world.player.Character:SetAttribute("Stamina", 0)
		world.pass(0.2)
		eq(action:GetState(), false, "out of breath")
	end)

	T.test("touch: abilities and the belt go off on a tap", function()
		local world = fight()
		table.clear(world.fired)
		for _, v in world.visible() do
			if v.gui.Name == "LewterHotbar" and isButton(v) then
				world.tap(v.i)
			end
		end
		local got = {}
		for _, f in world.fired do
			got[table.concat(f, " ")] = true
		end
		for i = 1, 5 do
			ok(got["AbilityUse " .. i], "ability " .. i)
			ok(got["InventoryAction usebelt " .. i], "belt " .. i)
		end
	end)

	T.test("touch: a prompt is held as long as the finger is down, and goes when it is gone", function()
		local world = fight()
		local service = world.service("ProximityPromptService")
		local pp = Scene.prompt(world, "Search", "Chest", 1, "interact")
		local function pill(): any?
			return world.player.PlayerGui.LewterPrompts:FindFirstChild("Prompt")
		end
		table.clear(world.fired)
		local finger = world.press(pill())
		eq(#world.fired, 1)
		eq(world.fired[1][1], "hold")
		world.lift(finger)
		eq(world.fired[2][1], "let go")
		service.PromptHidden:Fire(pp)
		eq(pill(), nil)
	end)

	T.test("touch: in the bag a tap asks first, and holding an item only shows it", function()
		local world = fight()
		world.require("Hud").toggleBag()
		world.pass(0.1)
		table.clear(world.fired)
		local item: any = nil
		for _, v in world.visible() do
			if v.gui.Name == "LewterHud" and isButton(v) and v.i.ZIndex == 2 then
				item = item or v.i
			end
		end
		local finger = world.press(item)
		world.pass(1)
		world.lift(finger)
		eq(#world.fired, 0, "a long press drops nothing")
		world.tap(item)
		eq(#world.fired, 0, "a tap does nothing yet")
		world.tap(Scene.button(world, "Drop"))
		eq(table.concat(world.fired[1], " "), "InventoryAction drop b1")
	end)

	T.test("touch: in a chest a tap takes, and holding only shows", function()
		local world = fight()
		world.say(
			"LootOpened",
			"box",
			"Chest",
			{ { uid = "x", templateId = "use_torch", rarity = 1, quantity = 1 } },
			nil
		)
		world.pass(0.1)
		table.clear(world.fired)
		local row = Scene.button(world, "Torch")
		local finger = world.press(row)
		world.pass(1)
		world.lift(finger)
		row.Activated:Fire()
		eq(#world.fired, 0)
		finger = world.press(row)
		world.pass(1)
		row.Activated:Fire() -- Roblox may tell the tap before the lift
		world.lift(finger)
		eq(#world.fired, 0)
		for _, v in world.visible() do
			ok(v.gui.Name ~= "LewterTooltip", "the text goes with the finger")
		end
		world.tap(row)
		eq(table.concat(world.fired[1], " "), "LootTake box x")
	end)

	T.test(
		"touch: with a keyboard and mouse there are no touch buttons, and Roblox's prompts stay",
		function()
			local world = Scene.new(Scene.PC)
			Scene.raid(world, "necromancer")
			Scene.prompt(world, "Open", "Door", 0, "interact")
			for _, v in world.visible() do
				ok(v.gui.Name ~= "LewterTouch" and v.gui.Name ~= "LewterPrompts", name(v))
			end
			-- the hotbar where it was: one row in the middle, 34 px up
			local bar = {}
			for _, v in world.visible() do
				if v.gui.Name == "LewterHotbar" and isButton(v) then
					table.insert(bar, v)
				end
			end
			eq(#bar, 10)
			eq(bar[1].x, (1280 - 592) / 2)
			eq(bar[1].y, 720 - 34 - 52)
		end
	)
end
