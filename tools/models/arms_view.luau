-- What a player sees of their own arms, without Studio: places the view model with the game's own code and writes it to
-- build/models/arms_view.json for arms_view.py. Run from the repo root: lune run tools/models/arms_view.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local FakeRoblox = require("../../tests/FakeRoblox")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local world = FakeRoblox.new({ name = "PC", w = 1280, h = 720, touch = false, menu = 104 })
local ViewModel, ArmPose = world.require("ViewModel"), world.require("ArmPose")
local ItemModels, Db = world.shared("ItemModels"), world.shared("Data/Db")

local VIEWS = {
	{ "idle", "wpn_arming_sword", "bare", { "Bare", "Rolled" } },
	{ "windup_left", "wpn_arming_sword", "leather", { "Leather" } },
	{ "active_left", "wpn_arming_sword", "leather", { "Leather" }, 0.5 },
	{ "active_overhead", "wpn_arming_sword", "leather", { "Leather" } },
	{ "block", "wpn_longsword", "plate", { "Plate" } },
	{ "windup_overhead", "wpn_longsword", "plate", { "Plate" } },
	{ "idle", "wpn_longsword", "plate", { "Mail" } },
	{ "active_stab", "wpn_dirk", "wraps", { "Gambeson" } },
	{ "active_cast", "wpn_ash_staff", "wraps", { "Robe" } },
	{ "active_raise", "wpn_arming_sword", "bare", { "Bare", "Rolled" } },
	{ "bow_draw", "wpn_short_bow", "leather", { "Leather" } },
	{ "windup_aim", "wpn_hand_crossbow", "leather", { "Leather" } },
	{ "aim_idle", "wpn_hand_crossbow", "leather", { "Leather" } },
	{ "active_stab", "wpn_longsword", "bare", { "Mail" } },
	{ "idle", "wpn_arming_sword", "plate", { "Mail" }, nil, "off_heater_shield" },
	{ "guard", "wpn_arming_sword", "plate", { "Mail" }, nil, "off_heater_shield" },
	{ "active_left", "wpn_arming_sword", "leather", { "Leather" }, 0.5, "off_heater_shield" },
	{ "guard", "wpn_dirk", "leather", { "Leather" }, nil, "off_buckler" },
	{ "idle", "wpn_dirk", "leather", { "Leather" }, nil, "off_buckler" },
	{ "idle", "wpn_cinder_rod", "wraps", { "Robe" }, nil, "off_spell_tome" },
	{ "idle", "wpn_arming_sword", "leather", { "Leather" }, nil, "use_torch" },
	{ "idle", "wpn_dirk", "bare", { "Bare", "Rolled" }, nil, "use_lantern" },
	{ "block", "wpn_arming_sword", "leather", { "Leather" }, nil, "use_torch" },
	{ "climb", nil, "leather", { "Gambeson" } },
}

local function nums(cf: any): { number }
	return { cf:GetComponents() }
end
local function v3(v: any): { number }
	return { v.X, v.Y, v.Z }
end
local out = {}
for _, v in VIEWS do
	local key, weapon, set, sleeves, part = v[1], v[2], v[3], v[4], v[5]
	local t = weapon and Db.items.templates[weapon]
	assert(not weapon or t, weapon)
	local pose = ViewModel.POSE[key]
	if part then
		pose = ViewModel.POSE[string.gsub(key, "^active", "windup")]:Lerp(pose, part)
	end
	local family = t and t.family
	local second = ArmPose.second(family)
	local bow = string.match(key, "^bow") ~= nil
	local free, fist = ArmPose.free(key), false
	local hold = 1
	if key == "climb" then
		pose, free = ArmPose.climb(0.25)
		fist = true
	elseif second then
		free, fist = pose * CFrame.new(0, second, 0), true
	elseif bow then
		free, fist, hold = ArmPose.STRING_DRAWN, true, -1
	end
	local o = v[6] and Db.items.templates[v[6]]
	local off, scale = nil, ViewModel.SCALE
	if o and ItemModels.isShield(o) then
		off, scale = ArmPose.shield(if key == "guard" then "block" else key), ViewModel.SHIELD_SCALE
		free, fist = off * ArmPose.BAR, true
	elseif o and o.family == "light" then
		free, fist = if v[6] == "use_lantern" then ArmPose.lantern(key) else ArmPose.torch(key), true
		off = if v[6] == "use_lantern" then CFrame.new(free.Position) else free
	elseif o then
		off, fist = free * ArmPose.BOOK, true
	end
	local scene = { name = key .. " " .. (weapon or ""), arms = {}, parts = {} }
	for _, h in { { pose, hold, true }, { free, -hold, fist } } do
		local p = ArmPose.solve(h[1], ArmPose.elbow(h[2]), h[2])
		table.insert(scene.arms, {
			set = set,
			hand = (if h[2] > 0 then "Right" else "Left") .. (if h[3] then "Fist" else "Open"),
			at = nums(p.hand),
			sleeves = sleeves,
			sleeve = nums(p.sleeve),
			stretch = p.stretch,
		})
	end
	if t then
		for _, p in ItemModels.build(t):GetChildren() do
			local shaped, shape = pcall(function()
				return p.Shape
			end)
			local cf = p.CFrame
			local half = if p.Name == "StringUp" then 1 elseif p.Name == "StringDown" then -1 else nil
			if half then -- the string runs to the hand that holds it
				local tip = ItemModels.BOW_TIP * Vector3.new(1, half, 1) * ViewModel.SCALE
				local mid, long = ArmPose.string(pose, tip, free.Position)
				table.insert(scene.parts, {
					at = nums(mid),
					size = { 0.03, long, 0.03 },
					color = { 0.8, 0.8, 0.7 },
					metal = false,
					shape = "Block",
				})
				continue
			end
			table.insert(scene.parts, {
				at = nums(pose * (cf - cf.Position + cf.Position * ViewModel.SCALE)),
				size = v3(p.Size * ViewModel.SCALE),
				color = { p.Color.R, p.Color.G, p.Color.B },
				clear = p.Transparency,
				neon = p.Name == "Flame",
				metal = p.Material == roblox.Enum.Material.Metal,
				shape = if shaped and shape then shape.Name else "Block",
			})
		end
	end
	if o then
		for _, p in ItemModels.build(o):GetChildren() do
			local shaped, shape = pcall(function()
				return p.Shape
			end)
			local cf = p.CFrame
			table.insert(scene.parts, {
				at = nums(off * (cf - cf.Position + cf.Position * scale)),
				size = v3(p.Size * scale),
				color = { p.Color.R, p.Color.G, p.Color.B },
				clear = p.Transparency,
				neon = p.Name == "Flame",
				metal = p.Material == roblox.Enum.Material.Metal,
				shape = if shaped and shape then shape.Name else "Block",
			})
		end
	end
	table.insert(out, scene)
end
fs.writeFile("build/models/arms_view.json", serde.encode("json", { scale = ArmPose.SCALE, views = out }))
print("wrote build/models/arms_view.json", #out)
