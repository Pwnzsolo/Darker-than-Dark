-- Assembles the uploaded meshes and textures into models Rojo can sync.
-- Reads build/models/<name>/rig.json and assets/models/ids.json; writes assets/models/{monsters,props}/<name>.rbxm
-- and src/shared/Art.luau (tiling patterns). Run from the repo root: lune run tools/models/build.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local V3, CF, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local OUT = "assets/models"
local ids = serde.decode("json", fs.readFile(OUT .. "/ids.json"))

-- enemy id for each sculpted creature
local MONSTERS = {
	hollowed = "en_hollowed",
	bonewright = "en_bonewright",
	ghost = "en_lampwraith",
	thrall = "en_thrall",
	werewolf = "en_werewolf",
	vampire = "en_vampire",
	goblin = "en_goblin",
	ooze = "en_ooze_cube",
	gnoll = "en_gnoll",
	troll = "en_troll",
	imp = "en_imp",
	demon = "en_demon_brute",
	golem = "en_stone_golem",
	geode = "en_geode",
	velmora = "en_countess",
	mossback = "en_troll_king",
	ashmaw = "en_archfiend",
}
-- R15 joints: motor name, the part it moves, the part it hangs from, and the joint it turns about
local MOTORS = {
	{ "Root", "LowerTorso", "HumanoidRootPart", nil },
	{ "Waist", "UpperTorso", "LowerTorso", "Waist" },
	{ "Neck", "Head", "UpperTorso", "Neck" },
	-- the bosses have a little more than a body (client/BossLimbs moves these)
	{ "Club", "Club", "RightHand", "Club" },
	{ "Jaw", "Jaw", "UpperTorso", "Jaw" },
	{ "LeftWing", "LeftWing", "UpperTorso", "LeftWing" },
	{ "RightWing", "RightWing", "UpperTorso", "RightWing" },
}
for _, side in { "Left", "Right" } do
	for _, m in
		{
			{ "Shoulder", "UpperArm", "UpperTorso" },
			{ "Elbow", "LowerArm", "UpperArm" },
			{ "Wrist", "Hand", "LowerArm" },
			{ "Hip", "UpperLeg", "LowerTorso" },
			{ "Knee", "LowerLeg", "UpperLeg" },
			{ "Ankle", "Foot", "LowerLeg" },
		}
	do
		local from = if string.find(m[3], "Torso") then m[3] else side .. m[3]
		table.insert(MOTORS, { side .. m[1], side .. m[2], from, side .. m[1] })
	end
end

local function v(t)
	return V3.new(t[1], t[2], t[3])
end
local function url(id)
	return "rbxassetid://" .. tostring(id)
end

local function meshPart(name: string, spec: any, art: any)
	local p = Instance.new("MeshPart")
	p.Name = name
	p.MeshId = url(art.meshes[name])
	p.Size = v(spec.size)
	p.InitialSize = v(spec.size)
	p.CFrame = CF.new(v(spec.at))
	p.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
	p.Color = roblox.Color3.fromRGB(255, 255, 255)
	if spec.clear then
		p.Transparency = spec.clear
	end
	local s = Instance.new("SurfaceAppearance")
	s.ColorMap, s.NormalMap = url(art.color), url(art.normal)
	s.RoughnessMap = url(art.rough)
	if art.metal ~= "none" then -- one flat colour: left out
		s.MetalnessMap = url(art.metal)
	end
	s.Parent = p
	return p
end

local function save(path: string, inst: any)
	fs.writeFile(path, roblox.serializeModel({ inst }))
	print("wrote", path)
end

for _, d in { OUT .. "/monsters", OUT .. "/props", OUT .. "/arms" } do
	if not fs.isDir(d) then
		fs.writeDir(d)
	end
end
local missing = {}
for name, art in ids do
	if name == "patterns" then
		continue
	end
	local sculpt = "build/models/" .. name .. "/rig.json"
	local arms = string.match(name, "^arms_(%w+)$") -- first-person hands or sleeves (tools/models/arms.py)
	local made = if MONSTERS[name]
		then `{OUT}/monsters/{MONSTERS[name]}.rbxm`
		elseif arms then `{OUT}/arms/{arms}.rbxm`
		else `{OUT}/props/{name}.rbxm`
	if not fs.isFile(sculpt) and fs.isFile(made) then
		continue -- built before, and its sculpt isn't on this computer
	end
	local rig = serde.decode("json", fs.readFile(sculpt))
	for part in rig.parts do
		if not art.meshes or not art.meshes[part] then
			table.insert(missing, name .. "." .. part)
		end
	end
	for _, k in { "color", "normal", "rough", "metal" } do
		if not art[k] then
			table.insert(missing, name .. "." .. k)
		end
	end
	if #missing > 0 then
		continue
	end
	if arms then
		local set = Instance.new("Folder")
		set.Name = arms
		for part, spec in rig.parts do
			local p = meshPart(part, spec, art)
			p.Anchored, p.CanCollide, p.CastShadow = true, false, false
			p:SetAttribute("Mid", v(spec.at)) -- from the wrist or the grip to the middle of its box
			p.Parent = set
		end
		save(made, set)
		continue
	end
	if not MONSTERS[name] then
		local p = meshPart("Prop", rig.parts.Prop, art)
		p.Name = name
		p.Anchored = true
		p:SetAttribute("Mid", v(rig.parts.Prop.at)) -- from the sculpt's own origin to the middle of its box
		save(`{OUT}/props/{name}.rbxm`, p)
		continue
	end
	local model = Instance.new("Model")
	model.Name = MONSTERS[name]
	local parts, at = {}, { HumanoidRootPart = v(rig.root) }
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "HumanoidRootPart", V3.new(2, 2, 1), 1
	root.CanCollide = false
	root.CFrame = CF.new(at.HumanoidRootPart)
	root.Parent = model
	parts.HumanoidRootPart = root
	for part, spec in rig.parts do
		local p = meshPart(part, spec, art)
		p.CanCollide = false
		if string.find(part, "Wing") or part == "Club" then
			p.CanQuery = false -- not a body: arrows and blades pass (Combatants)
		end
		p.Parent = model
		parts[part], at[part] = p, v(spec.at)
	end
	for _, m in MOTORS do
		local child, parent = parts[m[2]], parts[m[3]]
		if child and parent then
			local joint = if m[4] then v(rig.joints[m[4]]) else at.HumanoidRootPart
			local j = Instance.new("Motor6D")
			j.Name, j.Part0, j.Part1 = m[1], parent, child
			j.C0, j.C1 = CF.new(joint - at[m[3]]), CF.new(joint - at[m[2]])
			j.Parent = child
		end
	end
	if not parts.LowerTorso then -- a body in one piece (the Ooze Cube) hangs straight from the root
		local j = Instance.new("Motor6D")
		j.Name, j.Part0, j.Part1 = "Root", root, parts.Head
		j.C0 = CF.new(at.Head - at.HumanoidRootPart)
		j.Parent = parts.Head
	end
	local hum = Instance.new("Humanoid")
	hum.RigType = roblox.Enum.HumanoidRigType.R15
	hum.AutomaticScalingEnabled = false
	hum.HipHeight = at.HumanoidRootPart.Y - 1
	hum.Parent = model
	model.PrimaryPart = root
	save(`{OUT}/monsters/{MONSTERS[name]}.rbxm`, model)
end
if #missing > 0 then
	error("not uploaded yet: " .. table.concat(missing, ", "))
end
local lines = { "--!strict", "-- Generated by tools/models/build.luau: our own tiling patterns.", "return {" }
for _, k in
	{ "basalt", "cobbles", "crust", "flagstones", "lane", "masonry", "meadow", "parquet", "rug", "wallpaper" }
do
	table.insert(lines, `\t{k} = "{url(ids.patterns[k])}",`)
end
table.insert(lines, "}")
fs.writeFile("src/shared/Art.luau", table.concat(lines, "\n") .. "\n")
