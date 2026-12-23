-- Where rooms and corridors lie. Each room takes a cell of a coarse grid, so rooms
-- never overlap and a corridor between two neighbours is always straight.

local Floor = require(script.Parent.Floor)
local Options = require(script.Parent.Options)

export type Side = "north" | "south" | "east" | "west" -- north is -Z

export type Room = {
	id: number, -- 1 is where the player starts
	rect: Floor.Rect, -- the inside, between the walls
	theme: string,
	doors: { [Side]: number }, -- the doorway's centre along that wall
}

export type Corridor = {
	rect: Floor.Rect,
	alongX: boolean,
	a: number, -- the room it leaves
	b: number, -- the room it reaches, 0 for a dead end
	side: Side, -- the wall of `a` it leaves by
}

export type Layout = { rooms: { Room }, corridors: { Corridor } }

local Layout = {}

local SIDES: { { side: Side, x: number, z: number, back: Side } } = {
	{ side = "north", x = 0, z = -1, back = "south" },
	{ side = "south", x = 0, z = 1, back = "north" },
	{ side = "east", x = 1, z = 0, back = "west" },
	{ side = "west", x = -1, z = 0, back = "east" },
}

type Cell = { x: number, z: number }
type Link = { a: number, b: number, way: number }

local function key(x: number, z: number): string
	return `{x},{z}`
end

-- Grows a tree of neighbouring cells, then adds some of the other links as loops.
local function grow(random: Random, settings: Options.Settings): ({ Cell }, { Link }, { [string]: number })
	local cells: { Cell } = { { x = 0, z = 0 } }
	local taken = { [key(0, 0)] = 1 }
	local links: { Link } = {}
	while #cells < settings.rooms do
		local frontier: { Link } = {}
		for index, cell in cells do
			for way, step in SIDES do
				if not taken[key(cell.x + step.x, cell.z + step.z)] then
					table.insert(frontier, { a = index, b = 0, way = way })
				end
			end
		end
		local link = frontier[random:NextInteger(1, #frontier)]
		local from, step = cells[link.a], SIDES[link.way]
		table.insert(cells, { x = from.x + step.x, z = from.z + step.z })
		link.b = #cells
		taken[key(from.x + step.x, from.z + step.z)] = #cells
		table.insert(links, link)
	end

	local linked: { [string]: boolean } = {}
	for _, link in links do
		linked[key(math.min(link.a, link.b), math.max(link.a, link.b))] = true
	end
	local extra: { Link } = {}
	for index, cell in cells do
		for way, step in SIDES do
			local other = taken[key(cell.x + step.x, cell.z + step.z)]
			if other and other > index and not linked[key(index, other)] then
				table.insert(extra, { a = index, b = other, way = way })
			end
		end
	end
	random:Shuffle(extra)
	for index = 1, math.floor(#extra * math.clamp(settings.loops, 0, 1) + 0.5) do
		table.insert(links, extra[index])
	end
	return cells, links, taken
end

local function place(random: Random, settings: Options.Settings, cell: Cell): Floor.Rect
	local low, high = settings.roomSize.Min, settings.roomSize.Max
	local pitch = high + settings.corridorLength
	local function axis(at: number): (number, number)
		local size = random:NextInteger(low // 2, high // 2) * 2
		-- Off centre, but the cell's centre line must still meet the wall.
		local slack = math.floor(math.max(0, math.min((high - size) / 2, (size - settings.corridorWidth) / 2 - 1)))
		local start = at * pitch + random:NextInteger(-slack, slack) - size / 2
		return start, start + size
	end
	local x0, x1 = axis(cell.x)
	local z0, z1 = axis(cell.z)
	return { x0 = x0, z0 = z0, x1 = x1, z1 = z1 }
end

local function corridor(settings: Options.Settings, cells: { Cell }, rooms: { Room }, link: Link): Corridor
	local way = SIDES[link.way]
	local pitch = settings.roomSize.Max + settings.corridorLength
	local alongX = way.x ~= 0
	local forward = way.x + way.z > 0
	local cell = cells[link.a]
	local line = (if alongX then cell.z else cell.x) * pitch
	local half = settings.corridorWidth / 2
	local a, b = rooms[link.a].rect, if link.b > 0 then rooms[link.b].rect else nil

	local from = if alongX then (if forward then a.x1 else a.x0) else (if forward then a.z1 else a.z0)
	local to: number
	if b then
		to = if alongX then (if forward then b.x0 else b.x1) else (if forward then b.z0 else b.z1)
	else
		to = from + (if forward then 1 else -1) * settings.corridorLength
	end
	local low, high = math.min(from, to), math.max(from, to)

	rooms[link.a].doors[way.side] = line
	if link.b > 0 then
		rooms[link.b].doors[way.back] = line
	end
	local rect = if alongX
		then { x0 = low, z0 = line - half, x1 = high, z1 = line + half }
		else { x0 = line - half, z0 = low, x1 = line + half, z1 = high }
	return { rect = rect, alongX = alongX, a = link.a, b = link.b, side = way.side }
end

function Layout.generate(random: Random, settings: Options.Settings): Layout
	local cells, links, taken = grow(random, settings)

	local themes = table.clone(settings.themes)
	random:Shuffle(themes)
	local rooms: { Room } = {}
	for index, cell in cells do
		-- Every theme is used before one repeats.
		local theme = themes[(index - 1) % #themes + 1]
		local doors: { [Side]: number } = {}
		table.insert(rooms, { id = index, rect = place(random, settings, cell), theme = theme, doors = doors })
	end

	local blind: { Link } = {}
	for index, cell in cells do
		for way, step in SIDES do
			if not taken[key(cell.x + step.x, cell.z + step.z)] then
				table.insert(blind, { a = index, b = 0, way = way })
			end
		end
	end
	random:Shuffle(blind)
	local wanted = math.floor(settings.rooms * math.clamp(settings.deadEnds, 0, 1) + 0.5)
	for index = 1, math.min(wanted, #blind) do
		table.insert(links, blind[index])
	end

	local corridors: { Corridor } = {}
	for _, link in links do
		table.insert(corridors, corridor(settings, cells, rooms, link))
	end
	return { rooms = rooms, corridors = corridors }
end

return Layout
