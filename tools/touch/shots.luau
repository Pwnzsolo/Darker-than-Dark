-- Draws the game's screens at phone, tablet and PC sizes without Studio:
--   lune run tools/touch/shots <folder> [device]   writes one HTML file for each device; open or screenshot it in a browser.
-- It is the client's real UI code on tests/FakeRoblox, so positions, sizes and words are right. Fonts and item pictures
-- are stand-ins, and there is no 3D world behind it.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Scene = require("../../tests/TouchScene")

local out = process.args[1] or error("usage: lune run tools/touch/shots <folder>")

local function rgb(c: any, clear: number): string
	return string.format(
		"rgba(%d,%d,%d,%.2f)",
		math.round(c.R * 255),
		math.round(c.G * 255),
		math.round(c.B * 255),
		1 - clear
	)
end
local function escape(s: string): string
	return (string.gsub(string.gsub(string.gsub(s, "&", "&amp;"), "<", "&lt;"), "\n", "<br>"))
end
local function last(enum: any): string
	return string.match(tostring(enum), "%a+$") or ""
end

local function draw(world: any, device: any, name: string): string
	local id = string.gsub(name, "%W+", "-")
	local html = {
		`<h3>{device.name} · {name}</h3><div class="screen" id="{id}" style="width:{device.w}px;height:{device.h}px">`,
	}
	for _, v in world.visible() do
		local i, r = v.i, v.whole
		local css = { `left:{r.x}px;top:{r.y}px;width:{r.w}px;height:{r.h}px` }
		if r.w ~= v.w or r.h ~= v.h then
			local right, low = r.x + r.w - v.x - v.w, r.y + r.h - v.y - v.h
			table.insert(css, `clip-path:inset({v.y - r.y}px {right}px {low}px {v.x - r.x}px)`)
		end
		if i.BackgroundTransparency < 1 then
			table.insert(css, "background:" .. rgb(i.BackgroundColor3, i.BackgroundTransparency))
		end
		local pad = false
		for _, c in i:GetChildren() do
			if c.ClassName == "UICorner" then
				local radius = c.CornerRadius
				local px = radius.Scale * math.min(r.w, r.h) + radius.Offset * v.scale
				table.insert(css, `border-radius:{px}px`)
			elseif c.ClassName == "UIStroke" then
				table.insert(css, `box-shadow:0 0 0 {c.Thickness * v.scale}px {rgb(c.Color, c.Transparency)}`)
			elseif c.ClassName == "UIPadding" then
				pad = true
				if not world.raw(i).props.TextScaled then
					table.insert(css, `padding-left:{c.PaddingLeft.Offset * v.scale}px`)
				end
			end
		end
		local text = ""
		local class = i.ClassName
		if (class == "TextLabel" or class == "TextButton" or class == "TextBox") and i.Text ~= "" then
			local props = world.raw(i).props
			local size = i.TextSize * v.scale
			local wraps = props.TextWrapped or false
			if props.TextScaled then
				local h, w = if pad then r.h * 0.5 else r.h, if pad then r.w * 0.72 else r.w
				size = if wraps
					then math.min(h * 0.42, w / 5)
					else math.min(h * 0.85, w / math.max(1, #i.Text) / 0.52)
			end
			local x = string.lower(last(props.TextXAlignment or "Center"))
			local top = last(props.TextYAlignment or "Center") == "Top"
			table.insert(css, `color:{rgb(i.TextColor3, i.TextTransparency)};font-size:{size}px`)
			table.insert(css, `text-align:{x};align-items:{if top then "flex-start" else "center"}`)
			table.insert(css, `white-space:{if wraps then "normal" else "nowrap"}`)
			text = `<span>{escape(i.Text)}</span>`
		end
		table.insert(html, `<div class="b" style="{table.concat(css, ";")}">{text}</div>`)
	end
	if device.touch then
		local left = (device.notch or 0) + 8
		table.insert(
			html,
			`<div class="roblox" style="left:{left}px;width:{device.menu - 12}px">Roblox</div>`
		)
	end
	for _, side in if device.notch then { "left", "right" } else {} do
		table.insert(html, `<div class="notch" style="{side}:0;width:{device.notch}px"></div>`)
	end
	table.insert(html, "</div>")
	return table.concat(html, "\n")
end

local CSS = [[<!doctype html><meta charset="utf-8"><style>
body{background:#15131d;color:#ddd;font-family:"Inter";font-weight:700;letter-spacing:-.02em;margin:16px}
.screen{position:relative;overflow:hidden;background:linear-gradient(#3d4a5c,#26303c 60%,#3a3328);margin-bottom:24px}
.b{position:absolute;box-sizing:border-box;display:flex;line-height:1.12;overflow:visible}
.b span{width:100%;overflow:hidden;text-overflow:ellipsis}
.roblox{position:absolute;top:8px;height:44px;border-radius:22px;background:#000c;font-size:12px;display:grid;
place-items:center}
.notch{position:absolute;top:0;bottom:0;background:#0008}</style>]]

fs.writeDir(out)
local devices = table.clone(Scene.DEVICES)
table.insert(devices, Scene.PC)
for _, device in devices do
	if process.args[2] and device.name ~= process.args[2] then
		continue
	end
	local page = { CSS }
	local world = Scene.new(device)
	table.insert(page, draw(world, device, "village"))
	for _, class in { "necromancer", "warrior" } do
		world = Scene.new(device)
		Scene.raid(world, class)
		if device.touch then
			Scene.prompt(world, "Open", "Door", 0, "interact")
			Scene.prompt(world, "Lock", "Door", 1, "extract")
		end
		table.insert(page, draw(world, device, "fight " .. class))
	end
	for _, w in Scene.WINDOWS do
		world = Scene.new(device)
		w.open(world)
		world.pass(0.5)
		table.insert(page, draw(world, device, w.name))
	end
	fs.writeFile(`{out}/{string.gsub(device.name, " ", "-")}.html`, table.concat(page, "\n"))
end
