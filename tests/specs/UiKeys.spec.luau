local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local Keys = require(game:GetService("ReplicatedStorage").Shared.core.ui.Keys)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Keys", function()
	it("keeps, makes and drops", function()
		local plan = Keys.plan({ "a", "b", "c" }, { "c", "d", "b" })
		expect(plan.keep).toEqual({ "c", "b" })
		expect(plan.make).toEqual({ "d" })
		expect(plan.drop).toEqual({ "a" })
	end)

	it("refuses a repeated key", function()
		expect(function()
			Keys.plan({}, { "a", "a" })
		end).toThrow()
	end)
end)
