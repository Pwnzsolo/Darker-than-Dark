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
end
