--!strict
-- The potion belt (K-14, D-032): 5 slots used with keys 1 to 5. One kind of item per slot, stacking up to
-- its `belt_stack` (item_templates.csv; 0 means it doesn't go on a belt). What is on the belt is not in the
-- bag, but it weighs the same, drops with the body and extracts with the player: Inventory.allItems,
-- stats and toBody count it.
--
-- Nothing here creates or loses units. When only part of a stack fits, the part that moves gets the uid
-- the caller passes in, and Inventory.hooks tells the ledger (RaidLedger.split and merged).
local Inventory = require("./Inventory")

local Belt = {}

Belt.SLOTS = 5

type Item = Inventory.Item
type Inv = Inventory.Inventory

-- How many of this item one belt slot holds; 0 if it doesn't go on a belt.
function Belt.limit(db: Inventory.Db, templateId: string): number
	local t = db.templates[templateId]
	return if t then t.belt_stack else 0
end

local function isSlot(slot: any): boolean
	return type(slot) == "number" and slot >= 1 and slot <= Belt.SLOTS and slot % 1 == 0
end

local function sameKind(a: Item, b: Item): boolean
	return a.templateId == b.templateId and a.rarity == b.rarity
end

-- Put an item from anywhere (the bag, a body) into a slot. Returns how many units went on, or 0 and why
-- not. If all of them did, `item` is now on the belt or merged away (quantity 0), so take it out of
-- where it was; otherwise it keeps the rest. `newUid` names the new stack if this one is split.
function Belt.add(inv: Inv, item: Item, slot: number, newUid: string): (number, string?)
	local limit = Belt.limit(inv.db, item.templateId)
	if not isSlot(slot) then
		return 0, "unknown_slot"
	elseif limit == 0 then
		return 0, "not_a_belt_item"
	end
	local there = inv.belt[slot]
	if there == nil then
		if item.quantity <= limit then
			inv.belt[slot] = item
			return item.quantity, nil
		end
		inv.belt[slot] = Inventory.split(inv, item, limit, newUid)
		return limit, nil
	elseif not sameKind(there, item) then
		return 0, "slot_taken"
	end
	local n = math.min(item.quantity, limit - there.quantity)
	if n <= 0 then
		return 0, "slot_full"
	end
	Inventory.merge(inv, item, there, n)
	return n, nil
end

-- Bag to belt.
function Belt.fromBag(inv: Inv, uid: string, slot: number, newUid: string): (boolean, string?)
	local p = inv.bag.placed[uid]
	if p == nil then
		return false, "not_in_bag"
	end
	local whole = p.item.quantity
	local n, why = Belt.add(inv, p.item, slot, newUid)
	if n == whole then
		Inventory.removeFromBag(inv, uid)
	end
	return n > 0, why
end

-- Belt to bag. If only part of it fits, the rest stays on the belt.
function Belt.toBag(inv: Inv, slot: number): (boolean, string?)
	local item = inv.belt[slot]
	if item == nil then
		return false, "empty_slot"
	end
	if not Inventory.addToBag(inv, item) then
		return false, "bag_full"
	end
	inv.belt[slot] = nil
	return true, nil
end

-- Move between belt slots: swaps, or tops up a stack of the same kind.
function Belt.move(inv: Inv, from: number, to: number): (boolean, string?)
	if not isSlot(from) or not isSlot(to) then
		return false, "unknown_slot"
	end
	local a, b = inv.belt[from], inv.belt[to]
	if a == nil then
		return false, "empty_slot"
	elseif from == to then
		return true, nil
	end
	if b and sameKind(a, b) then
		local n = math.min(a.quantity, Belt.limit(inv.db, b.templateId) - b.quantity)
		if n > 0 then
			Inventory.merge(inv, a, b, n)
			inv.belt[from] = if a.quantity > 0 then a else nil
			return true, nil
		end
	end
	inv.belt[from], inv.belt[to] = b, a
	return true, nil
end

-- Use one unit from a slot. Returns the item it came from (quantity 0 if that was the last one) so the
-- server can apply its effect and tell the ledger (RaidLedger.spent).
function Belt.use(inv: Inv, slot: number): (Item?, string?)
	local item = inv.belt[slot]
	if item == nil then
		return nil, "empty_slot"
	end
	item.quantity -= 1
	if item.quantity <= 0 then
		inv.belt[slot] = nil
	end
	return item, nil
end

return Belt
