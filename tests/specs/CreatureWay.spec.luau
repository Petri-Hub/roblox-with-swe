local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local shared = game:GetService("ReplicatedStorage").Shared.world.creature
local Graph = require(shared.Graph)
local Walk = require(shared.Walk)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- A wall along z = 0 with one door at x 8 to 12.
local function clear(from, to)
	if (from.Z < 0) == (to.Z < 0) then
		return true
	end
	local x = from.X + (to.X - from.X) * (from.Z / (from.Z - to.Z))
	return x > 8 and x < 12
end

local points = { Vector3.new(0, 0, -5), Vector3.new(10, 0, -3), Vector3.new(10, 0, 3), Vector3.new(0, 0, 5) }

describe("creature routes", function()
	it("goes round through the door", function()
		local links = Graph.link(points, clear)
		local from, to = Vector3.new(-4, 0, -5), Vector3.new(-4, 3, 5)
		local route = Graph.route(points, links, from, to, clear)
		local previous = from
		for _, place in route do
			expect(clear(previous, place)).toBe(true)
			previous = place
		end
		expect(previous).toEqual(Vector3.new(-4, 0, 5))
	end)

	it("walks straight when it can", function()
		local links = Graph.link(points, clear)
		local route = Graph.route(points, links, Vector3.new(0, 0, -5), Vector3.new(5, 3, -5), clear)
		expect(route).toEqual({ Vector3.new(5, 0, -5) })
	end)

	it("says when the points don't connect", function()
		local links = Graph.link(points, clear, { { 1, 2 }, { 3, 4 } })
		expect(Graph.route(points, links, Vector3.new(0, 0, -5), Vector3.new(0, 0, 5), clear)).toBeNil()
	end)

	it("turns round before walking back", function()
		local walker = { position = Vector3.zero, heading = 0, route = { Vector3.new(0, 0, 10) } }
		expect(Walk.step(walker, 10, 7, 0.1)).toBe(0)
		local moved = 0
		for _ = 1, 30 do
			moved += Walk.step(walker, 10, 7, 0.1)
		end
		expect(moved).toBeCloseTo(10)
		expect(#walker.route).toBe(0)
		expect(Walk.facing(walker).Z).toBeCloseTo(1)
	end)
end)
