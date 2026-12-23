-- The floor of one room, to stand things on without ever blocking a way: nothing
-- covers a doorway, and every doorway, front and kept point stays walkable.

export type Rect = { x0: number, z0: number, x1: number, z1: number }
export type Point = { x: number, z: number }
export type Spot = { x: number, z: number, yaw: number } -- yaw 0 faces -Z

export type Floor = {
	rect: Rect,
	solid: { Rect }, -- what stands on the floor
	open: { Rect }, -- doorways and fronts, which nothing may cover
	points: { Point }, -- must stay reachable from one another
}

local Floor = {}

local BODY = 1.5 -- half the width a character needs
local FRONT = 3 -- room in front of a thing, for its doors and drawers
-- Where someone stands to use it: a body's width away, plus half a grid cell of error.
local STAND = BODY + 0.6

function Floor.new(rect: Rect): Floor
	return { rect = rect, solid = {}, open = {}, points = {} }
end

function Floor.overlaps(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
end

local function inside(rect: Rect, outer: Rect): boolean
	local slack = 0.01 -- positions that went through a CFrame are not exact
	return rect.x0 >= outer.x0 - slack
		and rect.z0 >= outer.z0 - slack
		and rect.x1 <= outer.x1 + slack
		and rect.z1 <= outer.z1 + slack
end

local function clearOf(rect: Rect, others: { Rect }): boolean
	for _, other in others do
		if Floor.overlaps(rect, other) then
			return false
		end
	end
	return true
end

-- Whether every point can be walked to from the first, on a one stud grid.
function Floor.connected(floor: Floor): boolean
	local rect, points = floor.rect, floor.points
	if #points < 2 then
		return true
	end
	local width, depth = math.floor(rect.x1 - rect.x0), math.floor(rect.z1 - rect.z0)
	local function index(point: Point): number
		local column = math.clamp(math.floor(point.x - rect.x0), 0, width - 1)
		local row = math.clamp(math.floor(point.z - rect.z0), 0, depth - 1)
		return row * width + column
	end
	-- Mark what a body cannot stand on once, so the walk below is cheap.
	local blocked: { boolean } = table.create(width * depth, false)
	for _, o in floor.solid do
		local firstColumn = math.max(0, math.floor(o.x0 - BODY - rect.x0))
		local lastColumn = math.min(width - 1, math.floor(o.x1 + BODY - rect.x0))
		local firstRow = math.max(0, math.floor(o.z0 - BODY - rect.z0))
		local lastRow = math.min(depth - 1, math.floor(o.z1 + BODY - rect.z0))
		for row = firstRow, lastRow do
			local z = rect.z0 + row + 0.5
			local dz = z - math.clamp(z, o.z0, o.z1)
			for column = firstColumn, lastColumn do
				local x = rect.x0 + column + 0.5
				local dx = x - math.clamp(x, o.x0, o.x1)
				if dx * dx + dz * dz < BODY * BODY then
					blocked[row * width + column + 1] = true
				end
			end
		end
	end
	local function free(cell: number): boolean
		local x, z = rect.x0 + cell % width + 0.5, rect.z0 + cell // width + 0.5
		local walls = x < rect.x0 + BODY or x > rect.x1 - BODY or z < rect.z0 + BODY or z > rect.z1 - BODY
		return not walls and not blocked[cell + 1]
	end

	-- A point near a wall counts as reached when the walkable cell beside it is.
	local function settle(point: Point): number
		return index({
			x = math.clamp(point.x, rect.x0 + BODY, rect.x1 - BODY - 0.5),
			z = math.clamp(point.z, rect.z0 + BODY, rect.z1 - BODY - 0.5),
		})
	end

	local start = settle(points[1])
	if not free(start) then
		return false
	end
	local seen = { [start] = true }
	local queue = { start }
	local head = 1
	while head <= #queue do
		local cell = queue[head]
		head += 1
		local column = cell % width
		for _, other in
			{
				if column > 0 then cell - 1 else -1,
				if column < width - 1 then cell + 1 else -1,
				cell - width,
				cell + width,
			}
		do
			if other >= 0 and other < width * depth and not seen[other] and free(other) then
				seen[other] = true
				table.insert(queue, other)
			end
		end
	end
	for _, point in points do
		if not seen[settle(point)] then
			return false
		end
	end
	return true
end

-- The footprint of a width x depth thing at a spot, grown forward by `ahead`.
local function footprint(spot: Spot, width: number, depth: number, ahead: number): Rect
	local turned = spot.yaw == 90 or spot.yaw == 270
	local hx, hz = (if turned then depth else width) / 2, (if turned then width else depth) / 2
	local rect = { x0 = spot.x - hx, z0 = spot.z - hz, x1 = spot.x + hx, z1 = spot.z + hz }
	if ahead > 0 then
		if spot.yaw == 0 then
			rect = { x0 = rect.x0, x1 = rect.x1, z0 = rect.z0 - ahead, z1 = rect.z0 }
		elseif spot.yaw == 180 then
			rect = { x0 = rect.x0, x1 = rect.x1, z0 = rect.z1, z1 = rect.z1 + ahead }
		elseif spot.yaw == 90 then
			rect = { x0 = rect.x0 - ahead, x1 = rect.x0, z0 = rect.z0, z1 = rect.z1 }
		else
			rect = { x0 = rect.x1, x1 = rect.x1 + ahead, z0 = rect.z0, z1 = rect.z1 }
		end
	end
	return rect
end

-- Takes the floor at `spot` when that blocks nothing.
function Floor.claim(floor: Floor, spot: Spot, width: number, depth: number): boolean
	local body = footprint(spot, width, depth, 0)
	local front = footprint(spot, width, depth, FRONT)
	if not inside(body, floor.rect) or not inside(front, floor.rect) then
		return false
	end
	if not clearOf(body, floor.solid) or not clearOf(body, floor.open) or not clearOf(front, floor.solid) then
		return false
	end
	table.insert(floor.solid, body)
	local near = footprint(spot, width, depth, STAND * 2) -- its middle is STAND ahead
	table.insert(floor.points, { x = (near.x0 + near.x1) / 2, z = (near.z0 + near.z1) / 2 })
	if Floor.connected(floor) then
		table.insert(floor.open, front)
		return true
	end
	table.remove(floor.solid)
	table.remove(floor.points)
	return false
end

local function firstFree(floor: Floor, random: Random, spots: { Spot }, width: number, depth: number): Spot?
	random:Shuffle(spots)
	for _, spot in spots do
		if Floor.claim(floor, spot, width, depth) then
			return spot
		end
	end
	return nil
end

-- A free spot with its back on a wall, facing into the room. Nil when none fits.
function Floor.against(floor: Floor, random: Random, width: number, depth: number): Spot?
	local r, half = floor.rect, width / 2
	local spots: { Spot } = {}
	for x = r.x0 + half + 0.25, r.x1 - half - 0.25 do
		table.insert(spots, { x = x, z = r.z1 - depth / 2, yaw = 0 })
		table.insert(spots, { x = x, z = r.z0 + depth / 2, yaw = 180 })
	end
	for z = r.z0 + half + 0.25, r.z1 - half - 0.25 do
		table.insert(spots, { x = r.x1 - depth / 2, z = z, yaw = 90 })
		table.insert(spots, { x = r.x0 + depth / 2, z = z, yaw = 270 })
	end
	return firstFree(floor, random, spots, width, depth)
end

-- A free spot away from the walls, with room to walk around it. Nil when none fits.
function Floor.middle(floor: Floor, random: Random, width: number, depth: number): Spot?
	local r, gap = floor.rect, 3.5
	local spots: { Spot } = {}
	for x = r.x0 + gap + width / 2, r.x1 - gap - width / 2, 2 do
		for z = r.z0 + gap + depth / 2, r.z1 - gap - depth / 2, 2 do
			table.insert(spots, { x = x, z = z, yaw = random:NextInteger(0, 1) * 180 })
		end
	end
	return firstFree(floor, random, spots, width, depth)
end

return Floor
