--!strict
-- Player inventory actions: equip, unequip, drop, use, move. Clients ask; the server checks and acts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Inventory = require(Shared.Core.Inventory)
local Belt = require(Shared.Core.Belt)
local Effects = require(Shared.Core.Effects)
local Db = require(Shared.Data.Db)
local Net = require(Shared.Net)
local RaidPlayers = require(script.Parent.RaidPlayers)
local LootService = require(script.Parent.LootService)

local InventoryService = {}
local last: { [Player]: number } = {}

-- A consumable in use: it takes use_ms (consumables.csv), you move at half speed, and taking damage
-- or attacking spoils it. One at a time.
local using: { [Player]: { done: number, health: number } } = {}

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

-- Apply a consumable's effect (consumables.csv) to the user's fighter.
local function apply(rp: RaidPlayers.RaidPlayer, row: any)
	local c = rp.combatant
	if not c then
		return
	end
	local f = c.fighter
	if row.kind == "heal" and row.stat == "health" then
		f.health = math.min(f.maxHealth, f.health + row.value)
	elseif row.kind == "heal" and row.stat == "stamina" then
		f.stamina = math.min(f.maxStamina, f.stamina + row.value)
	elseif row.kind == "buff" and row.stat == "stamina_regen_pct" then
		-- until the effects runtime (K-22) is wired: an instant top-up of the same size
		f.stamina = math.min(f.maxStamina, f.stamina + f.maxStamina * row.value / 100)
	end
	if row.kind == "cure" and c.statuses then
		Effects.cure(c.statuses, row.stat)
	end
end

-- Can this item be used now? Returns its consumables row, or nil with a message.
local function usable(rp: RaidPlayers.RaidPlayer, templateId: string): (any?, string?)
	local row = (Db :: any).consumables[templateId]
	local c = rp.combatant
	if not row or not c then
		return nil, nil
	end
	if using[rp.player] then
		return nil, "You're already using something."
	end
	local f = c.fighter
	if row.kind == "heal" and row.stat == "health" and f.health >= f.maxHealth then
		return nil, "You're not hurt."
	end
	return row, nil
end

-- Start using: the effect lands after use_ms unless the user is hurt or attacks meanwhile.
-- `take` removes one unit (from the bag or the belt) once it lands.
local function begin(rp: RaidPlayers.RaidPlayer, row: any, take: () -> boolean)
	local c = rp.combatant :: any
	local player = rp.player
	local job = { done = time() + row.use_ms / 1000, health = c.fighter.health }
	using[player] = job
	c.model:SetAttribute("UsingItem", row.item)
	task.spawn(function()
		-- checked all along: a quick swing would be over again by the end
		local spoiled = false
		while time() < job.done and not spoiled do
			task.wait(math.min(0.1, job.done - time()))
			if using[player] ~= job then
				return
			end
			if not (rp.combatant == c and rp.state == "alive") then
				using[player] = nil
				return
			end
			local f = c.fighter
			spoiled = f.health < job.health or f.phase ~= "idle" or f.casting
		end
		using[player] = nil
		c.model:SetAttribute("UsingItem", nil)
		if spoiled then
			RaidPlayers.notify(player, "Interrupted.")
			return
		end
		if take() then
			apply(rp, row)
			RaidPlayers.refresh(rp)
		end
	end)
end

local function use(rp: RaidPlayers.RaidPlayer, uid: string)
	local inv = rp.inventory
	local p = inv.bag.placed[uid]
	if not p or not rp.combatant then
		return
	end
	local templateId = p.item.templateId
	-- belt items go onto the belt when clicked; everything else is equipped
	if Belt.limit(inv.db, templateId) > 0 then
		for slot = 1, 5 do
			local there = inv.belt[slot]
			if
				there == nil
				or (there.templateId == templateId and there.quantity < Belt.limit(inv.db, templateId))
			then
				local ok, err = Belt.fromBag(inv, uid, slot, RaidPlayers.newUid())
				if not ok then
					RaidPlayers.notify(rp.player, "Can't: " .. tostring(err))
				end
				return
			end
		end
		RaidPlayers.notify(rp.player, "Your belt is full.")
		return
	end
	local row, why = usable(rp, templateId)
	if why then
		RaidPlayers.notify(rp.player, why)
		return
	elseif not row then
		equip(rp, uid, nil)
		return
	end
	begin(rp, row, function()
		local placed = inv.bag.placed[uid]
		if not placed then
			return false
		end
		placed.item.quantity -= 1
		if placed.item.quantity <= 0 then
			Inventory.removeFromBag(inv, uid)
		end
		return true
	end)
end

-- Keys 1-5: use one from that belt slot.
local function useBelt(rp: RaidPlayers.RaidPlayer, slot: number)
	local inv = rp.inventory
	local item = inv.belt[slot]
	if not item then
		return
	end
	local row, why = usable(rp, item.templateId)
	if why then
		RaidPlayers.notify(rp.player, why)
		return
	elseif not row then
		return
	end
	begin(rp, row, function()
		if inv.belt[slot] ~= item then
			return false -- moved meanwhile
		end
		return Belt.use(inv, slot) ~= nil
	end)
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
		elseif action == "usebelt" and typeof(a) == "number" then
			useBelt(rp, math.clamp(math.floor(a), 1, 5))
		elseif action == "frombelt" and typeof(a) == "number" then
			local ok, err = Belt.toBag(rp.inventory, math.clamp(math.floor(a), 1, 5))
			if not ok then
				RaidPlayers.notify(player, "Can't: " .. tostring(err))
			end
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
