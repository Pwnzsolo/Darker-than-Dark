--!strict
-- Client entry point (R1 prototype). The client only presents and sends intents; the server decides.
local Camera = require(script.Parent:WaitForChild("Camera"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local WeaponVisuals = require(script.Parent:WaitForChild("WeaponVisuals"))
local Flicker = require(script.Parent:WaitForChild("Flicker"))
local Feel = require(script.Parent:WaitForChild("Feel"))
local ViewModel = require(script.Parent:WaitForChild("ViewModel"))
local Ambience = require(script.Parent:WaitForChild("Ambience"))
local FloorFade = require(script.Parent:WaitForChild("FloorFade"))
local Hotbar = require(script.Parent:WaitForChild("Hotbar"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local AbilityBar = require(script.Parent:WaitForChild("AbilityBar"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Reach = require(script.Parent:WaitForChild("Reach"))
local PartyUi = require(script.Parent:WaitForChild("PartyUi"))
local StallUi = require(script.Parent:WaitForChild("StallUi"))

Keys.start()
Hud.start()
WeaponVisuals.start()
Camera.start()
Flicker.start()
Feel.start()
ViewModel.start()
Ambience.start()
FloorFade.start()
Hotbar.start()
AbilityBar.start()
Reach.start()
PartyUi.start()
StallUi.start()
-- belt slots use a potion or bandage, ability slots their ability
local Net = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Net)
Hotbar.pressed = function(kind: string, index: number)
	if kind == "belt" then
		Net.get("InventoryAction"):FireServer("usebelt", index)
	elseif kind == "ability" then
		Net.get("AbilityUse"):FireServer(index)
	end
end
TouchControls.start({ inventory = Hud.toggleBag, view = Camera.toggle })
print("[Lewter] client started")
