--!strict
-- Minimal test framework for pure Luau modules, run with Lune (tests/run.luau).
local TestKit = {}

type Case = { name: string, fn: () -> () }
local cases: { Case } = {}

function TestKit.test(name: string, fn: () -> ())
	table.insert(cases, { name = name, fn = fn })
end

function TestKit.eq(got: any, want: any, msg: string?)
	if got ~= want then
		error(
			string.format(
				"%sexpected %s, got %s",
				if msg then msg .. ": " else "",
				tostring(want),
				tostring(got)
			),
			2
		)
	end
end

function TestKit.ok(cond: any, msg: string?)
	if not cond then
		error(msg or "assertion failed", 2)
	end
end

function TestKit.run(): number
	local failed = 0
	for _, c in cases do
		local okRun, err = pcall(c.fn)
		if okRun then
			print("PASS  " .. c.name)
		else
			failed += 1
			print("FAIL  " .. c.name .. "\n      " .. tostring(err))
		end
	end
	print(string.format("\n%d passed, %d failed", #cases - failed, failed))
	return failed
end

return TestKit
