local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local shared = game:GetService("ReplicatedStorage").Shared
local Floor = require(shared.world.level.Floor)
local Plan = require(shared.world.level.Plan)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Option sets that stretch the generator, each over many seeds.
local CASES = {
	{},
	{ rooms = 1 },
	{ rooms = 2, deadEnds = 1 },
	{ rooms = 20, loops = 1, deadEnds = 1 },
	{ rooms = 9, loops = 0, deadEnds = 0, roomSize = NumberRange.new(16, 48) },
	{ rooms = 6, roomSize = NumberRange.new(20, 20), corridorWidth = 12, doorWidth = 12 },
}

local function eachPlan(seeds: number, check: (plan: any) -> ())
	for _, case in CASES do
		for seed = 1, seeds do
			local options = table.clone(case) :: any
			options.seed = seed
			check(Plan.generate(options))
		end
	end
end

local function summary(plan: any): string
	local lines = {}
	for _, list in { plan.walls, plan.floors } do
		for _, slab in list do
			table.insert(lines, `{slab.cframe} {slab.size} {slab.theme}`)
		end
	end
	table.insert(lines, `{plan.start} {plan.exit} {plan.exitRoom}`)
	return table.concat(lines, ";")
end

-- The footprint on the floor of a slab turned by a multiple of 90 degrees.
local function footprint(cframe: CFrame, size: Vector3): Floor.Rect
	local half = cframe:VectorToWorldSpace(size / 2):Abs()
	local p = cframe.Position
	return { x0 = p.X - half.X + 0.01, z0 = p.Z - half.Z + 0.01, x1 = p.X + half.X - 0.01, z1 = p.Z + half.Z - 0.01 }
end

describe("Level plan", function()
	it("is the same for the same seed and differs for another", function()
		expect(summary(Plan.generate({ seed = 5 }))).toBe(summary(Plan.generate({ seed = 5 })))
		local seen = {}
		for seed = 1, 30 do
			local text = summary(Plan.generate({ seed = seed }))
			expect(seen[text]).toBeNil()
			seen[text] = true
		end
	end)

	it("has the rooms asked for, every one reachable", function()
		eachPlan(40, function(plan)
			expect(#plan.rooms).toBe(plan.settings.rooms)
			local distance = Plan.distances(plan.rooms, plan.corridors)
			for id in plan.rooms do
				expect(distance[id]).never.toBeNil()
			end
		end)
	end)

	it("never lays two floors over each other, or two walls inside each other", function()
		eachPlan(25, function(plan)
			local floors = {}
			for _, slab in plan.floors do
				local rect = footprint(slab.cframe, slab.size)
				for _, other in floors do
					expect(Floor.overlaps(rect, other)).toBe(false)
				end
				table.insert(floors, rect)
			end
			local walls = {}
			for _, wall in plan.walls do
				local rect = footprint(wall.cframe, wall.size)
				local low = wall.cframe.Position.Y - wall.size.Y / 2
				local high = low + wall.size.Y
				for _, other in walls do
					local level = low < other.high - 0.01 and other.low < high - 0.01
					expect(level and Floor.overlaps(rect, other.rect)).toBe(false)
				end
				table.insert(walls, { rect = rect, low = low, high = high })
			end
		end)
	end)

	it("closes every corridor mouth with a doorway in the room's wall", function()
		eachPlan(25, function(plan)
			local ways = 0
			for _, corridor in plan.corridors do
				ways += if corridor.b == 0 then 1 else 2
				expect(corridor.rect.x1 - corridor.rect.x0).toBeGreaterThanOrEqual(8)
				expect(corridor.rect.z1 - corridor.rect.z0).toBeGreaterThanOrEqual(8)
			end
			expect(#plan.doors).toBe(ways)
		end)
	end)

	it("puts the exit in a room as far from the start as any", function()
		eachPlan(25, function(plan)
			local distance = Plan.distances(plan.rooms, plan.corridors)
			local farthest = 0
			for _, steps in distance do
				farthest = math.max(farthest, steps)
			end
			expect(distance[plan.exitRoom]).toBe(farthest)
		end)
	end)

	it("uses every theme", function()
		local plan = Plan.generate({ seed = 3, rooms = 6, themes = { "a", "b", "c" } })
		local seen = {}
		for _, room in plan.rooms do
			seen[room.theme] = true
		end
		expect(seen).toEqual({ a = true, b = true, c = true })
	end)

	it("refuses options that cannot work, and says why", function()
		expect(function()
			Plan.generate({ seed = 1, roomSize = NumberRange.new(10, 20) })
		end).toThrow("16 studs")
		expect(function()
			Plan.generate({ seed = 1, doorWidth = 10 })
		end).toThrow("doorWidth")
	end)
end)

describe("Level furnishing", function()
	it("never blocks a door, and keeps every way open, however full the room", function()
		eachPlan(3, function(plan)
			for id in plan.rooms do
				local floor = Plan.floor(plan, id)
				local doorways = table.clone(floor.open)
				local before = #floor.solid
				local random = Random.new(plan.settings.seed * 100 + id)
				for _ = 1, 10 do
					Floor.against(floor, random, random:NextInteger(2, 7), random:NextInteger(2, 3))
				end
				for _ = 1, 3 do
					Floor.middle(floor, random, 4, 4)
				end
				for index = before + 1, #floor.solid do
					for _, doorway in doorways do
						expect(Floor.overlaps(floor.solid[index], doorway)).toBe(false)
					end
				end
				expect(Floor.connected(floor)).toBe(true)
			end
		end)
	end)

	it("fits a piece of any depth into an empty room", function()
		local plan = Plan.generate({ seed = 4, rooms = 6 })
		for _, depth in { 2, 2.2, 2.4, 2.8, 3, 3.5 } do
			for id in plan.rooms do
				for _, width in { 2.6, 3, 5 } do
					expect(Floor.against(Plan.floor(plan, id), Random.new(id), width, depth)).never.toBeNil()
				end
			end
		end
	end)

	it("furnishes a fair room with several things", function()
		local plan = Plan.generate({ seed = 2, rooms = 4 })
		for id in plan.rooms do
			local floor = Plan.floor(plan, id)
			local random = Random.new(id)
			local placed = 0
			for _ = 1, 4 do
				if Floor.against(floor, random, 5, 3) then
					placed += 1
				end
			end
			expect(placed).toBe(4)
		end
	end)

	it("says no when nothing fits", function()
		local floor = Floor.new({ x0 = 0, z0 = 0, x1 = 16, z1 = 16 })
		expect(Floor.against(floor, Random.new(1), 20, 3)).toBeNil()
	end)
end)
