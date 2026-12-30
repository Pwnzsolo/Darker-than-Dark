--!strict
-- The ability part of the hotbar and how abilities look (T-043). The server mirrors each ability's state on
-- the character (AbilityService): its id, when it is ready again, whether it is active, the ultimate's charge
-- and the cast in progress. Everyone near sees a ring when an ability goes off, sized to its reach.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local Audio = require(Shared.Audio)
local Cues = require(Shared.Cues)
local Hotbar = require(script.Parent:WaitForChild("Hotbar"))
local Impact = require(script.Parent:WaitForChild("Impact"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local Spells = require(script.Parent:WaitForChild("Spells"))

local AbilityBar = {}

local Style = require(script.Parent:WaitForChild("Style"))
local FONT = Style.FONT
local abilities = Db.abilities.abilities

local COLORS: { [string]: Color3 } = {
	warrior = Color3.fromRGB(235, 180, 90),
	mage = Color3.fromRGB(130, 180, 255),
	rogue = Color3.fromRGB(170, 140, 220),
	ranger = Color3.fromRGB(150, 210, 120),
	cleric = Color3.fromRGB(255, 222, 130),
	necromancer = Color3.fromRGB(110, 236, 140),
	paladin = Color3.fromRGB(255, 232, 160),
	shadow_knight = Color3.fromRGB(190, 40, 70),
}

local function castBar(gui: Instance): (Frame, Frame, TextLabel)
	local back = Instance.new("Frame")
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.new(0.5, 0, 1, -112)
	back.Size = UDim2.fromOffset(220, 18)
	back.BackgroundColor3 = Style.WELL
	back.BackgroundTransparency = 0.3
	back.BorderSizePixel = 0
	back.Visible = false
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Style.GOLD
	fill.BorderSizePixel = 0
	fill.Parent = back
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(1, 1)
	name.Font = FONT
	name.TextSize = 14
	name.TextColor3 = Style.INK
	name.TextStrokeTransparency = 0.5
	name.Parent = back
	return back, fill, name
end

-- A flat ring that spreads from the caster's feet to the ability's reach.
local function ring(root: BasePart, metres: number, color: Color3)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.55
	p.Size = Vector3.new(0.12, 2, 2)
	p.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = workspace
	local wide = metres * 2 * Config.StudsPerMetre
	local t = TweenService:Create(
		p,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.12, wide, wide), Transparency = 1 }
	)
	t:Play()
	t.Completed:Connect(function()
		p:Destroy()
	end)
end

function AbilityBar.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "LewterCast"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -1 -- under the HUD's windows
	gui.Parent = player:WaitForChild("PlayerGui")
	local bar, fill, castName = castBar(gui)
	Screen.watch(function()
		-- on a phone, between the crosshair and the buttons for doors and chests
		local phone = Screen.phone()
		bar.Size = if phone then UDim2.fromOffset(100, 16) else UDim2.fromOffset(220, 18)
		bar.Position = UDim2.new(0.5, 0, 1, if phone then -162 elseif Screen.touch() then -210 else -112)
	end)

	local shown: { [number]: string } = {}
	local casting: string? = nil
	local castAt = 0
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local clock = workspace:GetServerTimeNow()
		for i = 1, 5 do
			local id = character and character:GetAttribute("Ability" .. i) :: string?
			local a: any = id and abilities[id]
			if shown[i] ~= id then
				shown[i] = id :: any
				Hotbar.set("ability", i, if a then { name = a.name :: string } else nil)
			end
			if character and a then
				local left = ((character:GetAttribute("AbilityReady" .. i) :: number?) or 0) - clock
				local on = character:GetAttribute("AbilityOn" .. i) == true
				local wait, text = 0, ""
				if left > 0 then
					wait = left / math.max(a.cooldown_s, 0.1)
					text = if left >= 1 then tostring(math.ceil(left)) else string.format("%.1f", left)
				elseif a.slot == "ultimate" then
					local charge = (character:GetAttribute("UltCharge") :: number?) or 0
					wait = 1 - charge / 100
					text = if charge < 100 then charge .. "%" else ""
				end
				Hotbar.progress("ability", i, wait, text, on)
			else
				Hotbar.progress("ability", i, 0, "", false)
			end
		end
		local now = character and character:GetAttribute("Casting") :: string?
		if now ~= casting then
			casting, castAt = now, os.clock()
		end
		local a = casting and abilities[casting]
		bar.Visible = a ~= nil and a.cast_ms > 0
		if a then
			fill.Size =
				UDim2.fromScale(math.clamp((os.clock() - castAt) * 1000 / math.max(a.cast_ms, 1), 0, 1), 1)
			castName.Text = a.name
		end
	end)

	Net.get("AbilityFx").OnClientEvent:Connect(function(character: Model?, id: string, kind: string, ...: any)
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local a = abilities[id]
		-- what stays behind outlives its caster, so this comes before asking whether they are still here
		if Spells.event(character, id, kind, ...) then
			if kind == "release" and character and root then
				Impact.ability(character, root, id, "loose")
				Moves.released(character, id)
			end
			return
		end
		if not (root and a) then
			return
		end
		if Impact.ability(character :: Model, root, id, kind) then
			return
		end
		if kind == "release" or kind == "stance_start" then
			ring(root, math.max(a.radius_m, 1.5), COLORS[a.class] or Color3.new(1, 1, 1))
			Audio.play(
				if Cues.cues[id]
					then id
					elseif a.slot == "ultimate" then "ability_ultimate"
					elseif a.noise >= 2 then "ability_loud"
					else "ability",
				root
			)
		end
	end)
end

return AbilityBar
