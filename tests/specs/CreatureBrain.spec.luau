local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local shared = game:GetService("ReplicatedStorage").Shared.world.creature
local Brain = require(shared.Brain)
local Config = require(shared.Config)
local States = require(shared.States)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local patrol = { Vector3.new(0, 0, 0), Vector3.new(20, 0, 0) }

local function make(custom)
	local world = { now = 0 }
	world.brain = Brain.new({
		settings = Config.settings(nil),
		states = States.with(custom),
		patrol = patrol,
		around = function(center)
			return { center + Vector3.new(5, 0, 0), center - Vector3.new(5, 0, 0) }
		end,
		now = 0,
	})
	-- runs for `seconds` with the same senses
	function world.run(seconds, senses)
		for index = 1, math.floor(seconds * 10 + 0.5) do
			world.now += 0.1
			Brain.step(world.brain, {
				now = world.now,
				dt = 0.1,
				visible = senses and senses.visible or {},
				heard = index == 1 and senses and senses.heard or {},
				arrived = senses ~= nil and senses.arrived == true,
			})
		end
	end
	return world
end

local player = { id = 7, position = Vector3.new(0, 3, -10), distance = 10 }

describe("creature brain", function()
	it("walks its patrol points in turn", function()
		local world = make()
		expect(world.brain.mind.goal).toEqual(patrol[1])
		world.run(2, { arrived = true })
		expect(world.brain.mind.goal).toEqual(patrol[2])
		expect(world.brain.state).toBe("Patrol")
	end)

	it("gives chase only after a moment in view", function()
		local world = make()
		world.run(0.1, { visible = { player } })
		expect(world.brain.state).toBe("Patrol")
		world.run(0.5, { visible = { player } })
		expect(world.brain.state).toBe("Chase")
		expect(world.brain.mind.goal).toEqual(player.position)
		expect(world.brain.target).toBe(7)
	end)

	it("goes to a noise, waits and returns", function()
		local world = make()
		local source = Vector3.new(30, 0, 30)
		world.run(0.1, { heard = { { position = source, reach = 70 } } })
		expect(world.brain.state).toBe("Investigate")
		expect(world.brain.mind.goal).toEqual(source)
		world.run(4, { arrived = true })
		expect(world.brain.state).toBe("Patrol")
	end)

	it("ignores a quieter noise right after a louder one", function()
		local world = make()
		local loud = Vector3.new(30, 0, 30)
		world.run(0.1, { heard = { { position = loud, reach = 70 } } })
		world.run(0.5, { heard = { { position = Vector3.new(-9, 0, 0), reach = 20 } } })
		expect(world.brain.mind.goal).toEqual(loud)
		world.run(3)
		world.run(0.1, { heard = { { position = Vector3.new(-9, 0, 0), reach = 20 } } })
		expect(world.brain.mind.goal).toEqual(Vector3.new(-9, 0, 0))
	end)

	it("searches where it lost someone, then gives up", function()
		local world = make()
		world.run(1, { visible = { player } })
		world.run(0.5)
		expect(world.brain.state).toBe("Chase")
		world.run(1, { arrived = true })
		expect(world.brain.state).toBe("Search")
		expect(world.brain.mind.goal).toEqual(player.position + Vector3.new(5, 0, 0))
		world.run(2, { arrived = true })
		expect(world.brain.mind.goal).toEqual(player.position - Vector3.new(5, 0, 0))
		world.run(2, { arrived = true })
		expect(world.brain.state).toBe("Patrol")
	end)

	it("takes a game's own state", function()
		local world = make({
			Stunned = {
				speed = 0,
				harmless = true,
				think = function(mind)
					return if mind.now - mind.since > 2 then "Patrol" else nil
				end,
			},
		})
		Brain.enter(world.brain, "Stunned")
		world.run(1, { visible = { player } })
		expect(world.brain.state).toBe("Stunned")
		world.run(1.5)
		expect(world.brain.state).toBe("Patrol")
	end)

	it("replaces a built-in state", function()
		local world = make({
			Investigate = {
				speed = 1,
				think = function()
					return "Patrol"
				end,
			},
		})
		expect(world.brain.states.Investigate.speed).toBe(1)
	end)

	it("names the states when asked for one it lacks", function()
		local world = make()
		expect(function()
			Brain.enter(world.brain, "Sleep")
		end).toThrow("Chase, Investigate, Patrol, Search")
	end)

	it("forgets everyone on reset", function()
		local world = make()
		world.run(1, { visible = { player } })
		Brain.reset(world.brain)
		expect(world.brain.state).toBe("Patrol")
		expect(world.brain.awareness[7]).toBeNil()
		expect(world.brain.mind.goal).toEqual(patrol[2])
	end)
end)
