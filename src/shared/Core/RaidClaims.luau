--!strict
-- Who brought what into a raid (D-046). Pure. A player's saved profile keeps their gear marked "in this raid" until it
-- is saved again after the raid. Until then a crash would give it back to them, so whoever wants to keep one of those
-- things has to claim it first (Core/SaveRecord). Once the owner's own save says it is gone, nobody needs to ask.
--
-- It watches the very tables that Core/Inventory moves around, so units poured from one stack into another are noticed.
local Inventory = require("./Inventory")

local RaidClaims = {}

type Owned = { userId: number, item: Inventory.Item, units: number } -- units: what the owner's save would give back

export type Claims = {
	raidId: string,
	owned: { [string]: Owned }, -- by uid
	left: { [string]: number }, -- claimed so far, see SaveRecord.Raid
	asked: boolean, -- the raid's record may exist
	over: boolean, -- nobody is in the raid any more
}

function RaidClaims.new(raidId: string): Claims
	return { raidId = raidId, owned = {}, left = {}, asked = false, over = false }
end

-- Someone goes in, and their saved profile says so. `items` are the ones in the profile, `inv` what they play with.
function RaidClaims.enter(c: Claims, userId: number, items: { [string]: any }, inv: Inventory.Inventory)
	for _, item in Inventory.allItems(inv) do
		local own = items[item.uid]
		if own and own.raid == c.raidId then
			c.owned[item.uid] = { userId = userId, item = item, units = own.quantity }
		end
	end
end

-- The owner's save no longer has the mark: their things are settled, whoever has them now.
function RaidClaims.settled(c: Claims, userId: number)
	for uid, o in c.owned do
		if o.userId == userId then
			c.owned[uid] = nil
		end
	end
end

-- What has to be claimed before this player may keep everything in `inv`; nil if nothing. From here on the owner is not
-- given these things by this server, whether the claim works out or not.
function RaidClaims.need(c: Claims, userId: number, inv: Inventory.Inventory): { [string]: number }?
	local carried: { [string]: boolean } = {}
	local kinds: { [string]: boolean } = {}
	for _, item in Inventory.allItems(inv) do
		carried[item.uid], kinds[item.templateId] = true, true
	end
	local out: { [string]: number } = {}
	for uid, o in c.owned do
		if o.userId ~= userId then
			local units = if carried[uid] then 0 else o.item.quantity
			-- a stack that shrank may have been poured into one of the same kind
			if units < o.units and (carried[uid] or kinds[o.item.templateId]) then
				out[uid] = units
				c.left[uid] = units
			end
		end
	end
	if next(out) == nil then
		return nil
	end
	c.asked = true
	return out
end

-- The claim is in: these units are gone from their owner for good.
function RaidClaims.granted(c: Claims, need: { [string]: number }, refused: { [string]: boolean })
	for uid, units in need do
		local o = c.owned[uid]
		if o and not refused[uid] then
			o.units = units
		end
	end
end

local function takeOut(inv: Inventory.Inventory, uid: string)
	Inventory.removeFromBag(inv, uid)
	inv.keys[uid] = nil
	for _, places in { inv.equipped :: any, inv.belt :: any } do
		for slot, item in places do
			if item.uid == uid then
				places[slot] = nil
			end
		end
	end
end

-- Refused: take these things off the player who is on the way out. For a stack that was poured out, take as many units
-- of its kind. Only call it on an inventory that is about to be settled: a worn bag goes without a repack.
function RaidClaims.drop(
	c: Claims,
	inv: Inventory.Inventory,
	need: { [string]: number },
	refused: { [string]: boolean }
)
	for uid in refused do
		local o = c.owned[uid]
		local over = if o then o.units - (need[uid] or 0) else 0
		for _, item in Inventory.allItems(inv) do
			if item.uid == uid then
				over -= item.quantity
				takeOut(inv, uid)
			end
		end
		for _, item in if o then Inventory.allItems(inv) else {} do
			if over > 0 and item.templateId == o.item.templateId then
				local n = math.min(over, item.quantity)
				over -= n
				item.quantity -= n
				if item.quantity == 0 then
					takeOut(inv, item.uid)
				end
			end
		end
	end
end

-- Everyone who brought something is settled: nobody will ask about this raid again.
function RaidClaims.done(c: Claims): boolean
	return next(c.owned) == nil
end

return RaidClaims
