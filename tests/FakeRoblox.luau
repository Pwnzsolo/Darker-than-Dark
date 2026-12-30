-- Just enough of Roblox to run the client's UI code in Lune at any screen size: instances with properties, signals and
-- attributes, a clock that is moved by hand, and the layout rules our windows use (UDim2, anchors, UIScale, UIPadding,
-- lists, grids, scrolling). It knows nothing about rendering, physics or real input. See tests/specs/TouchUi.spec.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local UDim2, UDim, Vector2, Vector3 = roblox.UDim2, roblox.UDim, roblox.Vector2, roblox.Vector3
local Color3, CFrame, Enum = roblox.Color3, roblox.CFrame, roblox.Enum

export type Device = {
	name: string,
	w: number,
	h: number,
	notch: number?, -- left and right
	touch: boolean,
	menu: number, -- how far Roblox's own buttons reach from the left
}

local FakeRoblox = {}

local TOPBAR = 58
local GUI = {
	Frame = true,
	TextButton = true,
	TextLabel = true,
	ScrollingFrame = true,
	TextBox = true,
	ViewportFrame = true,
}
GUI.ImageLabel, GUI.ImageButton = true, true

local function signal(world: any)
	local s = { list = {} }
	function s:Connect(fn)
		local c = { Connected = true }
		function c:Disconnect()
			c.Connected = false
			local i = table.find(s.list, c)
			if i then
				table.remove(s.list, i)
			end
		end
		c.fn = fn
		table.insert(s.list, c)
		return c
	end
	function s:Once(fn)
		local c
		c = s:Connect(function(...)
			c:Disconnect()
			fn(...)
		end)
		return c
	end
	function s:Fire(...)
		for _, c in table.clone(s.list) do
			world.spawn(c.fn, ...)
		end
	end
	return s
end

local DEFAULTS: { [string]: any } = {
	Position = UDim2.new(),
	Size = UDim2.new(),
	AnchorPoint = Vector2.new(),
	Visible = true,
	AutoButtonColor = true,
	BackgroundTransparency = 0,
	BackgroundColor3 = Color3.new(1, 1, 1),
	ZIndex = 1,
	LayoutOrder = 0,
	Text = "",
	TextSize = 14,
	TextColor3 = Color3.new(),
	TextTransparency = 0,
	Enabled = true,
	DisplayOrder = 0,
	Scale = 1,
	CanvasPosition = Vector2.new(),
	CanvasSize = UDim2.new(),
	HoldDuration = 0,
	ActionText = "",
	ObjectText = "",
	Transparency = 0,
	CornerRadius = UDim.new(),
	Padding = UDim.new(),
	CellPadding = UDim2.new(),
	PaddingTop = UDim.new(),
	PaddingBottom = UDim.new(),
	PaddingLeft = UDim.new(),
	PaddingRight = UDim.new(),
}
local NOTHING = { Parent = true, PrimaryPart = true, Character = true, Adornee = true, CameraSubject = true }

function FakeRoblox.new(device: Device)
	local world: any = { device = device, now = 100, fired = {} }
	local waiting: { { at: number, thread: thread, args: { any } } } = {}

	local function resume(thread: thread, ...)
		local ok, err = coroutine.resume(thread, ...)
		if not ok then
			error(debug.traceback(thread, tostring(err)), 0)
		end
	end
	function world.spawn(fn: any, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		resume(thread, ...)
		return thread
	end
	local function later(s: number, thread: thread, ...)
		table.insert(waiting, { at = world.now + s, thread = thread, args = { ... } })
	end
	local task = {
		spawn = world.spawn,
		defer = function(fn, ...)
			later(0, coroutine.create(fn), ...)
		end,
		delay = function(s, fn, ...)
			later(s, coroutine.create(fn), ...)
		end,
		wait = function(s)
			later(s or 0.03, coroutine.running())
			return coroutine.yield()
		end,
		cancel = function() end,
	}

	local instances: { [any]: any } = {}
	local make
	local methods: any = {}

	local function raw(i: any): any
		return instances[i]
	end
	local function root(i: any): any?
		local at = i
		while at and at.ClassName ~= "ScreenGui" do
			at = raw(at).parent
		end
		return at
	end

	-- Layout ------------------------------------------------------------------------------------------
	local function area(gui: any): (number, number, number, number)
		local n = device.notch or 0
		local insets = tostring(raw(gui).props.ScreenInsets or "")
		if insets:find("TopbarSafeInsets") then
			return n + device.menu, 0, device.w - 2 * n - device.menu, TOPBAR
		elseif raw(gui).props.IgnoreGuiInset or insets:find("DeviceSafeInsets") then
			return n, 0, device.w - 2 * n, device.h
		end
		return n, TOPBAR, device.w - 2 * n, device.h - TOPBAR
	end
	local function find(i: any, class: string): any?
		for _, c in raw(i).children do
			if c.ClassName == class then
				return c
			end
		end
		return nil
	end
	-- (x, y) and (w, h) are the parent's inside in pixels, `s` its scale, `clip` what still shows
	local function place(i: any, x: number, y: number, w: number, h: number, s: number, clip: any, slot: any?)
		local r = raw(i)
		local scale = find(i, "UIScale")
		local mine = s * (if scale then scale.Scale else 1)
		local size, pos, anchor = i.Size, i.Position, i.AnchorPoint
		local iw, ih = w * size.X.Scale + size.X.Offset * mine, h * size.Y.Scale + size.Y.Offset * mine
		if scale then
			iw, ih =
				w * size.X.Scale * scale.Scale + size.X.Offset * mine,
				h * size.Y.Scale * scale.Scale + size.Y.Offset * mine
		end
		if slot and slot.size then
			iw, ih = slot.size.X.Offset * s, slot.size.Y.Offset * s
		end
		local ix = x + w * pos.X.Scale + pos.X.Offset * s - anchor.X * iw
		local iy = y + h * pos.Y.Scale + pos.Y.Offset * s - anchor.Y * ih
		if slot then
			ix, iy = slot.x, slot.y
		end
		local pad = find(i, "UIPadding")
		local px, py, pw, ph = 0, 0, 0, 0
		if pad then
			px = pad.PaddingLeft.Offset * mine + pad.PaddingLeft.Scale * iw
			py = pad.PaddingTop.Offset * mine + pad.PaddingTop.Scale * ih
			pw = px + pad.PaddingRight.Offset * mine + pad.PaddingRight.Scale * iw
			ph = py + pad.PaddingBottom.Offset * mine + pad.PaddingBottom.Scale * ih
		end
		r.rect = { x = ix, y = iy, w = iw, h = ih }
		r.scale, r.clip = mine, clip
		local inside = clip
		local cx, cy, cw, ch = ix + px, iy + py, iw - pw, ih - ph
		if i.ClassName == "ScrollingFrame" then
			inside = {
				x = math.max(clip.x, ix),
				y = math.max(clip.y, iy),
				x2 = math.min(clip.x2, ix + iw),
				y2 = math.min(clip.y2, iy + ih),
			}
			cx -= i.CanvasPosition.X * mine
			cy -= i.CanvasPosition.Y * mine
		end
		local list, grid = find(i, "UIListLayout"), find(i, "UIGridLayout")
		local kids = {}
		for _, c in r.children do
			if GUI[c.ClassName] and c.Visible then
				table.insert(kids, c)
			end
		end
		local ay, ax, bottom = cy, cx, cy
		if list or grid then
			local order = {}
			for n, c in kids do
				order[c] = n
			end
			table.sort(kids, function(a, b)
				if a.LayoutOrder ~= b.LayoutOrder then
					return a.LayoutOrder < b.LayoutOrder
				end
				return order[a] < order[b]
			end)
		end
		for _, c in kids do
			if list then
				place(c, cx, cy, cw, ch, mine, inside, { x = cx, y = ay })
				ay += raw(c).rect.h + list.Padding.Offset * mine
				bottom = ay - list.Padding.Offset * mine
			elseif grid then
				local cell, gap = grid.CellSize, grid.CellPadding
				if ax > cx and ax + cell.X.Offset * mine > cx + cw + 0.5 then
					ax, ay = cx, ay + (cell.Y.Offset + gap.Y.Offset) * mine
				end
				place(c, cx, cy, cw, ch, mine, inside, { x = ax, y = ay, size = cell })
				ax += (cell.X.Offset + gap.X.Offset) * mine
			else
				place(c, cx, cy, cw, ch, mine, inside)
			end
		end
		if tostring(r.props.AutomaticSize or ""):find("Y") then
			local text = 0
			if i.ClassName == "TextLabel" then -- a guess at how the words wrap
				for _, l in string.split(i.Text, "\n") do
					text += math.max(1, math.ceil(#l * i.TextSize * 0.47 * mine / iw)) * i.TextSize * mine * 1.15
				end
			end
			r.rect.h = math.max(ih, bottom - iy + ph - py, text)
		end
	end
	local function layout(gui: any)
		local x, y, w, h = area(gui)
		raw(gui).rect = { x = x, y = y, w = w, h = h }
		for _, c in raw(gui).children do
			if GUI[c.ClassName] then
				place(c, x, y, w, h, 1, { x = 0, y = 0, x2 = device.w, y2 = device.h })
			end
		end
	end
	world.layout = layout

	-- Instances ---------------------------------------------------------------------------------------
	local function changed(i: any, key: string)
		local s = raw(i).signals["changed:" .. key]
		if s then
			s:Fire()
		end
	end
	local function setParent(i: any, to: any?)
		local r = raw(i)
		if r.parent == to then
			return
		end
		if r.parent then
			local kids = raw(r.parent).children
			table.remove(kids, table.find(kids, i) :: number)
		end
		r.parent = to
		if to then
			table.insert(raw(to).children, i)
			for name, up in { ChildAdded = false, DescendantAdded = true } do
				local at = to
				while at do
					local s = raw(at).signals[name]
					if s then
						s:Fire(i)
					end
					at = if up then raw(at).parent else nil
				end
			end
		end
	end
	local function sig(i: any, name: string)
		local r = raw(i)
		r.signals[name] = r.signals[name] or signal(world)
		return r.signals[name]
	end

	function methods.IsA(i, class)
		local c = i.ClassName
		return c == class
			or class == "Instance"
			or (class == "GuiObject" and GUI[c] == true)
			or (class == "GuiButton" and (c == "TextButton" or c == "ImageButton"))
			or (class == "BasePart" and (c == "Part" or c == "MeshPart"))
	end
	function methods.GetChildren(i)
		return table.clone(raw(i).children)
	end
	function methods.GetDescendants(i)
		local out = {}
		local function walk(at)
			for _, c in raw(at).children do
				table.insert(out, c)
				walk(c)
			end
		end
		walk(i)
		return out
	end
	function methods.FindFirstChild(i, name, deep)
		for _, c in if deep then i:GetDescendants() else raw(i).children do
			if c.Name == name then
				return c
			end
		end
		return nil
	end
	function methods.WaitForChild(i, name)
		local c = i:FindFirstChild(name)
		while not c do
			assert(coroutine.isyieldable(), `{i.Name} has no {name}`)
			task.wait(0.05)
			c = i:FindFirstChild(name)
		end
		return c
	end
	function methods.FindFirstChildOfClass(i, class)
		return find(i, class)
	end
	function methods.IsDescendantOf(i, other)
		local at = raw(i).parent
		while at and at ~= other do
			at = raw(at).parent
		end
		return at ~= nil
	end
	function methods.ClearAllChildren(i)
		for _, c in i:GetChildren() do
			c:Destroy()
		end
	end
	function methods.Destroy(i)
		sig(i, "Destroying"):Fire()
		i:ClearAllChildren()
		setParent(i, nil)
	end
	function methods.Clone(i)
		local c = make(i.ClassName)
		for k, v in raw(i).props do
			c[k] = v
		end
		return c
	end
	function methods.GetAttribute(i, name)
		return raw(i).attributes[name]
	end
	function methods.SetAttribute(i, name, value)
		if raw(i).attributes[name] ~= value then
			raw(i).attributes[name] = value
			sig(i, "attribute:" .. name):Fire()
		end
	end
	function methods.GetAttributeChangedSignal(i, name)
		return sig(i, "attribute:" .. name)
	end
	function methods.GetPropertyChangedSignal(i, name)
		return sig(i, "changed:" .. name)
	end
	function methods.FireServer(i, ...)
		table.insert(world.fired, { i.Name, ... })
	end
	-- an input action keeps its state
	function methods.Fire(i, state)
		local action = if i.ClassName == "InputBinding" then raw(i).parent else i
		if raw(action).props.State ~= state then
			raw(action).props.State = state
			sig(action, "StateChanged"):Fire(state)
		end
	end
	function methods.GetState(i)
		return raw(i).props.State
	end
	function methods.GetPivot()
		return CFrame.new()
	end
	function methods.InputHoldBegin(i)
		table.insert(world.fired, { "hold", i })
	end
	function methods.InputHoldEnd(i)
		table.insert(world.fired, { "let go", i })
	end

	local meta = {}
	local EVENTS = {
		Activated = true,
		MouseEnter = true,
		MouseLeave = true,
		MouseButton2Click = true,
		SelectionGained = true,
		SelectionLost = true,
		Triggered = true,
		OnClientEvent = true,
		CharacterAdded = true,
		PlayerAdded = true,
		ChildAdded = true,
		DescendantAdded = true,
		Destroying = true,
		StateChanged = true,
		Focused = true,
		FocusLost = true,
		TouchMoved = true,
		TouchTapInWorld = true,
		InputBegan = true,
		InputEnded = true,
		InputChanged = true,
		WindowFocusReleased = true,
		MenuOpened = true,
		PromptShown = true,
		PromptHidden = true,
		RenderStepped = true,
		Heartbeat = true,
		PreSimulation = true,
	}
	meta.__index = function(i, key)
		local r = raw(i)
		if key == "Parent" then
			return r.parent
		elseif key == "ClassName" then
			return r.class
		elseif methods[key] then
			return methods[key]
		elseif EVENTS[key] then
			return sig(i, key)
		elseif key == "AbsoluteSize" or key == "AbsolutePosition" then
			local gui = root(i)
			if gui then
				layout(gui)
			end
			local rect = r.rect or { x = 0, y = 0, w = 0, h = 0 }
			return if key == "AbsoluteSize"
				then Vector2.new(rect.w, rect.h)
				else Vector2.new(rect.x, rect.y - TOPBAR)
		elseif r.props[key] ~= nil then
			return r.props[key]
		elseif DEFAULTS[key] ~= nil then
			return DEFAULTS[key]
		elseif NOTHING[key] then
			return nil
		end
		return i:FindFirstChild(key) or error(`{r.class} {r.props.Name} has no {key}`, 2)
	end
	meta.__newindex = function(i, key, value)
		if key == "Parent" then
			setParent(i, value)
			return
		end
		local r = raw(i)
		if r.props[key] ~= value then
			r.props[key] = value
			changed(i, key)
		end
	end
	meta.__tostring = function(i)
		return raw(i).props.Name
	end
	function make(class: string, name: string?, parent: any?): any
		local i = setmetatable({}, meta)
		instances[i] = {
			class = class,
			props = { Name = name or class },
			children = {},
			attributes = {},
			signals = {},
			parent = nil,
		}
		if parent then
			setParent(i, parent)
		end
		return i
	end
	world.make, world.raw, world.sig = make, raw, sig

	-- The game ----------------------------------------------------------------------------------------
	local game = make("DataModel", "game")
	local services: { [string]: any } = {}
	local function service(name: string): any
		services[name] = services[name] or make(name, name, game)
		return services[name]
	end
	function methods.GetService(_, name)
		return service(name)
	end
	local workspace = service("Workspace")
	local camera = make("Camera", "Camera", workspace)
	camera.ViewportSize = Vector2.new(device.w, device.h)
	camera.CFrame = CFrame.new()
	workspace.CurrentCamera = camera
	function methods.GetServerTimeNow()
		return world.now
	end
	local input = service("UserInputService")
	input.PreferredInput = if device.touch
		then Enum.PreferredInput.Touch
		else Enum.PreferredInput.KeyboardAndMouse
	input.TouchEnabled, input.KeyboardEnabled = device.touch, not device.touch
	local tags: { [string]: { any } } = {}
	world.tags = tags
	function methods.GetTagged(_, tag)
		return tags[tag] or {}
	end
	function methods.GetInstanceAddedSignal(i, tag)
		return sig(i, "tag:" .. tag)
	end
	methods.GetInstanceRemovedSignal = methods.GetInstanceAddedSignal
	function methods.SetCoreGuiEnabled() end
	function methods.IsClient()
		return true
	end
	function methods.IsServer()
		return false
	end
	function methods.IsStudio()
		return true
	end
	function methods.BindToRenderStep(i, _, _, fn)
		sig(i, "RenderStepped"):Connect(fn)
	end
	function methods.JSONEncode(_, v)
		return require("@lune/serde").encode("json", v)
	end
	function methods.GetPlayers()
		return { world.player }
	end
	-- a tween is at its end at once
	function methods.Create(_, what, _, goal)
		return {
			Play = function()
				for k, v in goal do
					what[k] = v
				end
			end,
			Cancel = function() end,
			Completed = signal(world),
		}
	end
	local player = make("Player", "Tester", service("Players"))
	player.UserId, player.DisplayName = 1, "Tester"
	service("Players").LocalPlayer = player
	make("PlayerGui", "PlayerGui", player)
	world.player, world.game, world.service = player, game, service

	-- the scripts, as Rojo lays them out
	local files: { [any]: string } = {}
	local function mount(dir: string, parent: any)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				mount(path, make("Folder", name, parent))
			else
				local module = string.match(name, "^([%w_]+)%.luau$")
				if module then
					files[make("ModuleScript", module, parent)] = path
				end
			end
		end
	end
	mount("src/shared", make("Folder", "Shared", service("ReplicatedStorage")))
	local client = make("Folder", "Client", player)
	mount("src/client", client)
	world.client = client
	local net = make("Folder", "Net", service("ReplicatedStorage"))
	setmetatable(world, {
		__index = function(_, key)
			error("no world." .. tostring(key), 2)
		end,
	})
	for name in string.gmatch(fs.readFile("src/shared/Net.luau"), '\n\t"(%w+)",') do
		make("RemoteEvent", name, net)
	end
	-- what the server says
	function world.say(name: string, ...)
		net:FindFirstChild(name).OnClientEvent:Fire(...)
	end

	local loaded: { [any]: any } = {}
	world.loaded = loaded
	local function load(script: any): any
		if loaded[script] ~= nil then
			return loaded[script]
		end
		local path = files[script]
		local env: any = {
			script = script,
			game = game,
			workspace = workspace,
			task = task,
			Instance = { new = make },
			UDim2 = UDim2,
			UDim = UDim,
			Vector2 = Vector2,
			Vector3 = Vector3,
			Color3 = Color3,
			CFrame = CFrame,
			Enum = setmetatable({}, {
				__index = function(_, key) -- newer than this Lune
					local ok, e = pcall(function()
						return (Enum :: any)[key]
					end)
					return if ok
						then e
						else setmetatable({}, {
							__index = function(_, item)
								return `{key}.{item}`
							end,
						})
				end,
			}),
			ColorSequence = roblox.ColorSequence,
			ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			NumberSequence = roblox.NumberSequence,
			NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			NumberRange = roblox.NumberRange,
			Random = {
				new = function()
					return {
						NextNumber = function(_, low: number?, high: number?)
							return (low or 0) + ((high or 1) - (low or 0)) / 2
						end,
						NextInteger = function(_, low: number)
							return low
						end,
					}
				end,
			},
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			TweenInfo = {
				new = function()
					return {}
				end,
			},
			typeof = function(v)
				return if instances[v] then "Instance" else typeof(v)
			end,
			os = {
				clock = function()
					return world.now
				end,
				time = os.time,
				date = os.date,
			},
			time = function()
				return world.now
			end,
			warn = function(...)
				error(table.concat({ "warn:", ... }, " "))
			end,
		}
		function env.require(what: any): any
			if type(what) == "string" then
				local at = raw(script).parent
				for part in string.gmatch(what, "[^/]+") do
					if part == ".." then
						at = raw(at).parent
					elseif part ~= "." then
						at = at:FindFirstChild(part)
					end
				end
				what = at
			end
			return load(what)
		end
		local chunk =
			luau.load(fs.readFile(path), { debugName = path, environment = env, injectGlobals = true })
		local value = chunk()
		loaded[script] = value
		return value
	end
	function world.require(name: string): any
		return load(client:FindFirstChild(name))
	end
	function world.shared(path: string): any
		local at = service("ReplicatedStorage"):FindFirstChild("Shared")
		for part in string.gmatch(path, "[^/]+") do
			at = at:FindFirstChild(part)
		end
		return load(at)
	end
	-- a client module that needs more of the engine than there is here
	function world.stub(name: string, value: any)
		loaded[client:FindFirstChild(name)] = value
	end

	function world.pass(s: number)
		local goal = world.now + s
		while world.now < goal do
			world.now += 0.05
			local due = waiting
			waiting = {}
			for _, w in due do
				if w.at <= world.now then
					resume(w.thread, table.unpack(w.args))
				else
					table.insert(waiting, w)
				end
			end
			for _, name in { "RenderStepped", "Heartbeat" } do
				sig(service("RunService"), name):Fire(0.05)
			end
		end
	end

	-- A finger. `on` is the button it lands on; it lands there and lifts wherever it is by then.
	function world.press(on: any): any
		local rect = world.rect(on)
		local finger: any = {
			UserInputType = Enum.UserInputType.Touch,
			UserInputState = Enum.UserInputState.Begin,
			KeyCode = { Value = 0, Name = "Unknown" },
			Position = Vector3.new(rect.x + rect.w / 2, rect.y + rect.h / 2 - TOPBAR, 0),
		}
		on.InputBegan:Fire(finger)
		input.InputBegan:Fire(finger, true)
		return finger
	end
	-- `onto`: a button it slides onto. Roblox fires that button's InputBegan too, with the state Change.
	function world.slide(finger: any, x: number, y: number, onto: any?)
		finger.UserInputState = Enum.UserInputState.Change
		finger.Position += Vector3.new(x, y, 0)
		if onto then
			onto.InputBegan:Fire(finger)
		end
		input.TouchMoved:Fire(finger, true)
	end
	function world.lift(finger: any)
		input.InputEnded:Fire(finger, true)
	end
	function world.tap(on: any)
		local finger = world.press(on)
		world.lift(finger)
		on.Activated:Fire()
	end

	function world.rect(i: any): any
		layout(root(i))
		return raw(i).rect
	end
	-- Everything that shows, back to front: { gui, instance, rect (the part that shows), scale }
	function world.visible(): { any }
		local out = {}
		local guis = {}
		for n, g in player.PlayerGui:GetChildren() do
			local hidden = g.Name == "TouchGui"
				and world.raw(service("GuiService")).props.TouchControlsEnabled == false
			if g.ClassName == "ScreenGui" and g.Enabled and not hidden then
				table.insert(guis, { g = g, n = n })
			end
		end
		table.sort(guis, function(a, b)
			if a.g.DisplayOrder ~= b.g.DisplayOrder then
				return a.g.DisplayOrder < b.g.DisplayOrder
			end
			return a.n < b.n
		end)
		for _, e in guis do
			layout(e.g)
			local function walk(i: any)
				local kids = {}
				for n, c in raw(i).children do
					if GUI[c.ClassName] and c.Visible then
						table.insert(kids, { c = c, n = n })
					end
				end
				table.sort(kids, function(a, b)
					if a.c.ZIndex ~= b.c.ZIndex then
						return a.c.ZIndex < b.c.ZIndex
					end
					return a.n < b.n
				end)
				for _, k in kids do
					local r = raw(k.c)
					local x, y = math.max(r.rect.x, r.clip.x), math.max(r.rect.y, r.clip.y)
					local x2 = math.min(r.rect.x + r.rect.w, r.clip.x2)
					local y2 = math.min(r.rect.y + r.rect.h, r.clip.y2)
					if x2 > x and y2 > y then
						table.insert(out, {
							gui = e.g,
							i = k.c,
							x = x,
							y = y,
							w = x2 - x,
							h = y2 - y,
							whole = r.rect,
							scale = r.scale,
						})
						walk(k.c)
					elseif r.rect.w <= 0 or r.rect.h <= 0 then
						walk(k.c)
					end
				end
			end
			walk(e.g)
		end
		return out
	end
	return world
end

return FakeRoblox
