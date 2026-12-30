-- usage: lune run tools/sound/upload.luau SMCP_EXE [most files to send]
-- Uploads the sounds in assets/sounds that assets/sounds/ids.json doesn't list yet, in SOUND_LIST order, then writes
-- src/shared/SoundIds.luau. Needs Lewter Workshop open in Studio. SMCP_EXE is the small client that passes calls to
-- Studio; files go up from build/models/sounds, inside the folder Michael approved in Studio. Operation ids are saved
-- as soon as a batch is answered, so an interrupted run doesn't send those again.
-- To replace a sound, move its line in ids.json from "done" to "old" first: a cue plays its old sounds until all its new
-- takes are up. Roblox takes 100 sounds in 30 days from an account without ID check, 2,000 with one.
local fs, process, serde, task =
	require("@lune/fs"), require("@lune/process"), require("@lune/serde"), require("@lune/task")
local ROOT = string.gsub(process.cwd, "\\", "/")
local IDS = "assets/sounds/ids.json"
local FOLDER = "build/models/sounds"
local CREATOR = "1115022085"
local exe, most = process.args[1], tonumber(process.args[2]) or math.huge
local BATCH = 8

local ids = if fs.isFile(IDS) then serde.decode("json", fs.readFile(IDS)) else {}
ids.done, ids.pending, ids.old = ids.done or {}, ids.pending or {}, ids.old or {}
local function save()
	fs.writeFile(IDS, serde.encode("json", ids, true))
end
local function call(calls: { any }): { string }
	local f = FOLDER .. "/calls.json"
	fs.writeFile(f, serde.encode("json", calls))
	local out = process.exec(exe, { f }, { env = { WORKSHOP = "1" } }).stdout
	fs.removeFile(f)
	local parts = string.split(out, "--- ") -- one answer for each call, in order
	table.remove(parts, 1)
	return parts
end

-- which sounds came from ElevenLabs' free plan: those need the credit in their title
local credit: { [string]: boolean } = {}
for name in string.gmatch(fs.readFile("docs/sound/SOUND_LOG.md"), "| `([%w_]+)%.ogg` | ElevenLabs, free plan") do
	credit[name] = true
end

local todo: { string } = {}
local wanted: { [string]: number } = {}
for name, takes in
	string.gmatch(fs.readFile("docs/sound/SOUND_LIST.md"), "| `([%w_]+)_1%.ogg`[^\n]-| (%d+) | [^|\n]*|\n")
do
	wanted[name] = tonumber(takes) :: number
	for i = 1, wanted[name] do
		local file = name .. "_" .. i
		if fs.isFile("assets/sounds/" .. file .. ".ogg") and not ids.done[file] and not ids.pending[file] then
			table.insert(todo, file)
		end
	end
end
if not fs.isDir(FOLDER) then
	fs.writeDir(FOLDER)
end
for at = 1, math.min(#todo, most), BATCH do
	local calls, names = {}, {}
	for i = at, math.min(at + BATCH - 1, #todo, most) do
		local file = todo[i]
		fs.writeFile(`{FOLDER}/{file}.ogg`, fs.readFile(`assets/sounds/{file}.ogg`))
		table.insert(names, file)
		table.insert(calls, {
			name = "open_cloud_invoke",
			arguments = {
				method = "POST",
				endpoint = "/assets/v1/assets",
				scopes = { "asset:read", "asset:write" },
				body = serde.encode("json", {
					request = {
						assetType = "Audio",
						displayName = `Lewter {file}` .. (if credit[file] then " (elevenlabs.io)" else ""),
						description = "Sound effect for Lewter"
							.. (if credit[file] then ", made with elevenlabs.io" else ""),
						creationContext = { creator = { userId = CREATOR } },
					},
				}),
				files = {
					{ name = "fileContent", path = `{ROOT}{FOLDER}/{file}.ogg`, contentType = "audio/ogg" },
				},
			},
		})
	end
	local bad: string? = nil
	local answers = call(calls)
	for i, file in names do
		local op = string.match(answers[i] or "", '"operationId":"([%w%-]+)"')
		if op then
			ids.pending[file] = op
		else
			bad = bad or `{file}: {string.sub(answers[i] or "no answer", 1, 500)}`
		end
	end
	save()
	if bad then
		error(bad, 0)
	end
end

for _ = 1, 6 do
	local names, calls = {}, {}
	for file, op in ids.pending do
		table.insert(names, file)
		table.insert(calls, {
			name = "open_cloud_invoke",
			arguments = {
				method = "GET",
				endpoint = "/assets/v1/operations/" .. op,
				scopes = { "asset:read" },
			},
		})
	end
	if #names == 0 then
		break
	end
	for i, answer in call(calls) do
		local id = string.match(answer, '"assetId":"(%d+)"')
		if id then
			ids.done[names[i]], ids.pending[names[i]] = id, nil
			print(names[i], id, string.match(answer, '"moderationState":"([%w_]+)"'))
		elseif string.find(answer, '"error"', 1, true) then
			print(names[i], string.sub(answer, 1, 400))
		end
	end
	save()
	task.wait(2)
end

local cues: { [string]: { string } } = {}
local order: { string } = {}
local function complete(cue: string): boolean
	for i = 1, wanted[cue] or 0 do
		if not ids.done[`{cue}_{i}`] then
			return false
		end
	end
	return true
end
local function place(file: string, id: string)
	local cue, take = string.match(file, "^(.+)_(%d+)$")
	if not cues[cue] then
		cues[cue] = {}
		table.insert(order, cue)
	end
	cues[cue][tonumber(take) :: number] = `"rbxassetid://{id}"`
end
local hasOld: { [string]: boolean } = {}
for file, id in ids.old do
	local cue = string.match(file, "^(.+)_%d+$") :: string
	if not complete(cue) then
		hasOld[cue] = true
		place(file, id)
	end
end
for file, id in ids.done do
	if not hasOld[string.match(file, "^(.+)_%d+$") :: string] then
		place(file, id)
	end
end
table.sort(order)
local out = {
	"--!strict",
	"-- Generated by tools/sound/upload.luau: our own uploaded sounds, cue name (shared/Cues) -> one id for each take. A cue",
	"-- that isn't here plays its stand-in. How each was made: docs/sound/SOUND_LOG.md.",
	"local ids: { [string]: { string } } = {",
}
for _, cue in order do
	local takes = {}
	for i = 1, 20 do
		if cues[cue][i] then
			table.insert(takes, cues[cue][i])
		end
	end
	table.insert(out, `\t{cue} = \{ {table.concat(takes, ", ")} \},`)
end
table.insert(out, "}")
table.insert(out, "return table.freeze(ids)\n")
fs.writeFile("src/shared/SoundIds.luau", table.concat(out, "\n"))
