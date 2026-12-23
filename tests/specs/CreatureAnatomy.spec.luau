local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local Anatomy = require(game:GetService("ReplicatedStorage").Shared.world.creature.Anatomy)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("walker anatomy", function()
	it("plants a foot as fast as the body advances", function()
		local first = Anatomy.foot(0.1, 1)
		local second = Anatomy.foot(0.2, 1)
		-- 0.1 of a step is 0.2 of the travel a planted foot makes
		expect(second - first).toBeCloseTo(0.2 * Anatomy.STEP)
		local _, height = Anatomy.foot(0.2, 1)
		expect(height).toBe(0)
		local _, lifted = Anatomy.foot(0.75, 1)
		expect(lifted > 1).toBe(true)
	end)

	it("keeps both bones their length", function()
		local hip, ankle = Vector3.new(0, 4, 0), Vector3.new(0, 0.5, -1)
		local knee = Anatomy.joint(hip, ankle, 2.7, 2.9, Vector3.new(0, 0, 1))
		expect((knee - hip).Magnitude).toBeCloseTo(2.7)
		expect((ankle - knee).Magnitude).toBeCloseTo(2.9)
		expect(knee.Z > 0).toBe(true)
	end)
end)
