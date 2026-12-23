-- Where rooms and corridors lie. Rooms grow one from another, in any direction and at
-- any offset, so the level follows no grid. Floors always keep two walls between them.

local Options = require(script.Parent.Options)
local Rects = require(script.Parent.Rects)
local Ways = require(script.Parent.Ways)

type Rect = Rects.Rect
type Side = Ways.Side

export type Room = {
	id: number, -- 1 is where the player starts
	rect: Rect, -- the inside, between the walls
	theme: string,
}

export type Corridor = {
	rects: { Rect }, -- one, or two when it turns a corner
	a: number, -- the room it leaves
	b: number, -- the room it reaches, 0 for a dead end
	theme: string,
}

export type Opening = {
	rect: Rect, -- the gap through the walls
	side: Side, -- the wall of `room` it is in
	room: number,
	other: number, -- the room on the far side when they share the wall, else 0
	open: boolean, -- wide, with no door
}

export type Layout = { rooms: { Room }, corridors: { Corridor }, openings: { Opening } }

local Layout = {}

local function clear(layout: Layout, rects: { Rect }): boolean
	for _, rect in rects do
		for _, room in layout.rooms do
			if Rects.near(rect, room.rect, Ways.GAP) then
				return false
			end
		end
		for _, corridor in layout.corridors do
			for _, other in corridor.rects do
				if Rects.near(rect, other, Ways.GAP) then
					return false
				end
			end
		end
	end
	return true
end

local function join(layout: Layout, way: Ways.Way, a: number, b: number)
	local shared = #way.rects == 0
	if not shared then
		local theme = layout.rooms[a].theme
		table.insert(layout.corridors, { rects = way.rects, a = a, b = b, theme = theme })
	end
	local first = { rect = way.from.rect, side = way.from.side, room = a, other = if shared then b else 0 }
	table.insert(layout.openings, {
		rect = first.rect,
		side = first.side,
		room = first.room,
		other = first.other,
		open = way.open,
	})
	local far = way.to
	if far and not shared then
		table.insert(layout.openings, { rect = far.rect, side = far.side, room = b, other = 0, open = false })
	end
end

-- Draws a new room beside `parent` and the way to it, or nil when it would not fit.
local function sprout(
	layout: Layout,
	random: Random,
	settings: Options.Settings,
	parent: Room,
	theme: string
): (Room?, Ways.Way?)
	local size, length = settings.roomSize, settings.corridorLength
	local side = Ways.SIDES[random:NextInteger(1, 4)]
	local a = Ways.turn(parent.rect, side)
	local deep, wide = random:NextInteger(size.Min, size.Max), random:NextInteger(size.Min, size.Max)
	local run = random:NextInteger(length.Min, length.Max)
	local overlap = settings.corridorWidth + 2

	local kind = random:NextNumber()
	local shape = if kind < settings.openings
		then Ways.adjoin
		elseif random:NextNumber() < settings.bends then Ways.bent
		else Ways.straight
	local b: Rect
	if shape == Ways.bent then
		local sign = if random:NextNumber() < 0.5 then 1 else -1
		local x = a.x1 + Ways.GAP + random:NextInteger(0, run)
		local edge = (if sign > 0 then a.z1 else a.z0) + sign * (random:NextInteger(length.Min, length.Max))
		b = Rects.new(x, if sign > 0 then edge else edge - wide, x + deep, if sign > 0 then edge + wide else edge)
	else
		local x = a.x1 + Ways.GAP + (if shape == Ways.adjoin then 0 else run + Ways.GAP)
		local z = random:NextInteger(a.z0 - wide + overlap, a.z1 - overlap)
		b = Rects.new(x, z, x + deep, z + wide)
	end

	local way = shape(random, settings, side, a, b)
	local room = { id = #layout.rooms + 1, rect = Ways.back(b, side), theme = theme }
	if not way or not clear(layout, { room.rect }) or not clear(layout, way.rects) then
		return nil, nil
	end
	for _, rect in way.rects do
		if Rects.near(rect, room.rect, Ways.GAP) then
			return nil, nil
		end
	end
	return room, way
end

-- A second way between two rooms that are already there, if one of the shapes fits.
local function between(layout: Layout, random: Random, settings: Options.Settings, first: Room, second: Room): Ways.Way?
	local longest = settings.corridorLength.Max * 2
	for _, side in Ways.SIDES do
		local a, b = Ways.turn(first.rect, side), Ways.turn(second.rect, side)
		local gap = b.x0 - a.x1
		-- How far apart they lie, along this side and across it.
		if b.x0 - a.x1 > longest or math.max(b.z0 - a.z1, a.z0 - b.z1) > longest then
			continue
		end
		local shapes = if gap == Ways.GAP then { Ways.adjoin } else { Ways.straight, Ways.bent }
		for _, shape in shapes do
			for _ = 1, 3 do -- each try puts it elsewhere along the walls
				local way = shape(random, settings, side, a, b)
				if way and clear(layout, way.rects) then
					return way
				end
			end
		end
	end
	return nil
end

function Layout.generate(random: Random, settings: Options.Settings): Layout
	local themes = table.clone(settings.themes)
	random:Shuffle(themes)
	local function theme(index: number): string
		return themes[(index - 1) % #themes + 1] -- every theme is used before one repeats
	end

	local size = settings.roomSize
	local w, d = random:NextInteger(size.Min, size.Max), random:NextInteger(size.Min, size.Max)
	local start = Rects.new(-(w // 2), -(d // 2), w - w // 2, d - d // 2)
	local layout: Layout = { rooms = { { id = 1, rect = start, theme = theme(1) } }, corridors = {}, openings = {} }

	local tries = 0
	while #layout.rooms < settings.rooms do
		tries += 1
		assert(tries < settings.rooms * 500, "level: the rooms do not fit; use longer corridors")
		local parent = layout.rooms[random:NextInteger(1, #layout.rooms)]
		local room, way = sprout(layout, random, settings, parent, theme(#layout.rooms + 1))
		if room and way then
			table.insert(layout.rooms, room)
			join(layout, way, parent.id, room.id)
		end
	end

	local joined: { [string]: boolean } = {}
	for _, corridor in layout.corridors do
		joined[`{corridor.a},{corridor.b}`] = true
	end
	for _, opening in layout.openings do
		joined[`{opening.room},{opening.other}`] = true
	end
	local pairs: { { Room } } = {}
	for i, first in layout.rooms do
		for j = i + 1, #layout.rooms do
			if not joined[`{i},{j}`] and not joined[`{j},{i}`] then
				table.insert(pairs, { first, layout.rooms[j] })
			end
		end
	end
	random:Shuffle(pairs)
	local loops = math.floor(settings.rooms * math.clamp(settings.loops, 0, 1) + 0.5)
	for _, pair in pairs do
		if loops <= 0 then
			break
		end
		local way = between(layout, random, settings, pair[1], pair[2])
		if way then
			join(layout, way, pair[1].id, pair[2].id)
			loops -= 1
		end
	end

	local blind = math.floor(settings.rooms * math.clamp(settings.deadEnds, 0, 1) + 0.5)
	for _ = 1, blind * 30 do
		if blind <= 0 then
			break
		end
		local room = layout.rooms[random:NextInteger(1, #layout.rooms)]
		local side = Ways.SIDES[random:NextInteger(1, 4)]
		local way = Ways.blind(random, settings, side, Ways.turn(room.rect, side))
		-- It must also stay away from the room it leaves, wherever it turns.
		if clear(layout, way.rects) then
			join(layout, way, room.id, 0)
			blind -= 1
		end
	end

	if settings.longHall > 0 then
		local long = table.clone(settings)
		long.corridorLength = NumberRange.new(settings.longHall, settings.longHall)
		long.bends = 0
		-- the first wall with that much nothing behind it
		for _, room in layout.rooms do
			local placed = false
			for _, side in Ways.SIDES do
				local way = Ways.blind(random, long, side, Ways.turn(room.rect, side))
				if not placed and clear(layout, way.rects) then
					join(layout, way, room.id, 0)
					placed = true
				end
			end
			if placed then
				break
			end
		end
	end
	return layout
end

return Layout
