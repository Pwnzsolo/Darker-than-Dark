--!strict
-- Aiming with the thumb that fights: a finger that starts on Attack, Block or an ability and slides on turns the camera,
-- as it does on open screen. Without this a player has to let go of a button to turn.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Screen = require(script.Parent:WaitForChild("Screen"))

local Look = {}

local TURN = Vector2.new(1, 0.66) * math.rad(1) -- a pixel turns as far as with Roblox's own touch camera.
-- That camera has to be "Classic" (default.project.json): "Follow" turns back behind the player.
local SLACK = 8 -- pixels a tap may slip before it counts as a slide
local STEEP = math.rad(78)

type Finger = { last: Vector2, start: Vector2, sliding: boolean }
local fingers: { [InputObject]: Finger } = {}
local pending = Vector2.zero

local function flat(p: Vector3): Vector2
	return Vector2.new(p.X, p.Y)
end

function Look.attach(button: GuiButton)
	button.InputBegan:Connect(function(input)
		if Screen.pressed(input) then
			local at = flat(input.Position)
			fingers[input] = { last = at, start = at, sliding = false }
		end
	end)
end

function Look.start()
	UserInputService.TouchMoved:Connect(function(input)
		local f = fingers[input]
		if not f then
			return
		end
		local at = flat(input.Position)
		if not f.sliding and (at - f.start).Magnitude > SLACK then
			f.sliding, f.last = true, at
		end
		if f.sliding then
			pending += at - f.last
			f.last = at
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		fingers[input] = nil
	end)
	-- just before Roblox's camera, which takes its direction from the camera and works out the rest
	RunService:BindToRenderStep("LewterLook", Enum.RenderPriority.Camera.Value - 1, function()
		local d = pending
		pending = Vector2.zero
		local camera = workspace.CurrentCamera
		if d == Vector2.zero or not camera or Players.LocalPlayer:GetAttribute("UiOpen") then
			return
		end
		local pitch, yaw = camera.CFrame:ToOrientation()
		pitch = math.clamp(pitch - d.Y * TURN.Y, -STEEP, STEEP)
		camera.CFrame = CFrame.new(camera.CFrame.Position)
			* CFrame.fromOrientation(pitch, yaw - d.X * TURN.X, 0)
	end)
end

return Look
