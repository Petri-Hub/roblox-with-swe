local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local shared = game:GetService("ReplicatedStorage").Shared
local Floor = require(shared.world.level.Floor)
local Plan = require(shared.world.level.Plan)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Option sets that stretch the generator, each over a few seeds. Keep it a sample:
-- this runs after every edit, and Roblox's cloud stops a test after five seconds.
local CASES = {
	{},
	{ rooms = 1 },
	{ rooms = 2, deadEnds = 1 },
	{ rooms = 14, loops = 1, deadEnds = 1 },
	{ rooms = 9, openings = 1, pillars = 1, roomSize = NumberRange.new(28, 56) },
	{ rooms = 9, openings = 0, bends = 1 },
	{ rooms = 6, roomSize = NumberRange.new(20, 20), corridorWidth = 12, doorWidth = 12 },
	{ rooms = 8, longHall = 90 },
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

-- Every floor, on a one stud grid, as keys "x,z".
local function cells(plan: any): { [string]: boolean }
	local found = {}
	for _, slab in plan.floors do
		local rect = footprint(slab.cframe, slab.size)
		for x = math.floor(rect.x0), math.floor(rect.x1) do
			for z = math.floor(rect.z0), math.floor(rect.z1) do
				found[`{x},{z}`] = true
			end
		end
	end
	return found
end

describe("Level plan", function()
	it("is the same for the same seed and differs for another", function()
		expect(summary(Plan.generate({ seed = 5 }))).toBe(summary(Plan.generate({ seed = 5 })))
		local seen = {}
		for seed = 1, 6 do
			local text = summary(Plan.generate({ seed = seed }))
			expect(seen[text]).toBeNil()
			seen[text] = true
		end
	end)

	it("has the rooms asked for, every one reachable", function()
		eachPlan(2, function(plan)
			expect(#plan.rooms).toBe(plan.settings.rooms)
			local distance = Plan.distances(plan)
			local lost = 0
			for id in plan.rooms do
				lost += if distance[id] then 0 else 1
			end
			expect(lost).toBe(0)
		end)
	end)

	it("never lays two floors over each other, or two walls inside each other", function()
		eachPlan(2, function(plan)
			-- One expect per plan: thousands of them are slow on Roblox's cloud.
			local overlaps = 0
			local floors = {}
			for _, slab in plan.floors do
				local rect = footprint(slab.cframe, slab.size)
				for _, other in floors do
					overlaps += if Floor.overlaps(rect, other) then 1 else 0
				end
				table.insert(floors, rect)
			end
			local walls = {}
			for _, wall in plan.walls do
				local rect = footprint(wall.cframe, wall.size)
				local low = wall.cframe.Position.Y - wall.size.Y / 2
				local high = low + wall.size.Y
				for _, other in walls do
					if low < other.high - 0.01 and other.low < high - 0.01 then
						overlaps += if Floor.overlaps(rect, other.rect) then 1 else 0
					end
				end
				table.insert(walls, { rect = rect, low = low, high = high })
			end
			expect(overlaps).toBe(0)
		end)
	end)

	it("closes the building: beside every floor is more floor or a full wall", function()
		eachPlan(1, function(plan)
			local floor = cells(plan)
			local walled = {}
			for _, wall in plan.walls do
				if wall.size.Y >= plan.settings.height then
					local rect = footprint(wall.cframe, wall.size)
					for x = math.floor(rect.x0), math.floor(rect.x1) do
						for z = math.floor(rect.z0), math.floor(rect.z1) do
							walled[`{x},{z}`] = true
						end
					end
				end
			end
			local holes = 0
			for key in floor do
				local x, z = string.match(key, "(-?%d+),(-?%d+)")
				for dx = -1, 1 do
					for dz = -1, 1 do
						local near = `{tonumber(x) :: number + dx},{tonumber(z) :: number + dz}`
						if not floor[near] and not walled[near] then
							holes += 1
						end
					end
				end
			end
			expect(holes).toBe(0)
		end)
	end)

	it("opens rooms into each other and bends corridors when asked", function()
		local joined, bent, straight = 0, 0, 0
		for seed = 1, 4 do
			local plan = Plan.generate({ seed = seed, rooms = 10 })
			for _, opening in plan.openings do
				joined += if opening.other > 0 then 1 else 0
			end
			for _, corridor in plan.corridors do
				if #corridor.rects > 1 then
					bent += 1
				else
					straight += 1
				end
			end
		end
		expect(joined).toBeGreaterThan(10)
		expect(bent).toBeGreaterThan(15)
		expect(straight).toBeGreaterThan(15)
	end)

	it("offsets doorways from the middle of their wall", function()
		local off, all = 0, 0
		for seed = 1, 4 do
			local plan = Plan.generate({ seed = seed })
			for _, opening in plan.openings do
				local r, o = plan.rooms[opening.room].rect, opening.rect
				local along = if opening.side == "north" or opening.side == "south"
					then (o.x0 + o.x1 - r.x0 - r.x1) / 2
					else (o.z0 + o.z1 - r.z0 - r.z1) / 2
				off += if math.abs(along) >= 3 then 1 else 0
				all += 1
			end
		end
		expect(off / all).toBeGreaterThan(0.6)
	end)

	it("puts the exit in a room as far from the start as any", function()
		eachPlan(2, function(plan)
			local distance = Plan.distances(plan)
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
		eachPlan(1, function(plan)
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
				local blocked = 0
				for index = before + 1, #floor.solid do
					for _, doorway in doorways do
						blocked += if Floor.overlaps(floor.solid[index], doorway) then 1 else 0
					end
				end
				expect(blocked).toBe(0)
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

	it("runs one corridor far into nothing when asked", function()
		local plan = Plan.generate({ seed = 3, rooms = 8, longHall = 90 })
		local longest = 0
		for _, corridor in plan.corridors do
			for _, rect in corridor.rects do
				longest = math.max(longest, rect.x1 - rect.x0, rect.z1 - rect.z0)
			end
		end
		expect(longest).toBe(90)
	end)
end)
