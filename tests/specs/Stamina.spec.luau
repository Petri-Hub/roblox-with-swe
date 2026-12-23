local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local shared = game:GetService("ReplicatedStorage").Shared.player.stance
local Config = require(shared.Config)
local Stamina = require(shared.Stamina)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local rules = Config.settings(nil).stamina

local function run(body, seconds, input)
	local gait = "still"
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		gait = Stamina.step(body, rules, 0.1, input)
	end
	return gait
end

local sprint = { sprint = true, crouch = false, moving = true }
local rest = { sprint = false, crouch = false, moving = false }

describe("Stamina", function()
	it("drains while sprinting and stops when dry", function()
		local body = Stamina.new(rules)
		expect(run(body, 5, sprint)).toBe("sprint")
		expect(body.stamina).toBeCloseTo(10)
		expect(run(body, 1, sprint)).toBe("walk")
		expect(body.exhausted).toBe(true)
	end)

	it("keeps a tired player walking until enough is back", function()
		local body = Stamina.new(rules)
		run(body, 6, sprint)
		run(body, 1.5, rest)
		expect(body.stamina < rules.resume).toBe(true)
		expect(run(body, 0.1, sprint)).toBe("walk")
		run(body, 3, rest)
		expect(run(body, 0.1, sprint)).toBe("sprint")
	end)

	it("waits before it recovers and never passes the maximum", function()
		local body = Stamina.new(rules)
		run(body, 2, sprint)
		local low = body.stamina
		run(body, 0.8, rest)
		expect(body.stamina).toBe(low)
		run(body, 30, rest)
		expect(body.stamina).toBe(rules.max)
	end)

	it("costs nothing standing still or crouching", function()
		local body = Stamina.new(rules)
		expect(run(body, 2, { sprint = true, crouch = false, moving = false })).toBe("still")
		expect(run(body, 2, { sprint = true, crouch = true, moving = true })).toBe("crouch")
		expect(body.stamina).toBe(rules.max)
	end)

	it("takes a game's numbers and turns abilities off", function()
		local settings = Config.settings({ speeds = { sprint = 30 }, stamina = { max = 10 }, crouch = false })
		expect(settings.speeds.sprint).toBe(30)
		expect(settings.speeds.walk).toBe(11)
		expect(settings.stamina.max).toBe(10)
		expect(settings.sprint).toBe(true)
		expect(settings.crouch).toBe(false)
		-- a pool smaller than `resume` must still come back
		local body = Stamina.new(settings.stamina)
		body.stamina, body.exhausted = 10, true
		Stamina.step(body, settings.stamina, 0.1, rest)
		expect(body.exhausted).toBe(false)
	end)
end)
