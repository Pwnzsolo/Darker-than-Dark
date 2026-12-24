--!strict
-- The keyring (K-14, D-032): keys take no bag space and are used by themselves on the right lock. Which
-- key opens a lock, and whether it breaks, is in Data/World/locks.csv; a chest, door or descent only
-- names its lock id. Inventory puts keys here when they are looted (Inventory.addToBag).
local Inventory = require("./Inventory")

local Keyring = {}

export type Locks = { [string]: any }

function Keyring.locks(rows: { any }): Locks
	local byId = {}
	for _, row in rows do
		byId[row.id] = row
	end
	return byId
end

-- The key for a lock, or nil. With several, always the same one.
function Keyring.find(ring: { [string]: Inventory.Item }, locks: Locks, lockId: string): Inventory.Item?
	local lock = locks[lockId]
	if lock == nil then
		return nil
	end
	local best: Inventory.Item? = nil
	for uid, item in ring do
		if item.templateId == lock.key and (best == nil or uid < best.uid) then
			best = item
		end
	end
	return best
end

-- Open a lock. Returns the key used, and whether it broke: then it is off the ring with quantity 0, and
-- the ledger needs to know (RaidLedger.spent). Nil and why not otherwise.
function Keyring.open(
	inv: Inventory.Inventory,
	locks: Locks,
	lockId: string
): (Inventory.Item?, boolean, string?)
	if locks[lockId] == nil then
		return nil, false, "unknown_lock"
	end
	local key = Keyring.find(inv.keys, locks, lockId)
	if key == nil then
		return nil, false, "no_key"
	end
	if locks[lockId].single_use == 1 then
		inv.keys[key.uid] = nil
		key.quantity = 0
		return key, true, nil
	end
	return key, false, nil
end

return Keyring
