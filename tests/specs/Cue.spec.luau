local fs = require("@lune/fs")
local Cue = require("../../src/shared/Core/Cue")

local function read(path: string): string
	return fs.readFile(path)
end

-- Cues.luau is written for Roblox's require, so load it here with its one dependency handed in.
local function load(path: string): any
	local source = string.gsub(read(path), "require%(script%.Parent%.Core%.Cue%)", "nil")
	return require("@lune/luau").load(source, { debugName = path })()
end

local function sources(dir: string, out: { [string]: string })
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			if name ~= "Generated" then
				sources(path, out)
			end
		elseif string.match(name, "%.luau$") then
			out[path] = read(path)
		end
	end
end

return function(T)
	local C = load("src/shared/Cues.luau")
	local base = load("src/shared/Sounds.luau")
	local ids = load("src/shared/SoundIds.luau")
	local function low()
		return 0
	end

	T.test("cue: our own takes win over the stand-ins and never repeat", function()
		local row = { volume = 0.5, reach = 80, stand = { { "hit", 1, 0.8 } } }
		local base2 = { hit = { id = "old" } }
		T.eq(Cue.layers(row, nil, base2, nil, low)[1].id, "old")
		T.eq(Cue.layers(row, {}, base2, nil, low)[1].id, "old")
		T.eq(Cue.layers(row, { "a", "b" }, base2, nil, low)[1].id, "a")
		T.eq(Cue.layers(row, { "a", "b" }, base2, "a", low)[1].id, "b")
		T.eq(Cue.layers(row, { "a" }, base2, "a", low)[1].id, "a")
	end)

	T.test("cue: long stand-ins are cut, loops aren't", function()
		local base2 = { fire = { id = "f" } }
		T.eq(
			Cue.layers({ volume = 1, reach = 1, stand = { { "fire", 1, 1 } } }, nil, base2, nil, low)[1].cut,
			4
		)
		local loop = { volume = 1, reach = 1, loop = true, stand = { { "fire", 1, 1 } } }
		T.eq(Cue.layers(loop, nil, base2, nil, low)[1].cut, nil)
	end)

	T.test("cue: every stand-in exists and every id belongs to a cue", function()
		for name, row in C.cues do
			for _, s in row.stand or {} do
				T.ok(base[s[1]], name .. " wants " .. s[1])
			end
			local _ = Cue.layers(row, ids[name], base, nil, low)
		end
		for name, takes in ids do
			T.ok(C.cues[name], "ids for an unknown cue: " .. name)
			T.ok(#takes > 0, name)
		end
	end)

	T.test("cue: every cue the code names exists", function()
		local files: { [string]: string } = {}
		sources("src/client", files)
		sources("src/server", files)
		for path, text in files do
			for call in string.gmatch(text, "Audio%.%a+(%b())") do
				-- names only: skip tests like id == "mag_kindle", and names completed at run time
				local names = string.gsub(call, '==%s*"[^"]*"', "")
				names = string.gsub(names, '%.%.%s*"[^"]*"', "")
				names = string.gsub(names, '"[^"]*"%s*%.%.', "")
				for name in string.gmatch(names, '"([%w_]+)"') do
					T.ok(C.cues[name], path .. ": " .. name)
				end
			end
		end
	end)

	T.test("cue: every monster has a voice and a body, and the spec describes every cue", function()
		local spec = read("docs/specs/SPEC_SOUND.md")
		for id in string.gmatch(read("src/shared/Data/Generated/Enemies/Enemies.luau"), '"(en_[%w_]+)"') do
			local row = C.monsters[id]
			T.ok(row, id)
			T.ok(C.cues["hit_" .. row.body], id)
			T.ok(C.cues["voice_" .. row.voice .. "_attack"], id)
		end
		for name in C.cues do
			local voice = string.match(name, "^voice_(%a+)_")
			T.ok(string.find(spec, "`" .. (voice or name) .. "`", 1, true), "not in SPEC_SOUND: " .. name)
		end
	end)
end
