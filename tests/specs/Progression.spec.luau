local Combat = require("../../src/shared/Core/Combat")
local Abilities = require("../../src/shared/Core/Abilities")
local Inventory = require("../../src/shared/Core/Inventory")
local Profile = require("../../src/shared/Core/Profile")
local Progression = require("../../src/shared/Core/Progression")
local G = "../../src/shared/Data/Generated/"
local classRows = require(G .. "Classes/Classes")
local curve = require(G .. "Classes/XpCurve")
local rules = Abilities.rules(
	require(G .. "Classes/Abilities"),
	require(G .. "Classes/Effects"),
	require(G .. "Classes/Perks"),
	require(G .. "Classes/ClassRules"),
	Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
)
local db = Progression.db(
	require(G .. "Classes/XpRules"),
	curve,
	require(G .. "Classes/Unlocks"),
	classRows,
	require(G .. "Enemies/Enemies"),
	rules
)
local profileDb = Profile.db(
	Inventory.db(
		require(G .. "Items/ItemTemplates"),
		require(G .. "Items/Bags"),
		require(G .. "Items/CarryRules")
	),
	require(G .. "Profile/Rules"),
	classRows,
	require(G .. "Items/Rarities")
)

local MAX = 15
-- The raid the curve is tuned around (see the notes in xp_curve.csv): 200 XP.
local TYPICAL = {
	extracted = true,
	seconds = 1200,
	kills = { en_hollowed = 5, en_lampwraith = 1, en_choir_sister = 1 },
}

local function raid(extracted: boolean, seconds: number, kills: any?): any
	return { extracted = extracted, seconds = seconds, kills = kills or {} }
end

return function(T)
	T.test(
		"curve rises, reaches 15, and takes 3 to 4 raids a level early and about 8 near the cap",
		function()
			T.eq(#curve, MAX)
			T.eq(Progression.xpFor(TYPICAL, db), 200)
			for level = 1, MAX - 1 do
				T.eq(curve[level].level, level)
				T.ok(
					level == 1 or curve[level].xp_to_next >= curve[level - 1].xp_to_next,
					"never gets easier"
				)
			end
			for level = 1, 5 do
				local raids = curve[level].xp_to_next / 200
				T.ok(raids >= 3 and raids <= 4, "level " .. level)
			end
			T.eq(curve[MAX - 1].xp_to_next / 200, 8)
		end
	)

	T.test("playing typical raids takes a new class to 15, one unlock every 2 levels", function()
		local p = Profile.new(1, profileDb)
		local raids, levels = 0, {}
		while p.classes.rogue.level < MAX do
			local events
			p, events = Progression.gain(p, "rogue", TYPICAL, db)
			raids += 1
			assert(raids < 200, "never reaches the cap")
			for _, e in events do
				table.insert(levels, e.level)
				T.eq(#e.unlocked, e.level % 2, "unlocks at level " .. e.level)
			end
			assert(Profile.validate(p, profileDb))
		end
		T.eq(#levels, MAX - 1, "every level is announced once")
		T.eq(raids, 75)
		T.eq(p.classes.warrior.level, 1, "other classes are untouched")
	end)

	T.test("XP counts extraction, kills, and a long raid that ended in death", function()
		T.eq(Progression.xpFor(raid(true, 60), db), 100)
		T.eq(Progression.xpFor(raid(false, 60), db), 0)
		T.eq(Progression.xpFor(raid(false, 899), db), 0)
		T.eq(Progression.xpFor(raid(false, 900), db), 40)
		T.eq(Progression.xpFor(raid(true, 900), db), 100, "not both")
		T.eq(Progression.xpFor(raid(false, 60, { en_abbess = 1, en_hollowed = 2 }), db), 520)
	end)

	T.test("one raid can give several levels, the rest carries over, and XP stops at the cap", function()
		local p = Profile.new(1, profileDb)
		local out, events = Progression.gain(p, "mage", raid(true, 60, { en_abbess = 3 }), db) -- 1600 XP
		T.eq(#events, 2)
		T.eq(events[1].level, 2)
		T.eq(events[2].level, 3)
		T.eq(events[2].unlocked[1], "mag_wildfire")
		T.eq(out.classes.mage.xp, 1600 - curve[1].xp_to_next - curve[2].xp_to_next)
		T.eq(p.classes.mage.level, 1, "the original is left alone")
		T.eq(p.classes.mage.xp, 0)

		out, events = Progression.gain(p, "mage", raid(true, 60, { en_abbess = 1000 }), db)
		T.eq(out.classes.mage.level, MAX)
		T.eq(out.classes.mage.xp, 0)
		T.eq(#events, MAX - 1)
		out, events = Progression.gain(out, "mage", TYPICAL, db)
		T.eq(out.classes.mage.level, MAX)
		T.eq(#events, 0)
		assert(Profile.validate(out, profileDb))
	end)

	T.test("a class missing from an old profile starts at level 1", function()
		local p = Profile.new(1, profileDb)
		p.classes.ranger = nil
		local out = Progression.gain(p, "ranger", TYPICAL, db)
		T.eq(out.classes.ranger.level, 1)
		T.eq(out.classes.ranger.xp, 200)
	end)

	T.test("bad raid summaries change nothing", function()
		local p = Profile.new(1, profileDb)
		for _, kills in { { en_nobody = 1 }, { en_abbess = -1 }, { en_abbess = 0.5 }, { en_abbess = 0 / 0 } } do
			local out, events, err = Progression.gain(p, "mage", raid(true, 60, kills), db)
			T.eq(out, nil)
			T.eq(#events, 0)
			T.ok(err)
		end
		T.ok((select(3, Progression.gain(p, "bard", TYPICAL, db))))
	end)

	T.test("unlock counts match the spec for every class at every level", function()
		for _, class in classRows do
			local before = 0
			for level = 1, MAX do
				local have = Progression.unlocked(class.id, level, db)
				local total = #have.abilities + #have.ultimates + #have.perks
				T.eq(total, 9 + (level - 1) // 2, class.id .. " at level " .. level)
				T.ok(total >= before, "nothing is taken away")
				before = total
				if level == 1 then
					T.eq(#have.abilities, 4, "signature and 3 abilities")
					T.eq(#have.ultimates, 1)
					T.eq(#have.perks, 4)
					T.eq(rules.abilities[have.abilities[1]].class, class.id)
				end
			end
			local all = Progression.unlocked(class.id, MAX, db)
			T.eq(#all.abilities, 6, "every ability is open by the cap")
			T.eq(#all.perks, 8, "and every perk")
			T.eq(#all.ultimates, 2, "and both ultimates")
			local signatures = 0
			for _, id in Progression.unlocked(class.id, 1, db).abilities do
				signatures += rules.abilities[id].signature
			end
			T.eq(signatures, 1)
		end
	end)

	T.test("sidegrades only: level 15 has no more slots than level 1", function()
		local L1 = { "war_hold_the_line", "war_shield_charge", "war_cleave", "war_war_cry" }
		local perks = { "war_plate_trained", "war_heavy_hands" }
		T.ok(Progression.validLoadout("warrior", 1, L1, perks, "war_standfast", db))
		T.ok(
			Progression.validLoadout("warrior", 15, L1, perks, "war_standfast", db),
			"a level-1 loadout stays valid"
		)
		for _, class in classRows do
			for _, level in { 1, 15 } do
				-- One more than the slots allow is refused at both levels, for the same reason.
				local have = Progression.unlocked(class.id, 15, db)
				local tooMany = table.move(have.abilities, 1, class.ability_slots + 1, 1, {})
				T.eq((select(2, Progression.validLoadout(class.id, level, tooMany, {}, nil, db))), "too many")
				tooMany = table.move(have.perks, 1, class.perk_slots + 1, 1, {})
				T.eq((select(2, Progression.validLoadout(class.id, level, {}, tooMany, nil, db))), "too many")
			end
			-- A new class can fill every slot, so it is never weaker (D-027).
			local new = Progression.unlocked(class.id, 1, db)
			T.eq(#new.abilities, class.ability_slots)
			T.eq(#new.perks, class.perk_slots)
			local ok, err =
				Progression.validLoadout(class.id, 1, new.abilities, new.perks, new.ultimates[1], db)
			T.ok(ok, err)
		end
	end)

	T.test("invalid loadouts are rejected", function()
		local function why(
			class: string,
			level: number,
			abilities: { string },
			perks: { string },
			ultimate: string?
		): string?
			local ok, err = Progression.validLoadout(class, level, abilities, perks, ultimate, db)
			T.eq(ok, err == nil)
			return err
		end
		T.eq(why("warrior", 1, {}, {}), nil, "empty slots are allowed")
		T.eq(why("warrior", 12, { "war_brace" }, {}), "locked war_brace")
		T.eq(why("warrior", 13, { "war_brace" }, {}), nil)
		T.eq(why("warrior", 2, {}, { "war_unbreakable" }), "locked war_unbreakable")
		T.eq(why("warrior", 15, { "mag_ward" }, {}), "mag_ward belongs to another class")
		T.eq(why("warrior", 15, { "war_iron_skin" }, {}), "unknown war_iron_skin", "a perk is not an ability")
		T.eq(why("warrior", 15, { "war_cleave", "war_cleave" }, {}), "duplicate war_cleave")
		T.eq(why("bard", 1, {}, {}), "unknown class: bard")
		T.eq(why("warrior", 15, { "war_standfast" }, {}), "war_standfast is an ultimate")
		T.eq(why("warrior", 1, {}, {}, "war_standfast"), nil)
		T.eq(why("warrior", 8, {}, {}, "war_groundbreaker"), "locked war_groundbreaker")
		T.eq(why("warrior", 9, {}, {}, "war_groundbreaker"), nil)
		T.eq(why("warrior", 15, {}, {}, "war_cleave"), "war_cleave is not an ultimate")
		T.eq(why("warrior", 15, {}, {}, "mag_false_dawn"), "mag_false_dawn belongs to another class")
		T.eq(
			why("mage", 15, { "mag_firebolt", "mag_chain_lightning" }, {}, "mag_winters_hold"),
			"too many paths"
		)
		T.eq(why("mage", 15, { "mag_firebolt", "mag_frost_lance", "mag_ward" }, {}), nil, "2 of 3 paths")
		T.eq(
			why("mage", 15, { "mag_firebolt", "mag_frost_lance", "mag_chain_lightning" }, {}),
			"too many paths"
		)
		T.eq(why("mage", 15, { "mag_firebolt", "mag_frost_lance" }, { "mag_conductor" }), "too many paths")
	end)
end
