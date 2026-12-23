-- `make test`: runs tests/specs in Lune, without Studio. Takes part of a file name to
-- run only the matching specs.
local fs = require("@lune/fs")
local process = require("@lune/process")
local newFile = require("@self/jest")
local roblox = require("@self/roblox")
local tree = require("@self/tree")

local SPECS = "tests/specs"
local SLOW = 0.5 -- a slowest test over this many seconds is named

local started = os.clock()
local filter = process.args[1] or ""

local paths = {}
for _, name in fs.readDir(SPECS) do
	if string.match(name, "%.spec%.luau$") and string.find(name, filter, 1, true) then
		table.insert(paths, `{SPECS}/{name}`)
	end
end
table.sort(paths)

if #paths == 0 then
	print(`no spec file in {SPECS} matches "{filter}"`)
	process.exit(1)
end

local game, jestGlobals = tree.build("test.project.json")
local passed, failed = 0, 0

for _, path in paths do
	local file = newFile()
	local load = roblox.loader(game, jestGlobals, file.globals)
	local ok, failures, slowest = file.run(function()
		load(path)
	end)
	passed += ok
	failed += #failures

	local note = ""
	if slowest and slowest.seconds > SLOW then
		note = string.format("  slow: %.1f s in %s", slowest.seconds, slowest.name)
	end
	if #failures == 0 then
		print(`ok   {path} ({ok}){note}`)
		continue
	end
	print(`FAIL {path}{note}`)
	for _, failure in failures do
		print(`  {failure.name}`)
		for _, line in failure.lines do
			print(`    {line}`)
		end
		if failure.at then
			print(`    at {failure.at}`)
		end
	end
end

local seconds = string.format("%.2f", os.clock() - started)
print(`{passed} passed, {failed} failed, {#paths} spec file(s), {seconds}s`)
process.exit(if failed == 0 then 0 else 1)
