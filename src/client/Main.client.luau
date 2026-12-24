--!strict
-- Client entry point (R1 prototype). The client only presents and sends intents; the server decides.
local Camera = require(script.Parent:WaitForChild("Camera"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local WeaponVisuals = require(script.Parent:WaitForChild("WeaponVisuals"))
local Flicker = require(script.Parent:WaitForChild("Flicker"))

Hud.start()
WeaponVisuals.start()
Camera.start()
Flicker.start()
print("[Lewter] client started")
