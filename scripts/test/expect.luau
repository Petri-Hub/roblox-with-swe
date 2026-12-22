-- The matchers, following Jest Roblox (expect 3.20) where the two overlap.
local stop = require("./stop")
local tree = require("./tree")

local function isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count, sum = 0, 0
	for key in value do
		if type(key) ~= "number" or key % 1 ~= 0 or key < 1 then
			return false
		end
		count += 1
		sum += key
	end
	return next(value) == nil or (#value > 0 and sum == count * (count + 1) / 2)
end

-- Jest's Object.is: NaN equals itself, and 0 differs from -0.
local function same(a: any, b: any): boolean
	if a == b then
		return a ~= 0 or 1 / a == 1 / b
	end
	return a ~= a and b ~= b
end

local function countKeys(value: any): number
	local count = 0
	for _ in value do
		count += 1
	end
	return count
end

local function equals(a: any, b: any, seenA: { any }, seenB: { any }): boolean
	if same(a, b) then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" or isArray(a) ~= isArray(b) then
		return false
	end
	for index = #seenA, 1, -1 do
		if seenA[index] == a then
			return seenB[index] == b
		elseif seenB[index] == b then
			return false
		end
	end
	if (isArray(a) and #a ~= #b) or countKeys(a) ~= countKeys(b) then
		return false
	end
	table.insert(seenA, a)
	table.insert(seenB, b)
	for key, value in a do
		if rawget(b, key) == nil or not equals(value, b[key], seenA, seenB) then
			return false
		end
	end
	table.remove(seenA)
	table.remove(seenB)
	return true
end

local function show(value: any, seen: { [any]: boolean }?): string
	local kind = tree.typeof(value)
	if kind == "string" then
		return string.format("%q", value)
	elseif kind == "Instance" then
		return value:GetFullName()
	elseif kind ~= "table" then
		return if type(value) == "userdata" then `{kind}({value})` else tostring(value)
	end
	local visited = seen or {}
	if visited[value] then
		return "<cycle>"
	end
	visited[value] = true
	local parts = {}
	if isArray(value) then
		for _, item in value do
			table.insert(parts, show(item, visited))
		end
	else
		for key, item in value do
			table.insert(parts, `{key} = {show(item, visited)}`)
		end
		table.sort(parts)
	end
	visited[value] = nil
	return `\{{table.concat(parts, ", ")}}`
end

local function needs(ok: boolean, matcher: string, what: string, got: any)
	if not ok then
		error(`{matcher} needs {what}, got {show(got)}`, 0)
	end
end

-- The message of an error as Jest Roblox compares it: without its leading location.
local function thrownMessage(thrown: any): string
	if type(thrown) == "table" then
		return if type(thrown.message) == "string" then thrown.message else show(thrown)
	end
	local text = tostring(thrown)
	return string.match(text, "[%S+\\.]+:[0-9]+:%s(.*)") or text
end

-- Each matcher returns whether it passed, what it expected and what it received.
local matchers: { [string]: (received: any, expected: any, precision: number?) -> (boolean, string, string?) } = {}

function matchers.toBe(received, expected)
	return same(received, expected), show(expected)
end

function matchers.toEqual(received, expected)
	return equals(received, expected, {}, {}), show(expected)
end

function matchers.toBeCloseTo(received, expected, precision)
	needs(type(expected) == "number", "toBeCloseTo", "a number to expect", expected)
	needs(type(received) == "number", "toBeCloseTo", "a number", received)
	local digits = precision or 2
	local close = received == expected or math.abs(expected - received) < 10 ^ -digits / 2
	return close, `{expected} to {digits} decimal places`
end

local COMPARISONS: { [string]: { symbol: string, holds: (number, number) -> boolean } } = {
	toBeGreaterThan = {
		symbol = ">",
		holds = function(a, b)
			return a > b
		end,
	},
	toBeGreaterThanOrEqual = {
		symbol = ">=",
		holds = function(a, b)
			return a >= b
		end,
	},
	toBeLessThan = {
		symbol = "<",
		holds = function(a, b)
			return a < b
		end,
	},
	toBeLessThanOrEqual = {
		symbol = "<=",
		holds = function(a, b)
			return a <= b
		end,
	},
}

for name, comparison in COMPARISONS do
	matchers[name] = function(received, expected)
		needs(type(expected) == "number", name, "a number to expect", expected)
		needs(type(received) == "number", name, "a number", received)
		return comparison.holds(received, expected), `{comparison.symbol} {expected}`
	end
end

function matchers.toContain(received, expected)
	if type(received) == "string" then
		needs(type(expected) == "string", "toContain", "a string to look for", expected)
		return string.find(received, expected, 1, true) ~= nil, `to contain {show(expected)}`
	end
	needs(type(received) == "table", "toContain", "a string or an array", received)
	return table.find(received, expected) ~= nil, `to contain {show(expected)}`
end

function matchers.toHaveLength(received, expected)
	local hasLength = type(received) == "table" and type(received.length) == "number"
	needs(
		hasLength or type(received) == "string" or isArray(received),
		"toHaveLength",
		"a string or an array",
		received
	)
	needs(
		type(expected) == "number" and expected >= 0 and expected % 1 == 0,
		"toHaveLength",
		"a whole length",
		expected
	)
	local length = if hasLength then received.length else #received
	return length == expected, `length {expected}`, `length {length}: {show(received)}`
end

function matchers.toBeNil(received)
	return received == nil, "nil"
end

function matchers.toBeDefined(received)
	return received ~= nil, "a value that is not nil"
end

function matchers.toBeTruthy(received)
	return not not received, "a truthy value"
end

function matchers.toBeFalsy(received)
	return not received, "a falsy value"
end

function matchers.toMatch(received, expected)
	needs(type(received) == "string", "toMatch", "a string", received)
	if type(expected) ~= "string" then
		stop.unsupported("toMatch with anything but a string pattern")
	end
	return string.find(received, expected) ~= nil, `to match the pattern {show(expected)}`
end

function matchers.toThrow(received, expected)
	needs(type(received) == "function", "toThrow", "a function", received)
	if expected ~= nil and type(expected) ~= "string" then
		stop.unsupported("toThrow with anything but a string")
	end
	local ok, thrown = pcall(received)
	local wanted = if expected then `an error containing {show(expected)}` else "an error"
	if ok then
		return false, wanted, "no error"
	end
	local message = thrownMessage(thrown)
	local pass = expected == nil or string.find(message, expected, 1, true) ~= nil
	return pass, wanted, `an error: {message}`
end

local function assertion(received: any, negated: boolean): any
	return setmetatable({}, {
		__index = function(_, name: string): any
			if name == "never" then
				return assertion(received, not negated)
			end
			local matcher = matchers[name] or stop.unsupported(`the matcher {name}`)
			return function(expected: any, precision: number?)
				local pass, wanted, got = matcher(received, expected, precision)
				if pass == negated then
					error({
						expected = if negated then `never {wanted}` else wanted,
						received = got or show(received),
					}, 0)
				end
			end
		end,
	})
end

local expect = setmetatable({}, {
	__call = function(_, received: any)
		return assertion(received, false)
	end,
	__index = function(_, key: any)
		return stop.unsupported(`expect.{key}`)
	end,
})

return { expect = expect, show = show, isArray = isArray }
