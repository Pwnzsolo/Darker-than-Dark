-- A stand-in for Roblox's DataStores and servers, for the saving tests: its own clock, servers that crash, and
-- requests that take time, fail, or arrive although the server is told they failed. Values go through JSON.
local serde = require("@lune/serde")

local FakeStore = {}
FakeStore.__index = FakeStore

-- `rng(a, b)`: a whole number from a to b
function FakeStore.new(rng: (number, number) -> number)
	return setmetatable({
		t = 1000,
		rng = rng,
		failPct = 0, -- requests that fail, half of them after they arrived
		down = false, -- every request fails without arriving
		data = {} :: { [string]: string },
		waiting = {} :: { any },
		order = 0,
		current = nil :: any,
		writes = 0,
	}, FakeStore)
end

function FakeStore:read(key: string): any
	local v = self.data[key]
	return if v then serde.decode("json", v) else nil
end

function FakeStore:put(key: string, value: any)
	self.data[key] = serde.encode("json", value)
end

local function queue(self: any, server: any, thread: thread, at: number)
	self.order += 1
	table.insert(self.waiting, { server = server, thread = thread, at = at, order = self.order })
end

function FakeStore:wait(s: number)
	queue(self, self.current, coroutine.running(), self.t + s)
	coroutine.yield()
end

-- Start work on a server ({ dead = false }). It stops wherever it is when the server dies. With `cut` its requests fail.
function FakeStore:spawn(server: any, fn: () -> ())
	queue(self, server, coroutine.create(fn), self.t)
end

-- Let time pass: `seconds`, or until nothing is left to do.
function FakeStore:run(seconds: number?)
	local stop = if seconds then self.t + seconds else math.huge
	while true do
		local best = nil
		for i, w in self.waiting do
			local b = if best then self.waiting[best] else nil
			if b == nil or w.at < b.at or (w.at == b.at and w.order < b.order) then
				best = i
			end
		end
		local w = if best then self.waiting[best] else nil
		if w == nil or w.at > stop then
			break
		end
		table.remove(self.waiting, best)
		self.t = math.max(self.t, w.at)
		if not w.server.dead then
			self.current = w.server
			local ok, why = coroutine.resume(w.thread)
			if not ok then
				error(why .. "\n" .. debug.traceback(w.thread), 0)
			end
		end
	end
	if seconds then
		self.t = stop
	end
end

function FakeStore:store(prefix: string): any
	return {
		update = function(key: string, change: (any) -> any?): boolean
			self:wait(self.rng(5, 60) / 100)
			local fails = self.rng(1, 100) <= self.failPct
			if self.down or self.current.cut or (fails and self.rng(1, 2) == 1) then
				return false
			end
			if self.rng(1, 10) == 1 then
				change(self:read(prefix .. key)) -- Roblox runs it again when another server was faster
			end
			local after = change(self:read(prefix .. key))
			if after ~= nil then
				self:put(prefix .. key, after)
				self.writes += 1
			end
			self:wait(self.rng(1, 20) / 100) -- a crash here: it arrived, and nobody was told
			return not fails
		end,
		remove = function(key: string): boolean
			self.data[prefix .. key] = nil
			return true
		end,
	}
end

return FakeStore
