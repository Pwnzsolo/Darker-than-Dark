local Unlocks = require("../../src/shared/Core/Unlocks")
local rows: any = require("../../src/shared/Data/Generated/Classes/Unlocks")

local function player(change: { [string]: any }?): any
	local out: any = {
		unlocked = {},
		classes = { warrior = { level = 1 }, mage = { level = 1 } },
		contracts = { steps = {} },
	}
	for k, v in change or {} do
		out[k] = v
	end
	return out
end

return function(T)
	local function earns(p: any, raid: any?): string
		return table.concat(Unlocks.earned(rows, p, raid), " ")
	end

	T.test("unlocks: three classes are open from the start, the others are not", function()
		local open = {}
		for _, row in rows do
			if Unlocks.isOpen(rows, {}, row.class) then
				table.insert(open, row.class)
			end
		end
		T.eq(table.concat(open, " "), "warrior ranger cleric")
		T.ok(Unlocks.isOpen(rows, { mage = true }, "mage"))
		T.eq(earns(player()), "", "a new player has earned nothing")
	end)

	T.test("unlocks: each deed opens its class, and only once", function()
		T.eq(earns(player({ classes = { cleric = { level = 3 } } })), "")
		T.eq(earns(player({ classes = { cleric = { level = 4 } } })), "mage", "any class counts")
		T.eq(earns(player({ classes = { cleric = { level = 10 } } })), "mage", "but not for this one")
		T.eq(earns(player({ classes = { warrior = { level = 10 } } })), "mage shadow_knight")
		T.eq(
			earns(player({ classes = { warrior = { level = 10 } }, unlocked = { mage = true } })),
			"shadow_knight"
		)
		T.eq(earns(player({ contracts = { steps = { wickwardens = 2, ropewrights = 6 } } })), "")
		T.eq(earns(player({ contracts = { steps = { wickwardens = 3 } } })), "paladin")
	end)

	T.test("unlocks: what was done in a raid only counts for those who get out", function()
		T.eq(earns(player(), nil), "")
		T.eq(earns(player(), { kills = {}, value = 499 }), "")
		T.eq(earns(player(), { kills = {}, value = 500 }), "rogue")
		T.eq(earns(player(), { kills = { en_countess = 1 }, value = 0 }), "necromancer")
	end)
end
