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
	require(G .. "Classes/Talents"),
	require(G .. "Classes/TalentEffects"),
	require(G .. "Classes/ClassRules"),
	Combat.rules(require(G .. "Combat/CombatRules"), require(G .. "Combat/Attacks"))
)
local db =
	Progression.db(require(G .. "Classes/XpRules"), curve, classRows, require(G .. "Enemies/Enemies"), rules)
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

	T.test("playing typical raids takes a new class to 15, one new ability every 3 levels", function()
		local p = Profile.new(1, profileDb)
		local raids, levels = 0, {}
		while p.classes.rogue.level < MAX do
			local events
			p, events = Progression.gain(p, "rogue", TYPICAL, db)
			raids += 1
			assert(raids < 200, "never reaches the cap")
			for _, e in events do
				table.insert(levels, e.level)
				T.eq(e.choice, e.level % 3 == 0, "a choice at level " .. e.level)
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
		T.eq(events[1].choice, false)
		T.eq(events[2].choice, true)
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

	T.test("every class starts with a full bar and can have everything by the cap", function()
		for _, class in classRows do
			local first = Progression.known(class.id, {}, db)
			T.eq(#first.abilities, class.ability_slots, "a new class is never weaker (D-027)")
			T.eq(#first.ultimates, 1)
			T.eq(rules.abilities[first.abilities[1]].signature, 1, "the signature is on Q")
			local pool = db.pool[class.id]
			T.eq(#pool, Progression.choices(MAX, db), "as many choices as there are abilities to choose")
			local all = Progression.known(class.id, pool, db)
			T.eq(#all.abilities, 8)
			T.eq(#all.ultimates, 2)
		end
	end)

	T.test("choices come at levels 3, 6, 9, 12 and 15, for abilities of the class it doesn't have", function()
		local function why(level: number, learned: { string }, id: string): string?
			return Progression.cannotLearn("mage", level, learned, id, db)
		end
		T.eq(why(1, {}, "mag_ward"), "no_choice_left")
		T.eq(why(3, {}, "mag_ward"), nil)
		T.eq(why(3, {}, "mag_false_dawn"), nil, "an ultimate can be chosen as early")
		T.eq(why(5, { "mag_ward" }, "mag_blink"), "no_choice_left")
		T.eq(why(6, { "mag_ward" }, "mag_blink"), nil)
		T.eq(why(6, { "mag_ward" }, "mag_ward"), "already_known")
		T.eq(why(15, {}, "mag_firebolt"), "unknown_ability", "it starts with that one")
		T.eq(why(15, {}, "war_hook"), "unknown_ability")
		T.eq(why(15, {}, "nonsense"), "unknown_ability")
	end)

	T.test("sidegrades only: level 15 has no more slots than level 1", function()
		for _, class in classRows do
			local all = Progression.known(class.id, db.pool[class.id], db)
			for _, level in { 1, 15 } do
				local learned = db.pool[class.id]
				local five = table.move(all.abilities, 1, class.ability_slots + 1, 1, {})
				T.eq(
					(select(2, Progression.validLoadout(class.id, level, learned, five, {}, nil, db))),
					"too many"
				)
				local first = db.starters[class.id]
				T.ok(Progression.validLoadout(class.id, level, {}, first.abilities, {}, first.ultimate, db))
			end
		end
	end)

	T.test("invalid loadouts are rejected", function()
		local function why(
			class: string,
			level: number,
			learned: { string },
			abilities: { string },
			talents: { string }?,
			ultimate: string?
		): string?
			local ok, err =
				Progression.validLoadout(class, level, learned, abilities, talents or {}, ultimate, db)
			T.eq(ok, err == nil)
			return err
		end
		T.eq(why("warrior", 1, {}, {}), nil, "empty slots are allowed")
		T.eq(why("warrior", 15, {}, { "war_hook" }), "locked war_hook", "a level alone doesn't give it")
		T.eq(why("warrior", 3, { "war_hook" }, { "war_hook" }), nil)
		T.eq(why("warrior", 15, { "mag_ward" }, { "mag_ward" }), "mag_ward belongs to another class")
		T.eq(why("warrior", 15, {}, { "war_iron_skin" }), "unknown war_iron_skin")
		T.eq(why("warrior", 15, {}, { "war_cleave", "war_cleave" }), "duplicate war_cleave")
		T.eq(why("bard", 1, {}, {}), "unknown class: bard")
		T.eq(why("warrior", 15, {}, { "war_groundbreaker" }), "war_groundbreaker is an ultimate")
		T.eq(why("warrior", 1, {}, {}, {}, "war_groundbreaker"), nil)
		T.eq(why("warrior", 15, {}, {}, {}, "war_standfast"), "locked war_standfast")
		T.eq(why("warrior", 3, { "war_standfast" }, {}, {}, "war_standfast"), nil)
		T.eq(why("warrior", 15, {}, {}, {}, "war_cleave"), "war_cleave is not an ultimate")
		T.eq(why("warrior", 15, {}, {}, {}, "mag_false_dawn"), "mag_false_dawn belongs to another class")
		-- talents: a point for every level
		T.eq(why("warrior", 1, {}, {}, { "war_blood_rush" }), nil)
		T.eq(why("warrior", 1, {}, {}, { "war_blood_rush", "war_cleave_reap" }), "too many talents")
		T.eq(why("warrior", 2, {}, {}, { "war_blood_rush", "war_cleave_reap" }), nil)
		T.eq(
			why("warrior", 2, {}, {}, { "war_cleave_whirl", "war_cleave_reap" }),
			"two talents on war_cleave"
		)
		T.eq(why("warrior", 9, {}, {}, { "war_hook_long" }), "locked war_hook_long", "not before the ability")
		T.eq(why("warrior", 9, { "war_hook" }, {}, { "war_hook_long" }), nil)
		T.eq(why("warrior", 9, {}, {}, { "mag_wildfire" }), "mag_wildfire belongs to another class")
	end)
end
