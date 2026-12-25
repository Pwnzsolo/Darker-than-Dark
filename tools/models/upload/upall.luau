-- usage: lune run upall.luau dry|go MODEL ...   Uploads only what assets/models/ids.json does not list yet.
-- Meshes go through Studio's CreateAssetAsync; pictures through upload_image from a local web server.
local fs, serde, process, net =
	require("@lune/fs"), require("@lune/serde"), require("@lune/process"), require("@lune/net")
local ROOT = "C:/Users/Pwnso/Desktop/KnightShyft Studios/Darker than Dark/"
local IDS = ROOT .. "assets/models/ids.json"
local ids = if fs.isFile(IDS) then serde.decode("json", fs.readFile(IDS)) else {}
local go = process.args[1] ~= "dry" -- "meshes" uploads meshes only: textures wait for the approved folder
local src = fs.readFile("mesh_up.luau")
local function save()
	if go then
		if not fs.isDir(ROOT .. "assets/models") then
			fs.writeDir(ROOT .. "assets/models")
		end
		fs.writeFile(IDS, serde.encode("json", ids, true))
	end
end
local function run(calls)
	fs.writeFile("up.json", serde.encode("json", calls))
	local r = process.exec("./smcp.exe", { "up.json" }, { env = { WORKSHOP = "1" } })
	return r.stdout
end
local PORT = 8791
local server = net.serve(PORT, function(req)
	local f = ROOT .. "build/models" .. req.path
	if
		string.find(req.path, "..", 1, true)
		or not string.match(req.path, "^/[%w_]+/[%w_]+%.png$")
		or not fs.isFile(f)
	then
		return { status = 404, body = "" }
	end
	return { status = 200, headers = { ["Content-Type"] = "image/png" }, body = fs.readFile(f) }
end)
local function stop(msg)
	server:stop()
	error(msg, 0)
end
for i = 2, #process.args do
	local name = process.args[i]
	local dir = ROOT .. "build/models/" .. name
	local e = ids[name] or {}
	ids[name] = e
	if name ~= "patterns" then
		e.meshes = e.meshes or {}
		for part, blob in serde.decode("json", fs.readFile(dir .. "/meshes.json")) do
			if e.meshes[part] then
				continue
			end
			local out = run({
				{
					name = "execute_luau",
					arguments = {
						datamodel_type = "Edit",
						code = `local NAME, DRY, B64 = "Lewter_{name}_{part}", {not go}, "{blob}"\n{src}`,
					},
				},
			})
			if go then
				local id = string.match(out, "MESH %S+ Enum%.CreateAssetResult%.Success (%d+)")
				if not id then
					stop(name .. "." .. part .. " failed: " .. string.sub(out, 1, 400))
				end
				e.meshes[part] = id
				save()
			end
			print(name, part, if go then e.meshes[part] else string.sub(out, 1, 120))
		end
	end
	for _, k in
		if name == "patterns"
			then { "parquet", "rug", "wallpaper" }
			else { "color", "normal", "rough", "metal" }
	do
		if e[k] or process.args[1] == "meshes" then
			continue
		end
		if not go then
			print("would upload", name, k)
			continue
		end
		local out = run({
			{
				name = "upload_image",
				arguments = { imagePaths = { `http://localhost:{PORT}/{name}/{k}.png` } },
			},
		})
		local id = string.match(out, "rbxassetid://(%d+)")
		if not id then
			stop(name .. "." .. k .. " failed: " .. string.sub(out, 1, 400))
		end
		e[k] = id
		save()
		print(name, k, id)
	end
end
server:stop()
