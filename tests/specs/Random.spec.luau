-- `make test` has its own `Random`. These values were measured in the real engine, so this
-- spec checks that stand-in there and the engine in Jest.
local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Random", function()
	it("gives the engine's numbers for a seed", function()
		local random = Random.new(42)
		expect(random:NextNumber()).toBe(0.22072993115387124)
		expect(random:NextNumber()).toBe(0.92027372378942629)
		expect(random:NextNumber()).toBe(0.76355000807415585)
		expect(random:NextNumber()).toBe(0.5235603366883349)
		expect(random:NextInteger(1, 100)).toBe(74)
		expect(random:NextInteger(1, 100)).toBe(79)
		expect(random:NextInteger(1, 100)).toBe(64)
		expect(random:NextInteger(1, 100)).toBe(63)
		expect(random:NextNumber(5, 9)).toBe(8.6740760240444406)
	end)

	it("shuffles like the engine", function()
		local list = { 1, 2, 3, 4, 5, 6, 7, 8 }
		Random.new(7):Shuffle(list)
		expect(list).toEqual({ 2, 5, 4, 6, 3, 1, 7, 8 })
	end)

	it("clones with its state", function()
		local random = Random.new(42)
		random:NextNumber()
		local copy = random:Clone()
		expect(copy:NextNumber()).toBe(random:NextNumber())
	end)
end)
