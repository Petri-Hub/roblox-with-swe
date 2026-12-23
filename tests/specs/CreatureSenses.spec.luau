local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local shared = game:GetService("ReplicatedStorage").Shared.world.creature
local Config = require(shared.Config)
local Senses = require(shared.Senses)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local settings = Config.settings(nil)
local sight = settings.sight
local eye = Vector3.new(0, 6, 0)
local ahead = Vector3.new(0, 0, -1)

describe("creature senses", function()
	it("sees inside its cone and not behind it", function()
		expect(Senses.inCone(sight, eye, ahead, Vector3.new(0, 3, -20), false)).toBe(true)
		expect(Senses.inCone(sight, eye, ahead, Vector3.new(0, 3, 20), false)).toBe(false)
		expect(Senses.inCone(sight, eye, ahead, Vector3.new(10, 3, -11), false)).toBe(true)
		expect(Senses.inCone(sight, eye, ahead, Vector3.new(12, 3, -10), false)).toBe(false)
	end)

	it("sees a crouching player less far", function()
		local far = Vector3.new(0, 3, -40)
		expect(Senses.inCone(sight, eye, ahead, far, false)).toBe(true)
		expect(Senses.inCone(sight, eye, ahead, far, true)).toBe(false)
	end)

	it("notices sooner up close", function()
		expect(Senses.noticeRate(sight, 0) > Senses.noticeRate(sight, 40)).toBe(true)
		expect(1 / Senses.noticeRate(sight, sight.range)).toBeCloseTo(sight.far)
	end)

	it("hears less far through walls", function()
		local source = Vector3.new(15, 0, 0)
		expect(Senses.hears(eye, source, settings.noises.walk, false, settings.muffle)).toBe(true)
		expect(Senses.hears(eye, source, settings.noises.walk, true, settings.muffle)).toBe(false)
		expect(Senses.hears(eye, source, settings.noises.crouch, false, settings.muffle)).toBe(false)
	end)

	it("keeps the default noises when a game adds one", function()
		local chosen = Config.settings({ noises = { door = 30, walk = 5 } })
		expect(chosen.noises.door).toBe(30)
		expect(chosen.noises.walk).toBe(5)
		expect(chosen.noises.thrown).toBe(70)
	end)
end)
