--!strict
-- A Necromancer sees over each of their own servants how much health it has and, below that, how long it has left. Both
-- end without a word otherwise: a servant that falls apart mid-fight looked like a fault.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Style = require(script.Parent:WaitForChild("Style"))

local ServantUi = {}
local player = Players.LocalPlayer
local GRAVE = Color3.fromRGB(110, 236, 140)
local EVERY_S = 0.15
local WIDE = 54

type Tag = { gui: BillboardGui, health: Frame, left: Frame, seconds: number }

local function bar(parent: Instance, color: Color3, y: number, tall: number): Frame
	local back = Instance.new("Frame")
	back.BackgroundColor3, back.BackgroundTransparency, back.BorderSizePixel = Style.WELL, 0.25, 0
	back.Position, back.Size = UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, tall)
	back.Parent = parent
	local fill = Instance.new("Frame")
	fill.BackgroundColor3, fill.BorderSizePixel = color, 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = back
	Style.round(back, 2)
	Style.round(fill, 2)
	return fill
end

local function left(model: Instance): number
	local until_ = model:GetAttribute("Until") :: number?
	return if until_ then math.max(0, until_ - workspace:GetServerTimeNow()) else 0
end

local function make(parent: Instance, model: Instance, head: BasePart): Tag
	local gui = Instance.new("BillboardGui")
	gui.Name = "Servant"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(WIDE, 10)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.8, 0)
	gui.MaxDistance = 120
	gui.Parent = parent
	return {
		gui = gui,
		health = bar(gui, Style.HEALTH, 0, 5),
		left = bar(gui, GRAVE, 7, 3),
		seconds = math.max(1, left(model)),
	}
end

function ServantUi.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterServants"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local tags: { [Instance]: Tag } = {}
	task.spawn(function()
		while true do
			task.wait(EVERY_S)
			for _, model in CollectionService:GetTagged("Servant") do
				local head = model:FindFirstChild("Head")
				if
					not tags[model]
					and model:GetAttribute("MasterId") == player.UserId
					and head
					and head:IsA("BasePart")
				then
					tags[model] = make(gui, model, head)
				end
			end
			for model, tag in tags do
				local hum = model:FindFirstChildOfClass("Humanoid")
				if not hum or not model:IsDescendantOf(workspace) then
					tag.gui:Destroy()
					tags[model] = nil
					continue
				end
				local health = (model:GetAttribute("Health") :: number?) or hum.MaxHealth
				tag.health.Size = UDim2.fromScale(math.clamp(health / hum.MaxHealth, 0, 1), 1)
				tag.left.Size = UDim2.fromScale(math.clamp(left(model) / tag.seconds, 0, 1), 1)
			end
		end
	end)
end

return ServantUi
