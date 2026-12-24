--!strict
-- The town crafter (K-17): recipes that turn materials and a little gold into bags, potions and belt
-- items. Pure: no Roblox services. Recipes are in Data/Town/recipes.csv; crafting goes through
-- Profile.trade, so materials are only used up when the item is made.
local Profile = require("./Profile")

local Crafting = {}

export type Recipe = {
	id: string,
	output: string,
	quantity: number,
	gold: number,
	inputs: { { templateId: string, quantity: number } },
}

export type Db = { profile: Profile.Db, list: { Recipe }, byId: { [string]: Recipe } }

function Crafting.db(profile: Profile.Db, recipeRows: { any }): Db
	local db: Db = { profile = profile, list = {}, byId = {} }
	for _, r in recipeRows do
		local recipe: Recipe =
			{ id = r.id, output = r.output, quantity = r.quantity, gold = r.gold, inputs = {} }
		for _, input in r.inputs do -- such as "mat_herbs:3"
			local parts = string.split(input, ":")
			table.insert(recipe.inputs, { templateId = parts[1], quantity = assert(tonumber(parts[2])) })
		end
		table.insert(db.list, recipe)
		db.byId[recipe.id] = recipe
	end
	return db
end

-- How many units of each template the player has at home (not in a raid).
function Crafting.owned(profile: Profile.Profile): { [string]: number }
	local out = {}
	for _, item in profile.items do
		if item.raid == nil then
			out[item.templateId] = (out[item.templateId] or 0) + item.quantity
		end
	end
	return out
end

-- What is lacking to make a recipe `times` times: template -> units, and gold. Empty and 0 if nothing.
function Crafting.missing(
	profile: Profile.Profile,
	recipe: Recipe,
	times: number
): ({ [string]: number }, number)
	local owned, out = Crafting.owned(profile), {}
	for _, input in recipe.inputs do
		local lack = input.quantity * times - (owned[input.templateId] or 0)
		if lack > 0 then
			out[input.templateId] = lack
		end
	end
	return out, math.max(0, recipe.gold * times - profile.gold)
end

-- How many times the player could make it now.
function Crafting.most(profile: Profile.Profile, recipe: Recipe): number
	local owned = Crafting.owned(profile)
	local n = if recipe.gold > 0 then math.floor(profile.gold / recipe.gold) else math.huge
	for _, input in recipe.inputs do
		n = math.min(n, math.floor((owned[input.templateId] or 0) / input.quantity))
	end
	return n
end

function Crafting.craft(
	profile: Profile.Profile,
	recipeId: string,
	times: number,
	db: Db,
	newUid: () -> string
): (Profile.Profile?, string?)
	local recipe = db.byId[recipeId]
	if recipe == nil then
		return nil, "unknown_recipe"
	elseif not (times >= 1 and times <= 100) or times % 1 ~= 0 then
		return nil, "bad_quantity"
	end
	local lack, gold = Crafting.missing(profile, recipe, times)
	if next(lack) then
		return nil, "missing_materials"
	elseif gold > 0 then
		return nil, "not_enough_gold"
	end
	local take: { [string]: number } = {}
	for _, input in recipe.inputs do
		local stacks = {}
		for uid, item in profile.items do
			if item.raid == nil and item.templateId == input.templateId then
				table.insert(stacks, { uid = uid, quantity = item.quantity })
			end
		end
		-- Small stacks first, which frees the most room.
		table.sort(stacks, function(a: any, b: any): boolean
			return if a.quantity == b.quantity then a.uid < b.uid else a.quantity < b.quantity
		end)
		local need = input.quantity * times
		for _, s in stacks do
			if need > 0 then
				take[s.uid] = math.min(need, s.quantity)
				need -= take[s.uid]
			end
		end
	end
	return Profile.trade(profile, db.profile, {
		gold = -recipe.gold * times,
		take = take,
		give = { { templateId = recipe.output, rarity = 1, quantity = recipe.quantity * times } },
	}, newUid)
end

return Crafting
