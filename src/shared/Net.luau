--!strict
-- Remote events. The server creates them; clients wait for them. Clients send intents only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"LootOpened", -- S->C (containerId, title, items, position)
	"LootTake", -- C->S (containerId, uid)
	"LootClosed", -- S->C (containerId)
	"InventoryChanged", -- S->C (snapshot)
	"InventoryAction", -- C->S (action, uid | slot, ...) equip/unequip/drop/use/move
	"Notice", -- S->C (text)
	"CombatFeedback", -- S->C (kind, damage, target, attacker)
	"Keybinds", -- C->S (changed keys, as Keybinds.encode gives them); S->C (the same, as the server took them)
	"AbilityUse", -- C->S (slot 1-4, or 5 for the ultimate)
	"Aim", -- C->S (the point in the world under the crosshair)
	-- S->C (character, ability id, what happened, ...): "cast" | "release" | "stance_start" | "stance_end" |
	-- "interrupted"; "burst" (at); "mark" (at, radius, seconds); "beam" (to character);
	-- "zone" (at, radius, seconds, id, way it faces) | "zone_end" (id); "trap" (at, id) | "sprung" (id) | "trap_end" (id)
	-- "pulse" (at, radius): a blast on the floor; "arc" (from, to): lightning; "decoy" (at, seconds, copies)
	-- "raised" (at, a giant?), "crumble" (at): a servant comes and goes; "drain" (whom, health): life taken from someone
	-- "spotted" (models), to the team only, without a character: enemies The Long Hunt shows for a moment
	"AbilityFx",
	-- S->C (what happened, ...) the floor bosses: "wake" | "rage" (model); "cast" (model, name, seconds, move id);
	-- "mark" (at, radius, seconds, boss id) | "blast" (at, radius, boss id); "blink" (from, to); "rise" (at);
	-- "lane" (from, to, half its width, seconds, boss id), "rush" (model, to, seconds): it goes down it;
	-- "wave" (at, how far, seconds, seconds until it starts, boss id): a ring over the floor; "pool" (at, radius, seconds)
	-- "aim" | "beam" (model, first angle, last angle, seconds, half its width); "heart" (model, crystal): it feeds its
	-- shell; "shatter" (model, broken by players?): the shell is gone; "exposed" (model, seconds): it is helpless
	"BossFx",
	"Tracks", -- S->C ({ { at, age in seconds, a player's?, bleeding? } }, seconds to show them, oldest age)
	"Tapped", -- C->S (a doorway or a light fixture, touched on the screen)
	"TownAction", -- C->S (action, ...) the stalls and the stash; see TownService
	"TownState", -- S->C (what the open stall shows)
	"PartyAction", -- C->S (action, user id | party id | yes or no)
	"Peril", -- S->C ("click" | "darts" | "fire" | "alarm" | "disarmed", chest's CFrame, reach in studs): client/PerilFx
	"Fallen", -- C->S ("next" | "leave"): a fallen player watches another teammate, or goes home (SoulService)
	"Emote", -- C->S (emote id)
	"PartyState", -- S->C (Core/TownModel.partyView with names, people in town and the queue; see MatchService)
	"QuestTasks", -- S->C (Core/QuestModel.tasks): the quest list on screen in a raid; empty outside one
	"TradeAction", -- C->S (action, ...) asking for and making a trade; see TradeService
	"TradeState", -- S->C (a question, the table, or nothing)
}

local Net = {}

function Net.get(name: string): RemoteEvent
	local folder: Instance
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("Net") or Instance.new("Folder")
		folder.Name = "Net"
		folder.Parent = ReplicatedStorage
		for _, n in NAMES do
			if not folder:FindFirstChild(n) then
				local e = Instance.new("RemoteEvent")
				e.Name = n
				e.Parent = folder
			end
		end
	else
		folder = ReplicatedStorage:WaitForChild("Net")
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

return Net
