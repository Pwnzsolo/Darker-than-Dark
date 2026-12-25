-- usage: lune run tex.luau MODEL ...   Uploads each texture once (Open Cloud, approved folder). Operation ids are
-- saved the moment Roblox answers, so an interrupted run never sends the same picture twice.
local fs, serde, process, task =
	require("@lune/fs"), require("@lune/serde"), require("@lune/process"), require("@lune/task")
local ROOT = "C:/Users/Pwnso/Desktop/KnightShyft Studios/Darker than Dark/"
local IDS = ROOT .. "assets/models/ids.json"
local ids = serde.decode("json", fs.readFile(IDS))
local function save()
	fs.writeFile(IDS, serde.encode("json", ids, true))
end
local function call(args)
	fs.writeFile("tex.json", serde.encode("json", { { name = "open_cloud_invoke", arguments = args } }))
	return process.exec("./smcp.exe", { "tex.json" }, { env = { WORKSHOP = "1" } }).stdout
end
for _, name in process.args do
	local e = ids[name] or {}
	ids[name] = e
	e.pending = e.pending or {}
	local kinds = if name == "patterns"
		then {
			"basalt",
			"cobbles",
			"crust",
			"flagstones",
			"lane",
			"masonry",
			"meadow",
			"parquet",
			"rug",
			"wallpaper",
		}
		else { "color", "normal", "rough", "metal" }
	for _, k in kinds do
		if e[k] or e.pending[k] then
			continue
		end
		local path = `{ROOT}build/models/{name}/{k}.png`
		if k == "metal" and #fs.readFile(path) < 15000 then
			e[k] = "none"
			save()
			continue
		end -- one flat colour
		local out = call({
			method = "POST",
			endpoint = "/assets/v1/assets",
			scopes = { "asset:read", "asset:write" },
			body = serde.encode(
				"json",
				{
					request = {
						assetType = "Image",
						displayName = `Lewter {name} {k}`,
						description = "Original texture for Lewter",
						creationContext = { creator = { userId = "1115022085" } },
					},
				}
			),
			files = { { name = "fileContent", path = path, contentType = "image/png" } },
		})
		local op = string.match(out, '"operationId":"([%w%-]+)"')
		if not op then
			error(`{name}.{k}: {string.sub(out, 1, 500)}`, 0)
		end
		e.pending[k] = op
		save()
	end
	for k, op in table.clone(e.pending) do
		for _ = 1, 20 do
			local out =
				call({ method = "GET", endpoint = "/assets/v1/operations/" .. op, scopes = { "asset:read" } })
			local id = string.match(out, '"assetId":"(%d+)"')
			if id then
				e[k], e.pending[k] = id, nil
				save()
				print(name, k, id, string.match(out, '"moderationState":"(%a+)"'))
				break
			end
			task.wait(3)
		end
	end
	if next(e.pending) == nil then
		e.pending = nil
	end
	save()
end
