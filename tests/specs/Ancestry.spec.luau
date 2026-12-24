local Ancestry = require("../../src/shared/Core/Ancestry")
local db = Ancestry.db(
	require("../../src/shared/Data/Generated/Classes/Ancestries") :: any,
	require("../../src/shared/Data/Generated/Classes/AncestryLooks") :: any
)

local function L(...: any): any
	local out, args = {}, { ... }
	for i = 1, #args, 2 do
		table.insert(out, { id = args[i], share = args[i + 1] })
	end
	return out
end

-- Every lineage there is: 6 pure, 45 of two and 60 of three.
local function all(): { any }
	local out, ids = {}, db.list
	for i, a in ids do
		table.insert(out, L(a.id, 100))
		for j, b in ids do
			if j ~= i then
				table.insert(out, L(a.id, 75, b.id, 25))
				if j > i then
					table.insert(out, L(a.id, 50, b.id, 50))
				end
				for k = j + 1, #ids do
					if k ~= i then
						table.insert(out, L(a.id, 50, b.id, 25, ids[k].id, 25))
					end
				end
			end
		end
	end
	return out
end

return function(T)
	T.test("ancestry: one to three, in steps of 25, adding up to 100", function()
		for _, case in
			{
				{ L("ashkin", 100), nil },
				{ L("ashkin", 75, "veilborn", 25), nil },
				{ L("ashkin", 50, "fenwalker", 25, "veilborn", 25), nil },
				{ {}, "no_ancestry" },
				{ L("ashkin", 25, "fenwalker", 25, "veilborn", 25, "thornfolk", 25), "too_many" },
				{ L("ashkin", 50, "ashkin", 50), "duplicate" },
				{ L("ashkin", 60, "veilborn", 40), "bad_share" },
				{ L("ashkin", 125, "veilborn", -25), "bad_share" },
				{ L("ashkin", 0 / 0), "bad_share" },
				{ L("ashkin", 100, "veilborn", 0), "bad_share" },
				{ L("ashkin", 50, "veilborn", 25), "bad_total" },
				{ L("ashkin", 200), "bad_total" },
				{ L("dragon", 100), "unknown_ancestry" },
				{ "ashkin", "no_ancestry" },
				{ { "ashkin" }, "unknown_ancestry" },
				{ { { id = "ashkin", share = 100 }, extra = 1 }, "bad_lineage" },
			} :: { any }
		do
			T.eq(Ancestry.check(case[1], db), case[2])
		end
		T.eq(Ancestry.check(Ancestry.default(), db), nil)
	end)

	T.test("ancestry: bonuses scale with the share", function()
		local b = Ancestry.bonuses(L("ashkin", 50, "fenwalker", 25, "hearthkin", 25), db)
		T.ok(math.abs(b.burn_taken_pct + 12) < 1e-9)
		T.ok(math.abs(b.footstep_noise_pct + 4) < 1e-9)
		T.ok(math.abs(b.carry_capacity_kg - 1) < 1e-9)
		T.eq(b.dark_vision, nil)
	end)

	T.test("ancestry: every lineage is allowed, saves, and gives 100% of a bonus in total", function()
		local list = all()
		T.eq(#list, 6 + 30 + 15 + 60)
		for _, lineage in list do
			T.eq(Ancestry.check(lineage, db), nil)
			T.eq(Ancestry.encode(Ancestry.decode(Ancestry.encode(lineage), db)), Ancestry.encode(lineage))
			local bonuses, total = Ancestry.bonuses(lineage, db), 0
			for _, row in db.list do
				total += (bonuses[row.stat] or 0) / row.value
			end
			T.ok(math.abs(total - 1) < 1e-9, "mixing is worth neither more nor less")
		end
	end)

	T.test("ancestry: bad saves give the default lineage", function()
		for _, text in
			{ "", "ashkin", "ashkin:50", "ashkin:50,,veilborn:50", "dragon:100", 7, false } :: { any }
		do
			T.eq(Ancestry.encode(Ancestry.decode(text, db)), "hearthkin:100")
		end
	end)

	T.test("ancestry: looks come from the lineage, one of each kind, premium only if owned", function()
		local mix = L("ashkin", 75, "veilborn", 25)
		for _, look in Ancestry.looks(mix, db) do
			T.ok(look.ancestry == "ashkin" or look.ancestry == "veilborn")
		end
		T.eq(Ancestry.checkLooks({ "ash_eyes", "vei_marks", "ash_horns" }, mix, db), nil)
		T.eq(Ancestry.checkLooks({}, mix, db), nil)
		T.eq(Ancestry.checkLooks({ "ash_eyes", "vei_eyes" }, mix, db), "same_kind")
		T.eq(Ancestry.checkLooks({ "fen_ears" }, mix, db), "wrong_ancestry")
		T.eq(Ancestry.checkLooks({ "ash_crown" }, mix, db), "not_owned")
		T.eq(Ancestry.checkLooks({ "ash_crown" }, mix, db, { ash_crown = true }), nil)
		T.eq(Ancestry.checkLooks({ "nope" }, mix, db), "unknown_look")
		T.eq(Ancestry.checkLooks("ash_eyes", mix, db), "bad_looks")
	end)

	T.test("ancestry: looks that no longer fit come off when the lineage changes", function()
		local kept = Ancestry.keepLooks({ "ash_eyes", "vei_marks", "fen_ears" }, L("veilborn", 100), db)
		T.eq(table.concat(kept, ","), "vei_marks")
	end)
end
