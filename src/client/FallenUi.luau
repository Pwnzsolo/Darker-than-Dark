--!strict
-- Fallen, but not gone (SoulService): watch a teammate until they carry your soul to a Shrine of Return, or go home.
-- Also the souls of your own party lying in the dungeon: only their teammates see the prompt and the name.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
local Camera = require(script.Parent:WaitForChild("Camera"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Style = require(script.Parent:WaitForChild("Style"))

local FallenUi = {}
local player = Players.LocalPlayer
local SOUL = Color3.fromRGB(200, 160, 255)
local BACK = 10 -- studs behind whoever is watched

local function text(parent: Instance, size: number, color: Color3, y: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Style.FONT
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = true
	l.Position = UDim2.fromOffset(16, y)
	l.Size = UDim2.new(1, -32, 0, size + 6)
	l.Parent = parent
	return l
end

local function button(parent: Instance, s: string, color: Color3, x: number, click: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Font = Style.FONT
	b.TextSize = 16
	b.TextColor3 = Style.INK
	b.Text = s
	b.Position = UDim2.new(x, if x == 0 then 16 else 5, 1, -54)
	b.Size = UDim2.new(0.5, -21, 0, 40)
	b.Parent = parent
	Style.round(b)
	b.Activated:Connect(function()
		click()
	end)
	return b
end

local function watchSouls(gui: ScreenGui)
	local tags: { [Instance]: BillboardGui } = {}
	local function refresh(soul: Instance)
		local mine = soul:GetAttribute("Party") == player:GetAttribute("Party")
			and player:GetAttribute("Party") ~= nil
		local pp = soul:FindFirstChildOfClass("ProximityPrompt")
		if pp then
			pp.Enabled = mine
		end
		local tag = tags[soul]
		if mine and not tag then
			tag = Instance.new("BillboardGui")
			tag.Name = "Soul"
			tag.Size = UDim2.fromOffset(180, 22)
			tag.StudsOffsetWorldSpace = Vector3.new(0, 1.8, 0)
			tag.AlwaysOnTop = true
			tag.Adornee = soul :: BasePart
			tag.Parent = gui
			local l = text(tag, 16, SOUL, 0)
			l.Position, l.Size = UDim2.new(), UDim2.fromScale(1, 1)
			l.Text = `{soul:GetAttribute("Owner")}'s soul`
			l.TextStrokeTransparency = 0.5
			tags[soul] = tag
		elseif tag then
			tag.Enabled = mine
		end
	end
	local function add(soul: Instance)
		refresh(soul)
		soul.ChildAdded:Connect(function() -- the prompt may arrive after its part
			refresh(soul)
		end)
	end
	for _, soul in CollectionService:GetTagged("Soul") do
		add(soul)
	end
	CollectionService:GetInstanceAddedSignal("Soul"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Soul"):Connect(function(soul)
		if tags[soul] then
			tags[soul]:Destroy()
			tags[soul] = nil
		end
	end)
	player:GetAttributeChangedSignal("Party"):Connect(function()
		for _, soul in CollectionService:GetTagged("Soul") do
			refresh(soul)
		end
	end)
end

function FallenUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterFallen"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 12
	gui.Parent = player:WaitForChild("PlayerGui")
	watchSouls(gui)

	local panel = Instance.new("Frame")
	panel.Name = "Fallen"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -24)
	panel.Size = UDim2.fromOffset(440, 168)
	panel.BackgroundColor3 = Style.PANEL
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	Style.round(panel, 16)
	Style.outline(panel, SOUL)
	Screen.fit(panel, 12)
	local title = text(panel, 24, SOUL, 12)
	title.Font = Style.TITLE_FONT
	title.Text = "You have fallen"
	local where = text(panel, 16, Style.INK, 46)
	where.Size = UDim2.new(1, -32, 0, 38) -- two lines
	local whom = text(panel, 15, Style.DIM, 86)
	button(panel, "Watch another", Style.SLOT, 0, function()
		Net.get("Fallen"):FireServer("next")
	end)
	-- it gives up the way back, so it asks once
	local sure = 0
	local leave: TextButton
	leave = button(panel, "Go to the village", Style.CLOSE, 0.5, function()
		if os.clock() - sure < 3 then
			Net.get("Fallen"):FireServer("leave")
			return
		end
		sure = os.clock()
		leave.Text = "Sure? Press again"
		task.delay(3, function()
			leave.Text = "Go to the village"
		end)
	end)
	table.insert(Hud.windows, panel)

	local watching = false
	task.spawn(function()
		while true do
			task.wait(0.15)
			local fallen = player:GetAttribute("Fallen") == true
			if fallen then
				watching = true
				ProximityPromptService.Enabled = false -- the fallen take nothing, not even their own soul
				if not panel.Visible then -- also after Esc or another window closed it
					panel.Visible = true
					Hud.windowsChanged()
				end
				local id = player:GetAttribute("Watching") :: number?
				local mate = if id then Players:GetPlayerByUserId(id) else nil
				local with = player:GetAttribute("SoulWith") :: string?
				where.Text = if with
					then `{with} carries your soul to a Shrine of Return.`
					else "Your soul lies where you fell. A teammate can pick it up."
				whom.Text = if mate then `Watching {mate.DisplayName}` else ""
				local hum = mate and mate.Character and mate.Character:FindFirstChildOfClass("Humanoid")
				local camera = workspace.CurrentCamera
				if hum and camera and camera.CameraSubject ~= hum then
					player.CameraMode = Enum.CameraMode.Classic
					player.CameraMinZoomDistance, player.CameraMaxZoomDistance = BACK, BACK
					camera.CameraSubject = hum
				end
			elseif watching then
				watching = false
				ProximityPromptService.Enabled = true
				panel.Visible = false
				Hud.windowsChanged()
				Camera.own()
			end
		end
	end)
end

return FallenUi
