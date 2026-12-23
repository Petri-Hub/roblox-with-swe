-- The shapes that join two rooms: an opening in a shared wall, a straight corridor, or
-- one that turns a corner. All are worked out "eastward" and then turned to any side.

local Options = require(script.Parent.Options)
local Rects = require(script.Parent.Rects)

type Rect = Rects.Rect

export type Side = "north" | "south" | "east" | "west" -- north is -Z

export type Mouth = { rect: Rect, side: Side } -- the gap in a room's wall, and which wall

export type Way = {
	rects: { Rect }, -- the corridor's floor; empty when the rooms share a wall
	from: Mouth,
	to: Mouth?, -- nil for a dead end
	open: boolean, -- a wide opening with no door
}

local Ways = {}

Ways.SIDES = { "north", "south", "east", "west" } :: { Side }

-- The thickness of two walls: the least that may lie between two floors.
Ways.GAP = 2

local BACK: { [Side]: Side } = { north = "south", south = "north", east = "west", west = "east" }

-- Turns a rect so that `side` points to +X, and back again.
function Ways.turn(rect: Rect, side: Side): Rect
	if side == "west" then
		return Rects.new(-rect.x1, rect.z0, -rect.x0, rect.z1)
	elseif side == "south" then
		return Rects.new(rect.z0, rect.x0, rect.z1, rect.x1)
	elseif side == "north" then
		return Rects.new(-rect.z1, rect.x0, -rect.z0, rect.x1)
	end
	return rect
end

function Ways.back(rect: Rect, side: Side): Rect
	if side == "north" then
		return Rects.new(rect.z0, -rect.x1, rect.z1, -rect.x0)
	end
	return Ways.turn(rect, side)
end

-- The wall that looks toward +v or -v once turned.
local function lateral(side: Side, sign: number): Side
	if side == "north" or side == "south" then
		return if sign > 0 then "east" else "west"
	end
	return if sign > 0 then "south" else "north"
end

-- The two rooms face each other with one wall between: a doorway or a wide opening.
-- `a` and `b` are already turned, `b` lying two studs beyond the +X wall of `a`.
function Ways.adjoin(random: Random, settings: Options.Settings, side: Side, a: Rect, b: Rect): Way?
	local low, high = math.max(a.z0, b.z0) + 1, math.min(a.z1, b.z1) - 1
	if high - low < settings.doorWidth then
		return nil
	end
	local open = high - low >= settings.doorWidth + 3 and random:NextNumber() < 0.6
	local width = settings.doorWidth
	if open then
		width = random:NextInteger(width + 3, math.min(high - low, 18))
	end
	local z = low + random:NextInteger(0, math.floor(high - low - width))
	local rect = Ways.back(Rects.new(a.x1, z, a.x1 + Ways.GAP, z + width), side)
	return { rects = {}, from = { rect = rect, side = side }, to = { rect = rect, side = BACK[side] }, open = open }
end

local function mouth(settings: Options.Settings, side: Side, wall: number, z: number): Rect
	local half = settings.doorWidth / 2
	return Ways.back(Rects.new(wall, z - half, wall + Ways.GAP, z + half), side)
end

-- A straight corridor between facing walls, somewhere along the span they share.
function Ways.straight(random: Random, settings: Options.Settings, side: Side, a: Rect, b: Rect): Way?
	local half = settings.corridorWidth / 2
	local low, high = math.max(a.z0, b.z0) + half, math.min(a.z1, b.z1) - half
	if high < low or b.x0 - a.x1 < 2 * Ways.GAP + 4 then
		return nil
	end
	local z = low + random:NextInteger(0, math.floor(high - low))
	local run = Rects.new(a.x1 + Ways.GAP, z - half, b.x0 - Ways.GAP, z + half)
	return {
		rects = { Ways.back(run, side) },
		from = { rect = mouth(settings, side, a.x1, z), side = side },
		to = { rect = mouth(settings, side, b.x0 - Ways.GAP, z), side = BACK[side] },
		open = false,
	}
end

-- Out of the +X wall of `a`, round a corner, and into the side of `b`.
function Ways.bent(random: Random, settings: Options.Settings, side: Side, a: Rect, b: Rect): Way?
	local half, gap = settings.corridorWidth / 2, Ways.GAP
	local sign = if b.z0 > a.z0 then 1 else -1
	-- How far along `a` the corridor may leave, and still have a leg into `b`.
	local low, high = a.z0 + half, a.z1 - half
	if sign > 0 then
		high = math.min(high, b.z0 - gap - half - 4)
	else
		low = math.max(low, b.z1 + gap + half + 4)
	end
	local near, far = math.max(a.x1 + gap + half, b.x0 + half), b.x1 - half
	if high < low or far < near then
		return nil
	end
	local z = low + random:NextInteger(0, math.floor(high - low))
	local x = near + random:NextInteger(0, math.floor(far - near))
	local edge = if sign > 0 then b.z0 else b.z1
	local first = Rects.new(a.x1 + gap, z - half, x + half, z + half)
	local second = if sign > 0
		then Rects.new(x - half, z + half, x + half, edge - gap)
		else Rects.new(x - half, edge + gap, x + half, z - half)
	local door = settings.doorWidth / 2
	local into = if sign > 0
		then Rects.new(x - door, edge - gap, x + door, edge)
		else Rects.new(x - door, edge, x + door, edge + gap)
	return {
		rects = { Ways.back(first, side), Ways.back(second, side) },
		from = { rect = mouth(settings, side, a.x1, z), side = side },
		to = { rect = Ways.back(into, side), side = lateral(side, -sign) },
		open = false,
	}
end

-- A corridor that leaves a room and goes nowhere, perhaps round a corner.
function Ways.blind(random: Random, settings: Options.Settings, side: Side, a: Rect): Way
	local half = settings.corridorWidth / 2
	local length = settings.corridorLength
	local z = a.z0 + half + random:NextInteger(0, math.floor(a.z1 - a.z0 - 2 * half))
	local start = a.x1 + Ways.GAP
	local finish = start + random:NextInteger(length.Min, length.Max)
	local rects = { Rects.new(start, z - half, finish, z + half) }
	if random:NextNumber() < settings.bends then
		local tail = random:NextInteger(length.Min, length.Max)
		local turned = if random:NextNumber() < 0.5
			then Rects.new(finish - 2 * half, z + half, finish, z + half + tail)
			else Rects.new(finish - 2 * half, z - half - tail, finish, z - half)
		table.insert(rects, turned)
	end
	for index, rect in rects do
		rects[index] = Ways.back(rect, side)
	end
	return { rects = rects, from = { rect = mouth(settings, side, a.x1, z), side = side }, to = nil, open = false }
end

return Ways
