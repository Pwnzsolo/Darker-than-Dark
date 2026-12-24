--!strict
-- Player inventory actions: equip, unequip, drop, use, move. Clients ask; the server checks and acts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Inventory = require(Shared.Core.Inventory)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)
local LootService = require(script.Parent.LootService)

local InventoryService = {}
local last: { [Player]: number } = {}

-- Consumables: health restored on use (prototype values; move to data with the healing system).
local HEAL: { [string]: number } = { use_bandage = 20, use_healing_draught = 50 }

-- Pick the slot an item goes into: the matching free slot, else the first matching slot.
local function slotFor(inv: Inventory.Inventory, t: any): string?
	local first: string? = nil
	for _, name in
		{
			"head",
			"chest",
			"hands",
			"legs",
			"feet",
			"primary",
			"secondary",
			"offhand",
			"neck",
			"ring1",
			"ring2",
			"utility1",
			"utility2",
			"utility3",
			"back",
		}
	do
		if Inventory.SLOTS[name] == t.slot then
			if inv.equipped[name] == nil then
				return name
			end
			first = first or name
		end
	end
	return first
end

local function dropAtFeet(rp: RaidPlayers.RaidPlayer, items: { Inventory.Item })
	local c = rp.combatant
	local root = c and c.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and #items > 0 then
		LootService.dropPile(root.Position + root.CFrame.LookVector * 2, { items = items })
	end
end

local function equip(rp: RaidPlayers.RaidPlayer, uid: string, slot: string?)
	local inv = rp.inventory
	local p = inv.bag.placed[uid]
	if not p then
		return
	end
	local t = Db.items.templates[p.item.templateId]
	local target = slot or slotFor(inv, t)
	if not target or Inventory.SLOTS[target] ~= t.slot then
		RaidPlayers.notify(rp.player, "That can't be equipped.")
		return
	end
	local item = Inventory.removeFromBag(inv, uid) :: Inventory.Item
	local ok, err, previous = Inventory.equip(inv, item, target)
	if not ok then
		Inventory.placeInBag(inv, item, p.x, p.y, p.rotated)
		RaidPlayers.notify(
			rp.player,
			if err == "class cannot use"
				then "Your class can't use that."
				else "Can't equip: " .. tostring(err)
		)
		return
	end
	if previous and not Inventory.addToBag(inv, previous) then
		dropAtFeet(rp, { previous })
		RaidPlayers.notify(rp.player, "No room for your old gear; it's on the floor.")
	end
end

local function unequip(rp: RaidPlayers.RaidPlayer, slot: string)
	local inv = rp.inventory
	local item = inv.equipped[slot]
	if not item then
		return
	end
	local removed, err = Inventory.unequip(inv, slot)
	if not removed then
		RaidPlayers.notify(rp.player, "Can't: " .. tostring(err))
		return
	end
	if not Inventory.addToBag(inv, removed) then
		dropAtFeet(rp, { removed })
		RaidPlayers.notify(rp.player, "Your bag is full; dropped it.")
	end
end

local function use(rp: RaidPlayers.RaidPlayer, uid: string)
	local inv = rp.inventory
	local p = inv.bag.placed[uid]
	local c = rp.combatant
	if not p or not c then
		return
	end
	local heal = HEAL[p.item.templateId]
	if not heal then
		equip(rp, uid, nil)
		return
	end
	local f = c.fighter
	if f.health >= f.maxHealth then
		RaidPlayers.notify(rp.player, "You're not hurt.")
		return
	end
	f.health = math.min(f.maxHealth, f.health + heal)
	p.item.quantity -= 1
	if p.item.quantity <= 0 then
		Inventory.removeFromBag(inv, uid)
	end
end

function InventoryService.start()
	Net.get("InventoryAction").OnServerEvent:Connect(function(player, action, a, b, c, d)
		local t = os.clock()
		if last[player] and t - last[player] < 0.08 then
			return
		end
		last[player] = t
		local rp = RaidPlayers.get(player)
		if not rp or rp.state ~= "alive" or typeof(action) ~= "string" then
			return
		end
		if action == "equip" and typeof(a) == "string" then
			equip(rp, a, if typeof(b) == "string" then b else nil)
		elseif action == "unequip" and typeof(a) == "string" then
			unequip(rp, a)
		elseif action == "drop" and typeof(a) == "string" then
			local it = Inventory.removeFromBag(rp.inventory, a)
			if it then
				dropAtFeet(rp, { it })
			end
		elseif action == "use" and typeof(a) == "string" then
			use(rp, a)
		elseif
			action == "move"
			and typeof(a) == "string"
			and typeof(b) == "number"
			and typeof(c) == "number"
		then
			Inventory.moveInBag(rp.inventory, a, math.floor(b), math.floor(c), d == true)
		else
			return
		end
		RaidPlayers.refresh(rp)
	end)
end

return InventoryService
