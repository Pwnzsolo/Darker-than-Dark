--!strict
-- What the floor bosses look like in a fight (D-049): a health bar with their name while someone stands near an awake
-- one, circles on the floor that fill up before they strike, and the moment they do. Cosmetic: BossService decides.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Audio = require(Shared.Audio)
local Impact = require(script.Parent.Impact)
local Screen = require(script.Parent.Screen)
local Style = require(script.Parent.Style)

local BossUi = {}
local player = Players.LocalPlayer
local NEAR = 85 -- studs at which the bar shows

local COLORS: { [string]: Color3 } = {
	en_countess = Color3.fromRGB(255, 40, 72),
	en_troll_king = Color3.fromRGB(255, 170, 60),
	en_archfiend = Color3.fromRGB(255, 96, 40),
}
local SMOKE = Color3.fromRGB(120, 80, 170)

local folder: Folder

local function flat(at: Vector3, radius: number, tall: number, color: Color3, clear: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, color, clear
	p.Size = Vector3.new(tall, radius * 2, radius * 2)
	p.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = folder
	return p
end

local function tween(p: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(p, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

-- The whole circle at once, and a brighter one that fills it: when they meet, it strikes.
local function mark(at: Vector3, radius: number, seconds: number, boss: string)
	local color = COLORS[boss] or COLORS.en_countess
	local whole = flat(at + Vector3.new(0, 0.12, 0), radius, 0.1, color, 0.72)
	local fill = flat(at + Vector3.new(0, 0.18, 0), 0.3, 0.1, color, 0.35)
	tween(fill, seconds, { Size = Vector3.new(0.1, radius * 2, radius * 2) }, Enum.EasingStyle.Linear)
	task.delay(seconds + 0.05, function()
		for _, p in { whole, fill } do
			tween(p, 0.2, { Transparency = 1 })
		end
		task.wait(0.25)
		whole:Destroy()
		fill:Destroy()
	end)
end

local function blast(at: Vector3, radius: number, boss: string)
	local color = COLORS[boss] or COLORS.en_countess
	local column = flat(at + Vector3.new(0, 3, 0), radius * 0.92, 6, color, 0.35)
	tween(column, 0.35, { Transparency = 1, Size = Vector3.new(9, radius * 1.5, radius * 1.5) })
	Audio.play("boss_blast", column)
	Impact.dust(at + Vector3.new(0, 0.2, 0), color, 14, 14)
	Impact.quake(at, math.clamp(radius / 14, 0.5, 1.6), 60)
	task.delay(4, function()
		column:Destroy()
	end)
end

local function puff(at: Vector3, speed: number)
	local p = flat(at + Vector3.new(0, 0.2, 0), 1, 0.2, SMOKE, 1)
	Impact.dust(at + Vector3.new(0, 0.3, 0), SMOKE, 24, 12)
	Audio.play("boss_puff", p, 1, speed)
	task.delay(4, function()
		p:Destroy()
	end)
end

function BossUi.start()
	folder = Instance.new("Folder")
	folder.Name = "BossFx"
	folder.Parent = workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "Boss"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- under the HUD, whose bag and chest windows it would cover
	gui.Parent = player:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	local function label(size: number, y: number, tall: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font = Style.TITLE_FONT
		l.TextSize = size
		l.TextColor3 = Style.INK
		l.TextStrokeTransparency = 0.4
		l.Position = UDim2.fromOffset(0, y)
		l.Size = UDim2.new(1, 0, 0, tall)
		l.Text = ""
		l.Parent = frame
		return l
	end
	local name = label(20, 0, 22)
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(0, 25)
	back.Size = UDim2.new(1, 0, 0, 16)
	back.BackgroundColor3 = Style.WELL
	back.BorderSizePixel = 0
	back.Parent = frame
	Style.round(back, 8)
	local rim = Style.outline(back, Style.GOLD, 2)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Style.HEALTH
	fill.BorderSizePixel = 0
	fill.Parent = back
	Style.round(fill, 8)
	local move = label(17, 44, 20)
	move.TextColor3 = Style.GOLD
	Screen.watch(function()
		-- under the darkness clock
		local touch, phone = Screen.touch(), Screen.phone()
		frame.Position = UDim2.new(0.5, 0, 0, if phone then 77 elseif touch then 144 else 46)
		frame.Size = if phone
			then UDim2.fromOffset(200, 44)
			else UDim2.new(if touch then 0.4 else 0.34, 0, 0, 66)
		-- on a phone all of it has to end above the crosshair
		name.TextSize, move.TextSize = if phone then 14 else 20, if phone then 13 else 17
		name.Size = UDim2.new(1, 0, 0, if phone then 15 else 22)
		back.Position = UDim2.fromOffset(0, if phone then 17 else 25)
		back.Size = UDim2.new(1, 0, 0, if phone then 9 else 16)
		move.Position = UDim2.fromOffset(0, if phone then 28 else 44)
		move.Size = UDim2.new(1, 0, 0, if phone then 14 else 20)
	end)

	local moveUntil = 0
	Net.get("BossFx").OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
		if kind == "mark" then
			mark(a, b, c, d)
		elseif kind == "blast" then
			blast(a, b, c)
		elseif kind == "rise" then
			puff(a, 0.7)
		elseif kind == "blink" then
			puff(a - Vector3.new(0, 3, 0), 1.2)
			puff(b - Vector3.new(0, 3, 0), 0.9)
		elseif typeof(a) == "Instance" then
			local root = (a :: Instance):FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				return -- too far away to be streamed in
			elseif kind == "cast" then
				if frame.Visible then
					move.Text = b
					moveUntil = os.clock() + c + 0.4
				end
				Audio.play("boss_cast", root)
			elseif kind == "wake" or kind == "rage" then
				Impact.quake(root.Position, 1.2, 80)
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local best: Model?, bestD = nil, NEAR
		if root and root:IsA("BasePart") and player:GetAttribute("Place") == "raid" then
			for _, m in CollectionService:GetTagged("Boss") do
				if m:IsA("Model") and m:GetAttribute("Awake") and m:IsDescendantOf(workspace) then
					local dist = (m:GetPivot().Position - root.Position).Magnitude
					if dist < bestD then
						best, bestD = m, dist
					end
				end
			end
		end
		frame.Visible = best ~= nil
		if best then
			local most = (best:GetAttribute("MaxHealth") :: number?) or 1
			local share = math.clamp(((best:GetAttribute("Health") :: number?) or most) / most, 0, 1)
			name.Text = (best:GetAttribute("Boss") :: string?) or ""
			fill.Size = UDim2.fromScale(share, 1)
			rim.Color = COLORS[(best:GetAttribute("Monster") :: string?) or ""] or Style.GOLD
		end
		if os.clock() > moveUntil then
			move.Text = ""
		end
	end)
end

return BossUi
