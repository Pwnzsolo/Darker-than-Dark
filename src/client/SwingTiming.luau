--!strict
-- How far a character is through its current combat phase, for code-posed swings (third person and
-- the first-person view model). The server only replicates phase changes, so each client times the
-- phase from when it saw the change, using the attack's durations from attacks.csv.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Db = require(ReplicatedStorage:WaitForChild("Shared").Data.Db)

local SwingTiming = {}

local seen: { [Model]: { phase: string, at: number } } = setmetatable({}, { __mode = "k" }) :: any

local function attackOf(m: Model): any?
	local kind = m:GetAttribute("AttackKind") :: string?
	if not kind then
		return nil
	end
	local tid = m:GetAttribute("WeaponTemplate") :: string?
	local t = tid and Db.items.templates[tid]
	local family = if t and t.family then t.family else "sword"
	return Db.combat.attacks[family .. "_" .. kind] or Db.combat.attacks["sword_" .. kind]
end

-- Returns phase name, seconds since the phase began here, and progress 0..1 through it.
function SwingTiming.progress(m: Model): (string, number, number)
	local phase = (m:GetAttribute("CombatPhase") or "idle") :: string
	local now = os.clock()
	local s = seen[m]
	if not s or s.phase ~= phase then
		s = { phase = phase, at = now }
		seen[m] = s
	end
	local elapsed = now - s.at
	local a = attackOf(m)
	local riposte = if m:GetAttribute("Riposte") then Db.combat.p.riposte_windup_mult else 1
	local ms = if a and phase == "windup"
		then a.windup_ms * riposte
		elseif a and phase == "active" then a.active_ms
		elseif a and phase == "recovery" then a.recovery_ms
		else 250
	return phase, elapsed, math.clamp(elapsed / (ms / 1000), 0, 1)
end

-- Ease curves for swing arcs.
function SwingTiming.easeOut(t: number): number
	return 1 - (1 - t) ^ 3
end

function SwingTiming.easeInOut(t: number): number
	return if t < 0.5 then 4 * t ^ 3 else 1 - (-2 * t + 2) ^ 3 / 2
end

return SwingTiming
