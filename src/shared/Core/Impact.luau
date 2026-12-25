--!strict
-- What an ability's blow does to a body (T-051): who it reaches, how far they are thrown and how long they are
-- held. Shared by every class, so all of them hit by the same rules. Pure: no Roblox services. The server
-- moves the bodies (Services/AbilityService). Numbers come from Data/Classes/class_rules.csv; times are in
-- milliseconds on the server clock, as in Core/Combat.
local Combat = require("./Combat")

local Impact = {}

type Params = { [string]: number }

-- How easily an enemy of this tier is moved: 1 as far as the ability says, 0 not at all.
function Impact.weight(tier: string?, p: Params): number
	return if tier == "boss" then 0 elseif tier == "elite" then p.weight_elite else 1
end

-- Is something at (dx, dz) from the attacker inside an arc this wide, centred on the way they look (fx, fz)?
function Impact.inArc(fx: number, fz: number, dx: number, dz: number, degrees: number): boolean
	local f, d = math.sqrt(fx * fx + fz * fz), math.sqrt(dx * dx + dz * dz)
	if degrees >= 360 or f < 1e-6 or d < 1e-6 then
		return true
	end
	return (fx * dx + fz * dz) / (f * d) >= math.cos(math.rad(degrees / 2)) - 1e-9
end

-- Metres an ability throws someone.
function Impact.throw(metres: number, weight: number, guarded: boolean, p: Params): number
	return metres * weight * (if guarded then p.throw_guard_mult else 1)
end

-- Share of a throw covered after this share of its time: fast at first, then sliding out.
function Impact.slide(t: number): number
	local left = 1 - math.clamp(t, 0, 1)
	return 1 - left * left
end

-- Stagger someone or knock them flat for `seconds`. Heavy enemies are held shorter and never fall. A player
-- can't be held again for a while afterwards, so nobody is kept helpless by one ability after another; `same`
-- is for what still belongs to the same throw (the wall at the end of it). Returns what happened to them.
function Impact.hold(
	f: Combat.Fighter,
	rules: Combat.Rules,
	p: Params,
	what: "stagger" | "knockdown",
	seconds: number,
	weight: number,
	player: boolean,
	now: number,
	same: boolean?
): ("stagger" | "knockdown")?
	local ms = seconds * weight * 1000
	if f.dead or ms <= 0 or (player and not same and now < f.steadyUntil) then
		return nil
	end
	local falls = what == "knockdown" and weight >= 1
	if falls then
		Combat.knockdown(f, rules, ms, now)
	else
		Combat.stagger(f, rules, ms, now)
	end
	if player then
		f.steadyUntil = f.phaseEnd + p.control_immunity_s * 1000
	end
	return if falls then "knockdown" else "stagger"
end

-- Hold someone to the spot: frost, a trap, a wall they are nailed to. They can still turn, block and strike. The same
-- pause as after a stagger protects players. Returns for how many seconds, or nil.
function Impact.root(
	f: Combat.Fighter,
	p: Params,
	seconds: number,
	weight: number,
	player: boolean,
	now: number,
	same: boolean?
): number?
	local held = seconds * weight
	if f.dead or held <= 0 or (player and not same and now < f.steadyUntil) then
		return nil
	end
	if player then
		f.steadyUntil = now + (held + p.control_immunity_s) * 1000
	end
	return held
end

return Impact
