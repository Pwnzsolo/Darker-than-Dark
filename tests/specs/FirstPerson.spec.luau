-- Raids are first person only, the village also third person (D-100), and a blow shows where it came from.
local FakeRoblox = require("../FakeRoblox")
local Scene = require("../TouchScene")
local roblox = require("@lune/roblox")
local CFrame, Enum, Vector3 = roblox.CFrame, roblox.Enum, roblox.Vector3

local function body(world: any, name: string, at: Vector3): any
	local c = world.make("Model", name, world.service("Workspace"))
	local root = world.make("Part", "HumanoidRootPart", c)
	root.Position, root.CFrame = at, CFrame.new(at)
	local head = world.make("Part", "Head", c)
	head.Position, head.CFrame, head.LocalTransparencyModifier =
		at + Vector3.new(0, 1.5, 0), CFrame.new(at), 0
	world.make("Humanoid", "Humanoid", c)
	return c
end

local function start(place: string): any
	local world = FakeRoblox.new(Scene.PC)
	world.player:SetAttribute("Place", place)
	world.player.Character = body(world, "Tester", Vector3.new())
	world.require("Keys").start()
	world.require("Camera").start()
	return world
end

return function(T: any)
	local ok, eq = T.ok, T.eq
	local LOCKED, FREE = Enum.CameraMode.LockFirstPerson, Enum.CameraMode.Classic

	T.test("camera: a raid is first person, whatever is pressed", function()
		local world = start("raid")
		eq(world.player.CameraMode, LOCKED)
		world.require("Camera").toggle()
		eq(world.player.CameraMode, LOCKED)
	end)

	T.test("camera: third person in the village ends at the dungeon's door, and is back after", function()
		local world = start("town")
		eq(world.player.CameraMode, LOCKED)
		world.require("Camera").toggle()
		eq(world.player.CameraMode, FREE)
		ok(world.player.CameraMinZoomDistance < world.player.CameraMaxZoomDistance)
		world.player:SetAttribute("Place", "raid")
		eq(world.player.CameraMode, LOCKED)
		eq(world.player.Character.Humanoid.CameraOffset, Vector3.zero)
		world.player:SetAttribute("Place", "town")
		eq(world.player.CameraMode, FREE)
	end)

	T.test("camera: watching a teammate hides their head only while it lasts", function()
		local world = start("raid")
		local mate = body(world, "Mate", Vector3.new(20, 0, 0))
		local Camera = world.require("Camera")
		Camera.through(mate)
		eq(world.service("Workspace").CurrentCamera.CameraType, Enum.CameraType.Scriptable)
		eq(mate.Head.LocalTransparencyModifier, 1)
		Camera.own()
		eq(world.service("Workspace").CurrentCamera.CameraType, Enum.CameraType.Custom)
		eq(mate.Head.LocalTransparencyModifier, 0)
		eq(world.player.CameraMode, LOCKED)
	end)

	T.test("hit marker: ahead, right, behind and left", function()
		local world = start("raid")
		local angle = world.require("HitMarker").angle
		local look = Vector3.new(0, 0, -1)
		eq(math.round(angle(look, Vector3.new(0, 0, -5))), 0)
		eq(math.round(angle(look, Vector3.new(5, 0, 0))), 90)
		eq(math.round(math.abs(angle(look, Vector3.new(0, 3, 5)))), 180)
		eq(math.round(angle(look, Vector3.new(-5, 0, 0))), -90)
		eq(math.round(angle(Vector3.new(1, 0, 0), Vector3.new(0, 0, 5))), 90)
	end)

	T.test("hit marker: one for each attacker, for blows on yourself, gone after a moment", function()
		local world = start("raid")
		world.require("HitMarker").start()
		local gui = world.player.PlayerGui.LewterHits
		local me = world.player.Character
		local a, b = body(world, "A", Vector3.new(9, 0, 0)), body(world, "B", Vector3.new(0, 0, 9))
		world.say("CombatFeedback", "hit", 5, me, a)
		world.say("CombatFeedback", "hit", 5, me, a)
		world.say("CombatFeedback", "blocked", 0, me, b)
		world.say("CombatFeedback", "hit", 5, a, me)
		world.say("CombatFeedback", "hit", 5, me, me)
		world.say("CombatFeedback", "dodged", 0, me, a)
		world.pass(0.1)
		eq(#gui:GetChildren(), 2)
		eq(math.round(gui:GetChildren()[1].Rotation), 90)
		world.pass(2)
		eq(#gui:GetChildren(), 0)
	end)

	T.test("hit marker: a boss that begins a move out of view is pointed to, one in view isn't", function()
		local world = start("raid")
		local HitMarker = world.require("HitMarker")
		HitMarker.start()
		local gui = world.player.PlayerGui.LewterHits
		local ahead = body(world, "Ahead", Vector3.new(0, 0, -20))
		HitMarker.warn(ahead, ahead.HumanoidRootPart.Position, 1)
		eq(#gui:GetChildren(), 0)
		HitMarker.warn(ahead, Vector3.new(0, 0, -20), 0.05, true) -- a boss in full view
		eq(#gui:GetChildren(), 0)
		HitMarker.warn(ahead, Vector3.new(0, 0, -6), 0.05, true) -- too close to see its arms
		eq(#gui:GetChildren(), 1)
		world.pass(0.1)
		eq(#gui:GetChildren(), 0)
		local behind = body(world, "Behind", Vector3.new(0, 0, 20))
		HitMarker.warn(behind, behind.HumanoidRootPart.Position, 1)
		world.pass(0.1)
		eq(#gui:GetChildren(), 1)
		world.pass(1.1)
		eq(#gui:GetChildren(), 0)
	end)

	T.test("boss warnings: the screen's edges glow only while you stand in a marked place", function()
		local world = Scene.new(Scene.PC)
		Scene.raid(world, "warrior")
		local root = world.player.Character.HumanoidRootPart
		local at = root.Position
		local function glows(): boolean
			world.pass(0.05)
			return world.player.PlayerGui.Boss.Danger.Visible
		end
		eq(glows(), false)
		world.say("BossFx", "mark", at, 6, 1, "en_countess")
		eq(glows(), true)
		root.Position = at + Vector3.new(7, 0, 0)
		eq(glows(), false)
		root.Position = at
		world.pass(1.2)
		eq(glows(), false)
		world.say(
			"BossFx",
			"lane",
			at + Vector3.new(0, 0, -20),
			at + Vector3.new(0, 0, 20),
			3,
			1,
			"en_countess"
		)
		eq(glows(), true)
		root.Position = at + Vector3.new(4, 0, 0)
		eq(glows(), false)
	end)

	T.test("arms: hands stay on the grip, and the forearm runs from the wrist to the elbow", function()
		local world = start("raid")
		local ArmPose, ViewModel = world.require("ArmPose"), world.require("ViewModel")
		for key, pose in ViewModel.POSE do
			for _, side in { 1, -1 } do
				local elbow = ArmPose.elbow(side)
				local p = ArmPose.solve(pose, elbow, side)
				ok((p.hand.Position - pose.Position).Magnitude < 1e-3, key)
				for _, cf in { p.hand, p.sleeve } do
					for _, n in { cf:GetComponents() } do
						ok(n == n and math.abs(n) < 10, `{key}: {n}`)
					end
				end
				local way = (elbow - p.sleeve.Position).Unit
				ok(-p.sleeve.LookVector:Dot(way) > 0.999, `{key}: the sleeve misses the elbow`)
				ok(
					p.stretch >= 1 and p.stretch < (if side > 0 then 3.2 else 4),
					`{key}: stretched {p.stretch}`
				)
				-- the wrist bends less than a right angle
				ok(-p.hand.LookVector:Dot(way) > 0, `{key}: the wrist is broken`)
			end
		end
	end)

	T.test("weapons are held by the grip, not by the middle of the blade", function()
		local world = start("raid")
		local ItemModels, Db = world.shared("ItemModels"), world.shared("Data/Db")
		local n = 0
		for id, t in Db.items.templates do
			if t.slot == "primary" or t.slot == "secondary" or string.sub(id, 1, 4) == "wpn_" then
				local model = ItemModels.build(t)
				local main = model.PrimaryPart
				local grip = main.CFrame * main.PivotOffset
				ok(grip.Position.Magnitude < 1e-3, `{id}: the grip is at {grip.Position}`)
				n += 1
			end
		end
		ok(n > 5, "too few weapons were checked")
	end)

	T.test("a drawn bow: both halves of the string end in the hand, and the arrow points ahead", function()
		local world = start("raid")
		local ArmPose, ItemModels = world.require("ArmPose"), world.shared("ItemModels")
		local bow, nock = ArmPose.BOW_DRAWN, ArmPose.STRING_DRAWN.Position
		ok(bow.RightVector.Z < -0.9, "the arrow points away from the eyes")
		ok((nock - bow.Position).Unit:Dot(bow.RightVector) < -0.999, "the hand is straight behind the grip")
		for _, half in { 1, -1 } do
			local tip = ItemModels.BOW_TIP * Vector3.new(1, half, 1)
			local mid, long = ArmPose.string(bow, tip, nock)
			local ends = { mid * Vector3.new(0, long / 2, 0), mid * Vector3.new(0, -long / 2, 0) }
			local function reaches(p: Vector3): boolean
				return (ends[1] - p).Magnitude < 1e-3 or (ends[2] - p).Magnitude < 1e-3
			end
			ok(reaches(bow * tip) and reaches(nock), "a gap in the string")
		end
	end)

	T.test("the way out: its prompt stays in view while you stand on the platform", function()
		local world = start("raid")
		local platform = world.make("Part", "Rope", world.service("Workspace"))
		platform.Size, platform.CFrame = Vector3.new(8, 1, 8), CFrame.new(0, -3.5, 0)
		platform.Position = platform.CFrame.Position
		world.tags.Extraction = { platform }
		local spot = world.make("Attachment", "PromptSpot", platform)
		world.require("Reach").start()
		local root = world.player.Character.HumanoidRootPart
		local camera = world.service("Workspace").CurrentCamera
		for _, turn in { 0, 90, 180 } do
			camera.CFrame = CFrame.new(3, 1.5, 0) * CFrame.Angles(0, math.rad(turn), 0)
			world.pass(0.05)
			local seen = camera.CFrame:PointToObjectSpace(platform.CFrame * spot.Position)
			ok(seen.Z < -4 and math.abs(seen.X) < 0.1, `turned {turn}: the prompt is at {seen}`)
		end
		root.Position = Vector3.new(20, 0, 0)
		root.CFrame = CFrame.new(root.Position)
		world.pass(0.05)
		ok((spot.Position - Vector3.new(0, 5, 0)).Magnitude < 1e-3, "above the middle for the others")
	end)

	T.test("every item has a shape of its own, not a plain box", function()
		local world = start("raid")
		local ItemModels, Db = world.shared("ItemModels"), world.shared("Data/Db")
		for id, t in Db.items.templates do
			if t.slot ~= "material" and string.sub(id, 1, 4) ~= "mat_" then
				ok(ItemModels.known(t), id)
			end
		end
	end)

	T.test("the rope: the hands pass each other without touching", function()
		local ArmPose = start("raid").require("ArmPose")
		for i = 0, 160 do
			local right, left = ArmPose.climb(i / 100)
			ok((right.Position - left.Position).Magnitude > 0.42, `after {i / 100} s`)
		end
	end)

	T.test("a raised shield leaves the crosshair free", function()
		local world = start("raid")
		local ArmPose, ViewModel = world.require("ArmPose"), world.require("ViewModel")
		local half = Vector3.new(2.83, 3.4, 0) / 2 * ViewModel.SHIELD_SCALE -- assets/shield_heater
		for _, key in { "block", "brace", "charge", "active_shove", "idle", "active_left" } do
			for _, x in { -1, 1 } do
				local rim = ArmPose.shield(key) * Vector3.new(half.X * x, half.Y, 0)
				ok(rim.Z < -0.5 and rim.Y / -rim.Z < -0.04, `{key}: the rim is at {rim}`)
			end
			local hand = ArmPose.shield(key) * ArmPose.BAR
			ok(hand.Position.Z > ArmPose.shield(key).Position.Z, `{key}: the hand is in front of the shield`)
		end
	end)

	T.test("boss warnings: an arrow shows the shortest way out, and a ring says when to jump", function()
		local world = start("raid")
		local BossUi, HitMarker = world.require("BossUi"), world.require("HitMarker")
		world.shared("Audio").play = function() end
		local Impact = world.require("Impact")
		Impact.quake, Impact.dust = function() end, function() end
		HitMarker.start()
		BossUi.start()
		local at = Vector3.new()
		world.say("BossFx", "mark", at, 10, 1, "en_countess")
		local inside, way = BossUi.inDanger(Vector3.new(4, 0, 0))
		ok(inside and way.Unit:Dot(Vector3.xAxis) > 0.99, "away from the middle")
		world.pass(1.1)
		world.say(
			"BossFx",
			"lane",
			at + Vector3.new(0, 0, 20),
			at + Vector3.new(0, 0, -20),
			4,
			1,
			"en_countess"
		)
		inside, way = BossUi.inDanger(Vector3.new(-1, 0, 0))
		ok(inside and way.Unit:Dot(Vector3.xAxis) < -0.99, "to the nearer side of the lane")
		world.pass(1.1)
		world.say("BossFx", "wave", at, 40, 2, 0, "en_troll_king") -- 20 studs a second
		eq((BossUi.inDanger(Vector3.new(20, 0, 0))), false)
		world.pass(0.7)
		inside, way = BossUi.inDanger(Vector3.new(20, 0, 0))
		ok(inside and way.Y == 1, "jump now")
		world.pass(0.4)
		eq((BossUi.inDanger(Vector3.new(20, 0, 0))), false)
		world.pass(1)
		-- between two pools of lava the way isn't into the other one
		world.say("BossFx", "pool", at, 10, 5)
		world.say("BossFx", "pool", Vector3.new(12, 0, 0), 10, 5)
		inside, way = BossUi.inDanger(Vector3.new(5, 0, 0))
		ok(inside and way.Magnitude < 12, "a way out")
		eq((BossUi.inDanger(Vector3.new(5, 0, 0) + way)), false)
	end)

	T.test("the left hand shows a shield or book first, else the burning torch", function()
		local world = start("raid")
		local ItemModels = world.shared("ItemModels")
		local c = world.player.Character
		eq(ItemModels.offhandOf(c), nil)
		c:SetAttribute("TorchTemplate", "use_torch")
		eq(ItemModels.offhandOf(c), "use_torch")
		c:SetAttribute("OffhandTemplate", "off_buckler")
		eq(ItemModels.offhandOf(c), "off_buckler")
	end)

	T.test("boss warnings: the arrow keeps its way while walking between circles", function()
		local world = start("raid")
		local BossUi, HitMarker = world.require("BossUi"), world.require("HitMarker")
		HitMarker.start()
		BossUi.start()
		for _, x in { -8, 0, 8 } do
			world.say("BossFx", "mark", Vector3.new(x, 0, 0), 10, 5, "en_countess")
		end
		local turns, last = 0, nil
		for i = 0, 40 do
			local inside, way = BossUi.inDanger(Vector3.new(-1 + i * 0.05, 0, 1 + 0.2 * math.sin(i)))
			ok(inside and way ~= nil, "in danger, with a way out")
			if last and last:Dot(way.Unit) < 0.99 then
				turns += 1
			end
			last = way.Unit
		end
		ok(turns <= 1, `turned {turns} times`)
	end)

	T.test("the way-out arrow turns right round without a stop or a jump", function()
		local HitMarker = start("raid").require("HitMarker")
		for _, to in { Vector3.new(0, 0, 1), Vector3.new(0.01, 0, 1), Vector3.new(-1, 0, 0) } do
			local way, left = Vector3.new(0, 0, -1), math.abs(HitMarker.angle(Vector3.new(0, 0, -1), to))
			for _ = 1, 30 do
				local before = way
				way = HitMarker.turn(way, to, 1 / 60)
				ok(math.abs(HitMarker.angle(before, way)) < 15.1, "no jump")
				local now = math.abs(HitMarker.angle(way, to))
				ok(now < left or now < 0.1, "always on its way")
				left = now
			end
			ok(left < 3, `there within half a second, {left} degrees off`)
		end
	end)

	T.test("nothing the hands hold goes into a wall ahead, however near", function()
		local world = start("raid")
		local ArmPose, ViewModel = world.require("ArmPose"), world.require("ViewModel")
		local ItemModels, Db = world.shared("ItemModels"), world.shared("Data/Db")
		eq(ArmPose.crowd(math.huge), 0)
		eq(ArmPose.crowd(1), 1)
		local checked = 0
		local function clear(name: string, points: { Vector3 })
			for off = 1, 6, 0.1 do
				local move = ArmPose.lower(ArmPose.crowd(off))
				for _, p in points do
					local at = move * p
					-- out of sight below, with a view 70 degrees high
					local below = at.Z > -0.1 or math.deg(math.atan2(at.Y, -at.Z)) < -35
					ok(-at.Z < off or below, `{name} in a wall {off} off: {at}`)
				end
			end
			checked += 1
		end
		local function corners(t, at: CFrame): { Vector3 }
			local out = {}
			for _, p in ItemModels.build(t):GetDescendants() do
				if p:IsA("BasePart") then
					for _, x in { -0.5, 0.5 } do
						for _, y in { -0.5, 0.5 } do
							for _, z in { -0.5, 0.5 } do
								local corner = p.CFrame * (p.Size * Vector3.new(x, y, z))
								table.insert(out, at * (corner * ViewModel.SCALE))
							end
						end
					end
				end
			end
			return out
		end
		for id, t in Db.items.templates do
			if string.find(id, "^wpn_") then
				local how = t.family
				local key = if how == "bow" or how == "bow_heavy"
					then "bow_idle"
					elseif how == "crossbow" then "aim_idle"
					else "idle"
				clear(id, corners(t, ViewModel.POSE[key]))
				if key == "idle" then
					clear(id .. " beside a shield", corners(t, ViewModel.POSE.guard))
				end
			end
		end
		clear("the arming sword's own model", { ViewModel.POSE.idle * Vector3.new(0, 3.35, 0) }) -- measured in Studio
		clear("torch", corners(Db.items.templates.use_torch, ArmPose.torch("idle")))
		ok(checked > 10, `only {checked}`)
	end)

	T.test("beside a wall the hands move over, away from it", function()
		local ArmPose = start("raid").require("ArmPose")
		local hand = Vector3.new(1.6, -0.9, -2.2)
		local function wallAt(x: number): number
			return ArmPose.aside(hand, Vector3.new(x, 0, -1), Vector3.new(-1, 0, 0))
		end
		eq(wallAt(2), 0)
		ok(math.abs(wallAt(1.2) + 0.4) < 0.001, "over to the left")
		local left =
			ArmPose.aside(hand * Vector3.new(-1, 1, 1), Vector3.new(-1.2, 0, -1), Vector3.new(1, 0, 0))
		ok(math.abs(left - 0.4) < 0.001, "over to the right")
		eq(ArmPose.aside(hand, Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)), 0)
	end)

	T.test("the hands make way without a jump, also in slow frames", function()
		local ArmPose = start("raid").require("ArmPose")
		for _, dt in { 1 / 60, 1 / 28 } do
			local crowd, time_ = 1, 0
			while crowd > 0.05 do
				local before = ArmPose.lower(crowd).Position
				crowd = ArmPose.ease(crowd, 0, dt, 3)
				ok((ArmPose.lower(crowd).Position - before).Magnitude < 1.1, `a jump at {dt}`)
				time_ += dt
			end
			ok(time_ < 0.6, `back after {time_} s`)
		end
		local over, sink = ArmPose.share(-0.8)
		ok(over == -0.8 and sink == 0, "over is enough")
		over, sink = ArmPose.share(2)
		ok(over == ArmPose.OVER and sink == 1, "too tight: they sink as well")
	end)
end
