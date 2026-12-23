local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local shared = game:GetService("ReplicatedStorage").Shared
local Builders = require(shared.world.containers.Builders)
local Furniture = require(shared.world.containers.Furniture)
local Motion = require(shared.world.interact.Motion)
local Steps = require(shared.world.interact.Steps)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local ALL = { "desk", "cabinet", "locker", "cupboard" }
local SIZES = {
	{},
	{ width = 8, height = 4, depth = 4 },
	{ width = 3.5, height = 6, depth = 2 },
}

local function eachPiece(check: (furniture: any, name: string) -> ())
	for _, name in ALL do
		for index, look in SIZES do
			-- A desk narrower than 4 has no room for its drawer.
			if not (name == "desk" and index == 3) then
				check((Builders :: any)[name](look), name)
			end
		end
	end
end

local function eachBlock(furniture: any, check: (block: any, mover: any) -> ())
	for _, block in furniture.parts do
		check(block, nil)
	end
	for _, mover in furniture.movers do
		for _, block in mover.parts do
			check(block, mover)
		end
	end
end

local function overlap(a: any, b: any): boolean
	local gap = (a.at - b.at):Abs()
	local reach = (a.size + b.size) / 2 - Vector3.new(0.02, 0.02, 0.02)
	return gap.X < reach.X and gap.Y < reach.Y and gap.Z < reach.Z
end

describe("Steps", function()
	it("opens, then takes, then closes", function()
		expect(Steps.next(false, true)).toBe("open")
		expect(Steps.next(true, true)).toBe("take")
		expect(Steps.next(true, false)).toBe("close")
		expect(Steps.next(false, false)).toBe("open")
	end)
end)

describe("Furniture", function()
	it("stands on the floor and stays inside its size, handles aside", function()
		eachPiece(function(furniture)
			local lowest = math.huge
			eachBlock(furniture, function(block)
				local half, size = block.size / 2, furniture.size
				lowest = math.min(lowest, block.at.Y - half.Y)
				expect(math.abs(block.at.X) + half.X).toBeLessThanOrEqual(size.X / 2 + 0.01)
				expect(block.at.Y + half.Y).toBeLessThanOrEqual(size.Y + 0.01)
				expect(block.at.Z + half.Z).toBeLessThanOrEqual(size.Z / 2 + 0.01)
				expect(block.at.Z - half.Z).toBeGreaterThanOrEqual(-size.Z / 2 - 0.3)
			end)
			expect(lowest).toBeCloseTo(0)
		end)
	end)

	it("opens toward the front, where the player stands", function()
		eachPiece(function(furniture)
			for _, mover in furniture.movers do
				local block = mover.parts[1]
				local motion = if mover.slide
					then { slide = mover.slide }
					else { at = mover.hinge.at, angle = mover.hinge.angle, axis = mover.hinge.axis }
				local open = Motion.pose(CFrame.new(block.at), motion, 1)
				expect(open.Position.Z).toBeLessThan(block.at.Z - 0.5)
			end
		end)
	end)

	it("hangs the prompt in front of an open drawer", function()
		eachPiece(function(furniture)
			local prompt = Furniture.prompt(furniture)
			for _, mover in furniture.movers do
				for _, block in mover.parts do
					local front = block.at.Z - block.size.Z / 2 + (if mover.slide then mover.slide.Z else 0)
					if mover.slide then
						expect(prompt.Z).toBeLessThan(front)
					end
				end
			end
		end)
	end)

	it("has no two still parts inside one another", function()
		eachPiece(function(furniture)
			for i, a in furniture.parts do
				for j = i + 1, #furniture.parts do
					expect(overlap(a, furniture.parts[j])).toBe(false)
				end
			end
		end)
	end)

	it("leaves closed movers clear of the still parts", function()
		eachPiece(function(furniture)
			eachBlock(furniture, function(block, mover)
				if mover then
					for _, still in furniture.parts do
						expect(overlap(block, still)).toBe(false)
					end
				end
			end)
		end)
	end)

	it("takes the colour, material and name a game gives", function()
		local red = Color3.new(1, 0, 0)
		local piece = Builders.locker({ name = "Crate", color = red, material = Enum.Material.WoodPlanks })
		expect(piece.name).toBe("Crate")
		expect(piece.parts[1].color).toBe(red)
		expect(piece.parts[1].material).toBe(Enum.Material.WoodPlanks)
	end)
end)
