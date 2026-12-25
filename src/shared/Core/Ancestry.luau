--!strict
-- Ancestry (K-16, D-034, SPEC_R2_PLAYTEST_ADDITIONS section 7). A character's lineage is one to three
-- ancestries whose shares add up to 100. Each gives a small bonus scaled by its share and opens its
-- appearance options, whatever its share. Bonuses are free for everyone; "premium" options are looks
-- only. Pure: no Roblox services. Numbers in Data/Classes/ancestries.csv and ancestry_looks.csv.
local Ancestry = {}

Ancestry.MAX = 3
Ancestry.STEP = 25

export type Part = { id: string, share: number }
export type Lineage = { Part }
export type Look = { id: string, ancestry: string, kind: string, name: string, tier: string }

export type Db = {
	list: { any }, -- the rows of ancestries.csv, in menu order
	byId: { [string]: any },
	looks: { Look },
	lookById: { [string]: Look },
}

function Ancestry.db(rows: { any }, lookRows: { any }): Db
	local db: Db = { list = rows, byId = {}, looks = lookRows, lookById = {} }
	for _, r in rows do
		db.byId[r.id] = r
	end
	for _, l in lookRows do
		db.lookById[l.id] = l
	end
	return db
end

-- What a new character has until the player picks.
function Ancestry.default(): Lineage
	return { { id = "hearthkin", share = 100 } }
end

-- nil if the lineage is allowed, or why not. Safe on anything a client sends.
function Ancestry.check(lineage: any, db: Db): string?
	if type(lineage) ~= "table" or #lineage == 0 then
		return "no_ancestry"
	elseif #lineage > Ancestry.MAX then
		return "too_many"
	end
	local total, seen, count = 0, {}, 0
	for _ in lineage do
		count += 1
	end
	if count ~= #lineage then
		return "bad_lineage"
	end
	for _, part in lineage do
		if type(part) ~= "table" or type(part.id) ~= "string" or db.byId[part.id] == nil then
			return "unknown_ancestry"
		elseif seen[part.id] then
			return "duplicate"
		elseif type(part.share) ~= "number" or not (part.share > 0) or part.share % Ancestry.STEP ~= 0 then
			return "bad_share"
		end
		seen[part.id] = true
		total += part.share
	end
	return if total ~= 100 then "bad_total" else nil
end

-- The combined bonus table: stat -> value. The stat names are the ones talents and affixes use, so the
-- caller adds them to those.
function Ancestry.bonuses(lineage: Lineage, db: Db): { [string]: number }
	local out = {}
	for _, part in lineage do
		local row = db.byId[part.id]
		if row then
			out[row.stat] = (out[row.stat] or 0) + row.value * part.share / 100
		end
	end
	return out
end

-- Every option this lineage opens, free and premium.
function Ancestry.looks(lineage: Lineage, db: Db): { Look }
	local has, out = {}, {}
	for _, part in lineage do
		has[part.id] = true
	end
	for _, look in db.looks do
		if has[look.ancestry] then
			table.insert(out, look)
		end
	end
	return out
end

-- May a character of this lineage wear these options? At most one of each kind. `owned` lists premium
-- options the player has; nothing gives any yet, so leave it out. Returns nil, or why not.
function Ancestry.checkLooks(picks: any, lineage: Lineage, db: Db, owned: { [string]: boolean }?): string?
	if type(picks) ~= "table" then
		return "bad_looks"
	end
	local has, kinds = {}, {}
	for _, part in lineage do
		has[part.id] = true
	end
	for _, id in picks do
		local look = if type(id) == "string" then db.lookById[id] else nil
		if look == nil then
			return "unknown_look"
		elseif not has[look.ancestry] then
			return "wrong_ancestry"
		elseif kinds[look.kind] then
			return "same_kind"
		elseif look.tier ~= "free" and not (owned and owned[look.id]) then
			return "not_owned"
		end
		kinds[look.kind] = true
	end
	return nil
end

-- The options that still fit after the lineage changed; the first of a kind stays.
function Ancestry.keepLooks(
	picks: { string },
	lineage: Lineage,
	db: Db,
	owned: { [string]: boolean }?
): { string }
	local out = {}
	for _, id in picks do
		table.insert(out, id)
		if Ancestry.checkLooks(out, lineage, db, owned) then
			table.remove(out)
		end
	end
	return out
end

-- One short string for the profile, such as "ashkin:50,fenwalker:25,veilborn:25".
function Ancestry.encode(lineage: Lineage): string
	local parts = {}
	for _, part in lineage do
		table.insert(parts, `{part.id}:{part.share}`)
	end
	return table.concat(parts, ",")
end

-- Read it back. Anything that isn't a valid lineage gives the default one.
function Ancestry.decode(text: any, db: Db): Lineage
	local lineage: Lineage = {}
	if type(text) == "string" then
		for _, piece in string.split(text, ",") do
			local id, share = string.match(piece, "^([%w_]+):(%d+)$")
			table.insert(lineage, { id = id or "", share = tonumber(share) or 0 })
		end
	end
	return if Ancestry.check(lineage, db) == nil then lineage else Ancestry.default()
end

return Ancestry
