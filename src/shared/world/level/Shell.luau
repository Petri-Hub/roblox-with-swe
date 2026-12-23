-- The building as data: walls, pillars, floors, ceilings, doorways and lights. Each
-- carries a CFrame and a Size, ready for a part. Walls stand outside a floor, and their
-- front (-Z) faces into the space they close.

local Layout = require(script.Parent.Layout)
local Options = require(script.Parent.Options)
local Rects = require(script.Parent.Rects)
local Ways = require(script.Parent.Ways)

type Rect = Rects.Rect

export type Slab = { cframe: CFrame, size: Vector3, theme: string }
-- The floor centre of a doorway, halfway through the walls, facing into `room`.
export type Door = { cframe: CFrame, width: number, height: number, depth: number, theme: string, room: number }
export type Light = { cframe: CFrame, theme: string, room: number } -- on the ceiling; room 0 is a corridor

export type Shell = {
	walls: { Slab },
	pillars: { Slab },
	floors: { Slab },
	ceilings: { Slab },
	doors: { Door },
	lights: { Light },
}

local Shell = {}

local THICK = 1
local PILLAR = 2.5
local OPEN_DROP = 2 -- how far the beam over a wide opening hangs

local INWARD: { [Ways.Side]: Vector3 } = {
	north = Vector3.new(0, 0, 1),
	south = Vector3.new(0, 0, -1),
	east = Vector3.new(-1, 0, 0),
	west = Vector3.new(1, 0, 0),
}

-- A wall piece filling `rect` from `bottom` to `top`, its front facing `inward`.
local function block(list: { Slab }, rect: Rect, bottom: number, top: number, inward: Vector3, theme: string)
	local x, z = Rects.centre(rect)
	local position = Vector3.new(x, (bottom + top) / 2, z)
	local sx, sz = rect.x1 - rect.x0, rect.z1 - rect.z0
	table.insert(list, {
		cframe = CFrame.lookAt(position, position + inward),
		size = if inward.X ~= 0 then Vector3.new(sz, top - bottom, sx) else Vector3.new(sx, top - bottom, sz),
		theme = theme,
	})
end

local function slabs(shell: Shell, rect: Rect, theme: string, height: number)
	local x, z = Rects.centre(rect)
	local size = Vector3.new(rect.x1 - rect.x0, THICK, rect.z1 - rect.z0)
	table.insert(shell.floors, { cframe = CFrame.new(x, -THICK / 2, z), size = size, theme = theme })
	table.insert(shell.ceilings, { cframe = CFrame.new(x, height + THICK / 2, z), size = size, theme = theme })
end

-- The walls round one room or corridor, leaving its openings free.
local function walls(shell: Shell, rects: { Rect }, mouths: { Rect }, theme: string, height: number)
	local cuts = table.clone(rects)
	table.move(mouths, 1, #mouths, #cuts + 1, cuts)
	for _, r in rects do
		local strips: { { side: Ways.Side, rect: Rect } } = {
			{ side = "north", rect = Rects.new(r.x0 - THICK, r.z0 - THICK, r.x1 + THICK, r.z0) },
			{ side = "south", rect = Rects.new(r.x0 - THICK, r.z1, r.x1 + THICK, r.z1 + THICK) },
			{ side = "west", rect = Rects.new(r.x0 - THICK, r.z0, r.x0, r.z1) },
			{ side = "east", rect = Rects.new(r.x1, r.z0, r.x1 + THICK, r.z1) },
		}
		for _, strip in strips do
			for _, piece in Rects.subtract(strip.rect, cuts) do
				block(shell.walls, piece, 0, height, INWARD[strip.side], theme)
				table.insert(cuts, piece) -- two strips never fill the same corner
			end
		end
	end
end

local function lights(shell: Shell, rect: Rect, theme: string, room: number, height: number)
	local columns = math.max(1, math.floor((rect.x1 - rect.x0) / 20 + 0.5))
	local rows = math.max(1, math.floor((rect.z1 - rect.z0) / 20 + 0.5))
	for column = 1, columns do
		for row = 1, rows do
			local x = rect.x0 + (rect.x1 - rect.x0) * (column - 0.5) / columns
			local z = rect.z0 + (rect.z1 - rect.z0) * (row - 0.5) / rows
			table.insert(shell.lights, { cframe = CFrame.new(x, height, z), theme = theme, room = room })
		end
	end
end

-- Pillars stand a third of the way in, clear of doorways and of the room's middle.
local function pillars(shell: Shell, random: Random, settings: Options.Settings, room: Layout.Room)
	local r = room.rect
	local width, depth = r.x1 - r.x0, r.z1 - r.z0
	if math.min(width, depth) < 28 or random:NextNumber() >= settings.pillars then
		return
	end
	local function places(low: number, length: number): { number }
		if length >= 56 then
			local step = (length - 18) / 3
			return { low + 9, low + 9 + step, low + 9 + 2 * step, low + length - 9 }
		end
		return { low + 9, low + length - 9 }
	end
	for _, x in places(r.x0, width) do
		for _, z in places(r.z0, depth) do
			local half = PILLAR / 2
			local rect = Rects.new(x - half, z - half, x + half, z + half)
			block(shell.pillars, rect, 0, settings.height, Vector3.zAxis, room.theme)
		end
	end
end

function Shell.build(random: Random, settings: Options.Settings, layout: Layout.Layout): Shell
	local shell: Shell = { walls = {}, pillars = {}, floors = {}, ceilings = {}, doors = {}, lights = {} }
	local height = settings.height
	local mouths: { Rect } = {}
	for _, opening in layout.openings do
		table.insert(mouths, opening.rect)
	end

	for _, room in layout.rooms do
		slabs(shell, room.rect, room.theme, height)
		walls(shell, { room.rect }, mouths, room.theme, height)
		lights(shell, room.rect, room.theme, room.id, height)
		pillars(shell, random, settings, room)
	end
	for _, corridor in layout.corridors do
		for _, rect in corridor.rects do
			slabs(shell, rect, corridor.theme, height)
			lights(shell, rect, corridor.theme, 0, height)
		end
		walls(shell, corridor.rects, mouths, corridor.theme, height)
	end

	for _, opening in layout.openings do
		local theme = layout.rooms[opening.room].theme
		local inward, rect = INWARD[opening.side], opening.rect
		local x, z = Rects.centre(rect)
		local top = if opening.open then height - OPEN_DROP else settings.doorHeight
		-- The floor runs through both walls, and a beam closes each of them above.
		local size = Vector3.new(rect.x1 - rect.x0, THICK, rect.z1 - rect.z0)
		table.insert(shell.floors, { cframe = CFrame.new(x, -THICK / 2, z), size = size, theme = theme })
		local own = if opening.side == "north"
			then Rects.new(rect.x0, rect.z1 - THICK, rect.x1, rect.z1)
			elseif opening.side == "south" then Rects.new(rect.x0, rect.z0, rect.x1, rect.z0 + THICK)
			elseif opening.side == "west" then Rects.new(rect.x1 - THICK, rect.z0, rect.x1, rect.z1)
			else Rects.new(rect.x0, rect.z0, rect.x0 + THICK, rect.z1)
		block(shell.walls, own, top, height, inward, theme)
		-- The far wall belongs to the corridor, or to the neighbouring room.
		for _, far in Rects.subtract(rect, { own }) do
			local beyond = if opening.other > 0 then layout.rooms[opening.other].theme else theme
			block(shell.walls, far, top, height, -inward, beyond)
		end
		if not opening.open then
			local position = Vector3.new(x, 0, z)
			table.insert(shell.doors, {
				cframe = CFrame.lookAt(position, position + inward),
				width = settings.doorWidth,
				height = settings.doorHeight,
				depth = Ways.GAP,
				theme = theme,
				room = opening.room,
			})
		end
	end
	return shell
end

return Shell
