--!strict
-- Ossuary Bulwark behaviour (SPEC_ENEMIES_ABBEY, K-11): guards a post behind a shield that stops everything from
-- the front, but turns slowly. Flank it, or stagger it to drop the guard. Pure decision logic in the same
-- shape as the other brains. Metres and seconds. Directions are unit vectors on the floor (y = 0).
local Hollowed = require("./Hollowed")

local Bulwark = {}

type Vec = Hollowed.Vec
type Noise = Hollowed.Noise

-- `visible`: the server's sight check for it. `taunting`: it should go for this player (War Cry).
export type Target = { id: any, pos: Vec, visible: boolean, taunting: boolean? }

export type Brain = {
	state: "guard" | "fight" | "return",
	post: Vec,
	watch: number, -- the angle it faces at its post
	yaw: number, -- where it faces now
	interval: number,
	target: any?,
	goal: Vec?, -- where trouble was last sensed
	lastSense: number,
	lastStep: number?,
	openUntil: number, -- the guard is down until then
	nextAttack: number,
	nextCharge: number,
	attacks: number,
}

export type Intent = {
	moveTo: Vec?,
	stop: boolean,
	facing: Vec, -- turn the model this way, exactly; don't let it turn by walking
	guard: boolean, -- the shield is up
	attack: any?,
	attackId: string?, -- "bulwark_slam", "bulwark_cleave" or "bulwark_charge"
	chargeTo: Vec?, -- with bulwark_charge: run here during its active time
	state: string,
}

-- `facing`: which way its post looks, any length. Default +X.
function Bulwark.new(post: Vec, facing: Vec?, row: { attack_interval_s: number }): Brain
	local watch = if facing then math.atan2(facing.z, facing.x) else 0
	return {
		state = "guard",
		post = post,
		watch = watch,
		yaw = watch,
		interval = row.attack_interval_s,
		target = nil,
		goal = nil,
		lastSense = -math.huge,
		lastStep = nil,
		openUntil = -math.huge,
		nextAttack = 0,
		nextCharge = 0,
		attacks = 0,
	}
end

-- It was staggered: the guard drops for as long. After a parried slam pass bulwark_open_s.
function Bulwark.staggered(b: Brain, now: number, seconds: number)
	b.openUntil = math.max(b.openUntil, now + seconds)
end

local function angleTo(from: Vec, to: Vec): number
	return math.atan2(to.z - from.z, to.x - from.x)
end

-- The smallest turn from one angle to another, -pi to pi.
local function turnBetween(from: number, to: number): number
	return (to - from + math.pi) % (math.pi * 2) - math.pi
end

-- Does the shield stop a hit coming from `from`? Use it for blows, arrows and spells alike, before
-- Combat.resolveHit, with the guard and facing of the last intent.
function Bulwark.blocks(r: { [string]: number }, facing: Vec, guard: boolean, pos: Vec, from: Vec): boolean
	local yaw = math.atan2(facing.z, facing.x)
	return guard
		and math.abs(turnBetween(yaw, angleTo(pos, from))) <= math.rad(r.bulwark_shield_deg) / 2 + 1e-9
end

-- Multiply damage that got past the shield by this: more from the sides and back.
function Bulwark.flankMult(r: { [string]: number }, facing: Vec, pos: Vec, from: Vec): number
	return if Bulwark.blocks(r, facing, true, pos, from) then 1 else r.bulwark_flank_mult
end

-- `busy`: it is in the middle of an attack (Combat phase not idle). It can't turn or start another then.
function Bulwark.step(
	b: Brain,
	r: { [string]: number },
	now: number,
	pos: Vec,
	noises: { Noise },
	players: { Target },
	busy: boolean
): Intent
	local open = now < b.openUntil
	local dt = math.max(0, now - (b.lastStep or now))
	b.lastStep = now

	-- 1. Senses. Only players it can reach without leaving its post too far count.
	local target: Target?, best = nil, math.huge
	for _, p in players do
		local d = Hollowed.dist(pos, p.pos)
		local reachable = Hollowed.dist(b.post, p.pos) <= r.bulwark_leash_m + r.bulwark_cleave_m
		if p.visible and reachable and d <= r.bulwark_sight_m then
			-- taunts first, then whoever it is already on (a little stickier), then the nearest
			local score = d - (if p.taunting then 1000 else 0) - (if p.id == b.target then 2 else 0)
			if score < best then
				target, best = p, score
			end
		end
	end
	if target then
		b.state, b.target, b.goal, b.lastSense = "fight", target.id, target.pos, now
	else
		b.target = nil
		for _, n in noises do
			if Hollowed.hears(r, pos, n, now) then
				b.goal, b.lastSense = n.pos, now -- turns to look, but stays
			end
		end
		if now - b.lastSense > r.give_up_s then
			b.goal = nil
		end
		if b.state == "fight" and b.goal == nil then
			b.state = "return"
		end
		if b.state == "return" and Hollowed.dist(pos, b.post) <= 0.5 then
			b.state = "guard"
		end
	end

	-- 2. Turn, slowly.
	if not open and not busy then
		local wish = b.watch
		if b.goal then
			wish = angleTo(pos, b.goal)
		elseif b.state == "return" then
			wish = angleTo(pos, b.post)
		end
		local most = math.rad(r.bulwark_turn_deg_s) * dt
		b.yaw += math.clamp(turnBetween(b.yaw, wish), -most, most)
	end

	local intent: Intent = {
		moveTo = nil,
		stop = false,
		facing = { x = math.cos(b.yaw), y = 0, z = math.sin(b.yaw) },
		guard = not open,
		attack = nil,
		attackId = nil,
		chargeTo = nil,
		state = b.state,
	}

	-- 3. Act.
	if not open and not busy then
		if target then
			local d = Hollowed.dist(pos, target.pos)
			local off = math.abs(turnBetween(b.yaw, angleTo(pos, target.pos)))
			local inFront = off <= math.rad(45)
			if now >= b.nextAttack and inFront then
				if d <= r.bulwark_slam_m and b.attacks % 2 == 0 then
					intent.attackId = "bulwark_slam"
				elseif d <= r.bulwark_cleave_m then
					intent.attackId = "bulwark_cleave"
				elseif d <= r.bulwark_charge_m and now >= b.nextCharge and off <= math.rad(15) then
					-- straight ahead, and never past its leash
					local run = r.bulwark_charge_m
					local function at(k: number): Vec
						return { x = pos.x + intent.facing.x * k, y = pos.y, z = pos.z + intent.facing.z * k }
					end
					while run > 0 and Hollowed.dist(b.post, at(run)) > r.bulwark_leash_m do
						run -= 0.5
					end
					if run >= d - r.bulwark_slam_m then
						intent.attackId = "bulwark_charge"
						intent.chargeTo = at(run)
						b.nextCharge = now + r.bulwark_charge_every_s
					end
				end
				if intent.attackId then
					intent.attack = target.id
					b.attacks += 1
					b.nextAttack = now + b.interval
				end
			end
			if intent.attack == nil and d > r.bulwark_slam_m * 0.8 and inFront then
				-- close in, up to the leash
				local k = (d - r.bulwark_slam_m * 0.8) / d
				local spot = {
					x = pos.x + (target.pos.x - pos.x) * k,
					y = target.pos.y,
					z = pos.z + (target.pos.z - pos.z) * k,
				}
				local out = Hollowed.dist(b.post, spot) / r.bulwark_leash_m
				if out > 1 then
					spot.x = b.post.x + (spot.x - b.post.x) / out
					spot.z = b.post.z + (spot.z - b.post.z) / out
				end
				if Hollowed.dist(pos, spot) > 0.3 then
					intent.moveTo = spot
				end
			end
		elseif b.state == "return" then
			intent.moveTo = b.post
		end
	end
	intent.stop = intent.moveTo == nil
	return intent
end

return Bulwark
