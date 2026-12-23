-- A small stand-in for JestGlobals: it collects the tests of one spec file and runs them.
local matching = require("./expect")
local stop = require("./stop")

type Failure = { name: string?, lines: { string }, at: string? }
type Timing = { name: string, seconds: number }

-- Roblox's cloud stops a test after 5 s, and this computer can be the faster one.
local TOO_SLOW = 3
type Block = {
	name: string?,
	children: { any },
	beforeAll: { () -> () },
	beforeEach: { () -> () },
	afterEach: { () -> () },
	afterAll: { () -> () },
}

local function newBlock(name: string?): Block
	return { name = name, children = {}, beforeAll = {}, beforeEach = {}, afterEach = {}, afterAll = {} }
end

local function tidy(text: string): string
	local message = string.gsub(text, "\n?%[Stack Begin%].*", "")
	message = string.gsub(message, "\n?stack traceback:.*", "")
	message = string.gsub(message, '%[string "(.-)"%]', "%1")
	message = string.gsub(message, "^<LuaError%(\n?", "")
	return message
end

-- The line of the spec that was running, or of the module when no spec line is on the stack.
local function location(): string?
	local fallback = nil
	for level = 2, 100 do
		local source, line = debug.info(level, "sl")
		if not source then
			break
		end
		local path = string.match(source, '^%[string "(.-)"%]$')
		if path and string.match(path, "^tests/") then
			return `{path}:{line}`
		end
		if path then
			fallback = fallback or `{path}:{line}`
		end
	end
	return fallback
end

local function describeError(thrown: any): { string }
	if type(thrown) == "table" and thrown.expected then
		return { `expected: {thrown.expected}`, `received: {thrown.received}` }
	end
	local text = if type(thrown) == "table" then matching.show(thrown) else tostring(thrown)
	return { tidy(text) }
end

-- Runs a function and returns why it failed, or nil. A yield counts as a failure: nothing
-- here would ever resume it.
local function protect(run: () -> ()): Failure?
	stop.reason = nil
	local failure: Failure? = nil
	local thread = coroutine.create(function()
		xpcall(run, function(thrown)
			failure = { lines = describeError(thrown), at = location() }
		end)
	end)
	local resumed, problem = coroutine.resume(thread)
	if not resumed then
		failure = { lines = describeError(problem) }
	elseif coroutine.status(thread) ~= "dead" then
		failure = { lines = { "this spec yields, which needs the engine: run make test-on-system" } }
	end
	if stop.reason then
		failure = { lines = { stop.reason }, at = failure and failure.at }
	end
	return failure
end

local function hasTests(block: Block): boolean
	for _, child in block.children do
		if child.run or hasTests(child) then
			return true
		end
	end
	return false
end

local function newFile()
	local root = newBlock(nil)
	local current = root
	local running = false

	local function checkCollecting(what: string)
		if running then
			error(`{what} cannot be called inside a test or a hook`, 3)
		end
	end

	local function describe(name: string, body: () -> ())
		checkCollecting("describe")
		local parent = current
		local block = newBlock(tostring(name))
		table.insert(parent.children, block)
		current = block
		body()
		current = parent
	end

	local function add(name: string, run: () -> ())
		checkCollecting("it")
		table.insert(current.children, { name = tostring(name), run = run })
	end

	local function it(name: string, run: any)
		if type(run) == "function" and debug.info(run, "a") > 0 then
			stop.unsupported("a done callback")
		end
		add(name, function()
			local result = run()
			if type(result) == "table" then
				stop.unsupported("a test that returns a table or a promise")
			end
		end)
	end

	local function each(rows: { any })
		if type(rows) ~= "table" or #rows == 0 or not matching.isArray(rows) then
			stop.unsupported("it.each with anything but a non-empty array of rows")
		end
		return function(title: string, run: (...any) -> ())
			local spread = true
			for _, row in rows do
				spread = spread and matching.isArray(row)
			end
			for index, row in rows do
				local values = if spread then row else { row }
				local name = string.gsub(title, "%%#", tostring(index))
				for _, value in values do
					name = string.gsub(name, "%%[sdifjoOp]", function()
						return if type(value) == "string" then value else matching.show(value)
					end, 1)
				end
				if not spread and type(row) == "table" then
					name = string.gsub(name, "%$([%w_]+)", function(key)
						return tostring(row[key])
					end)
				end
				add(name, function()
					run(table.unpack(values))
				end)
			end
		end
	end

	local function unsupportedMembers(name: string, members: { [string]: any }, call: any): any
		return setmetatable({}, {
			__call = function(_, ...)
				return call(...)
			end,
			__index = function(_, key: string)
				return members[key] or stop.unsupported(`{name}.{key}`)
			end,
		})
	end

	local test = unsupportedMembers("it", { each = each }, it)
	local globals: any = {
		describe = unsupportedMembers("describe", {}, describe),
		it = test,
		test = test,
		expect = matching.expect,
	}
	for _, hook in { "beforeAll", "beforeEach", "afterEach", "afterAll" } do
		globals[hook] = function(run: () -> ())
			checkCollecting(hook)
			table.insert((current :: any)[hook], run)
		end
	end
	setmetatable(globals, {
		__index = function(_, name: string)
			return unsupportedMembers(name, {}, function()
				stop.unsupported(name)
			end)
		end,
	})

	-- Runs what `load` collects. Returns how many tests passed, every failure and the slowest test.
	local function run(load: () -> ()): (number, { Failure }, Timing?)
		local passed = 0
		local failures: { Failure } = {}
		local slowest: Timing? = nil

		-- Keeps the slowest, and returns why a test that took this long must fail.
		local function timed(name: string, began: number): Failure?
			local seconds = os.clock() - began
			if not slowest or seconds > slowest.seconds then
				slowest = { name = name, seconds = seconds }
			end
			if seconds < TOO_SLOW then
				return nil
			end
			return {
				lines = {
					string.format("took %.1f s, and Roblox's cloud stops a test after 5 s", seconds),
					"usually an expect inside a loop: collect in the loop, then expect once",
				},
			}
		end

		local function report(failure: Failure?, name: string)
			if failure then
				failure.name = name
				table.insert(failures, failure)
			end
		end

		local loadFailure = protect(load)
		if loadFailure then
			report(loadFailure, "(could not load)")
			return 0, failures
		end
		if not hasTests(root) then
			report({ lines = { "Your test suite must contain at least one test" } }, "(no tests)")
			return 0, failures
		end
		running = true

		local function runBlock(block: Block, path: { string }, ancestors: { Block }, broken: Failure?)
			if not hasTests(block) then
				return
			end
			local blocks = table.clone(ancestors)
			table.insert(blocks, block)
			for _, hook in block.beforeAll do
				local began = os.clock()
				broken = broken or protect(hook)
				local name = table.clone(path)
				table.insert(name, "beforeAll")
				broken = broken or timed(table.concat(name, " > "), began)
			end

			for _, child in block.children do
				local names = table.clone(path)
				table.insert(names, child.name)
				if not child.run then
					runBlock(child, names, blocks, broken)
					continue
				end
				local failure = broken and table.clone(broken)
				if not failure then
					local began = os.clock()
					for _, outer in blocks do
						for _, hook in outer.beforeEach do
							failure = failure or protect(hook)
						end
					end
					failure = failure or protect(child.run)
					for index = #blocks, 1, -1 do
						for _, hook in blocks[index].afterEach do
							local late = protect(hook)
							failure = failure or late
						end
					end
					local slow = timed(table.concat(names, " > "), began)
					failure = failure or slow
				end
				if failure then
					report(failure, table.concat(names, " > "))
				else
					passed += 1
				end
			end

			for _, hook in block.afterAll do
				local name = table.clone(path)
				table.insert(name, "afterAll")
				report(protect(hook), table.concat(name, " > "))
			end
		end

		runBlock(root, {}, {}, nil)
		return passed, failures, slowest
	end

	return { globals = globals, run = run }
end

return newFile
