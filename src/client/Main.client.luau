--!strict
-- Client entry point (R1 prototype). The client only presents and sends intents; the server decides.
local Camera = require(script.Parent:WaitForChild("Camera"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local WeaponVisuals = require(script.Parent:WaitForChild("WeaponVisuals"))
local Flicker = require(script.Parent:WaitForChild("Flicker"))
local Feel = require(script.Parent:WaitForChild("Feel"))
local ViewModel = require(script.Parent:WaitForChild("ViewModel"))
local Ambience = require(script.Parent:WaitForChild("Ambience"))

Hud.start()
WeaponVisuals.start()
Camera.start()
Flicker.start()
Feel.start()
ViewModel.start()
Ambience.start()
print("[Lewter] client started")
