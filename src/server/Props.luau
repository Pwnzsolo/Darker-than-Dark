--!strict
-- Our own furniture (sculpted in tools/models, D-038). Each piece is one mesh whose back is flat and whose
-- front faces -Z, so `CFrame.lookAt(wall, room)` stands it against the wall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Props = {}

export type Options = {
	centred: boolean?,
	solid: boolean?,
	stretch: Vector3?,
	shadow: boolean?,
	origin: boolean?,
}

local folder: Instance? = nil
do
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	folder = assets and assets:FindFirstChild("Props")
end

function Props.has(name: string): boolean
	return folder ~= nil and folder:FindFirstChild(name) ~= nil
end

-- Places a piece. `at` is the middle of its back edge on the floor, facing into the room; with `centred` it is
-- the middle of its base, and with `origin` the point it was sculpted around. `stretch` scales it along its own axes. Returns nil if the piece does not exist.
function Props.place(parent: Instance, name: string, at: CFrame, options: Options?): BasePart?
	local source = folder and folder:FindFirstChild(name)
	if not (source and source:IsA("BasePart")) then
		return nil
	end
	local o: Options = options or {}
	local p = source:Clone()
	local stretch = o.stretch
	if stretch then
		p.Size *= stretch
	end
	p.Anchored = true
	local mid = p:GetAttribute("Mid")
	if o.origin and typeof(mid) == "Vector3" then
		p.CFrame = at * CFrame.new(if stretch then mid * stretch else mid)
	else
		p.CFrame = at * CFrame.new(0, p.Size.Y / 2, if o.centred then 0 else -p.Size.Z / 2)
	end
	local solid = o.solid == true
	p.CanCollide, p.CanQuery, p.CanTouch = solid, solid, false
	p.CastShadow = o.shadow ~= false
	p.Parent = parent
	return p
end

return Props
