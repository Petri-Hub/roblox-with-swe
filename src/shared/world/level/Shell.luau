-- The building as data: walls, floors, ceilings, doorways and lights. Each carries a
-- CFrame and a Size, ready for a part. Walls stand outside a room's inside rectangle,
-- and their front (-Z) faces into the space they close.

local Floor = require(script.Parent.Floor)
local Layout = require(script.Parent.Layout)
local Options = require(script.Parent.Options)

export type Slab = { cframe: CFrame, size: Vector3, theme: string }
export type Door = { cframe: CFrame, width: number, height: number, theme: string, room: number }
export type Light = { cframe: CFrame, theme: string, room: number } -- on the ceiling; room 0 is a corridor

export type Shell = {
	walls: { Slab },
	floors: { Slab },
	ceilings: { Slab },
	doors: { Door },
	lights: { Light },
}

local Shell = {}

local THICK = 1

local INWARD: { [Layout.Side]: Vector3 } = {
	north = Vector3.new(0, 0, 1),
	south = Vector3.new(0, 0, -1),
	east = Vector3.new(-1, 0, 0),
	west = Vector3.new(1, 0, 0),
}

-- A wall from `from` to `to` along the line `at`, facing `inward`, from `bottom` up.
local function wall(
	shell: Shell,
	theme: string,
	inward: Vector3,
	at: number,
	from: number,
	to: number,
	bottom: number,
	top: number
)
	if to - from <= 0.05 then
		return
	end
	local middle, y = (from + to) / 2, (bottom + top) / 2
	local out = at - (inward.X + inward.Z) * THICK / 2
	local position = if inward.X ~= 0 then Vector3.new(out, y, middle) else Vector3.new(middle, y, out)
	table.insert(shell.walls, {
		cframe = CFrame.lookAt(position, position + inward),
		size = Vector3.new(to - from, top - bottom, THICK),
		theme = theme,
	})
end

local function slabs(shell: Shell, rect: Floor.Rect, theme: string, height: number)
	local x, z = (rect.x0 + rect.x1) / 2, (rect.z0 + rect.z1) / 2
	local size = Vector3.new(rect.x1 - rect.x0, THICK, rect.z1 - rect.z0)
	table.insert(shell.floors, { cframe = CFrame.new(x, -THICK / 2, z), size = size, theme = theme })
	table.insert(shell.ceilings, { cframe = CFrame.new(x, height + THICK / 2, z), size = size, theme = theme })
end

local function room(shell: Shell, settings: Options.Settings, data: Layout.Room)
	local r, height, theme = data.rect, settings.height, data.theme
	slabs(shell, r, theme, height)
	local sides: { { side: Layout.Side, at: number, from: number, to: number } } = {
		-- North and south reach past the corners.
		{ side = "north", at = r.z0, from = r.x0 - THICK, to = r.x1 + THICK },
		{ side = "south", at = r.z1, from = r.x0 - THICK, to = r.x1 + THICK },
		{ side = "west", at = r.x0, from = r.z0, to = r.z1 },
		{ side = "east", at = r.x1, from = r.z0, to = r.z1 },
	}
	for _, s in sides do
		local inward = INWARD[s.side]
		local centre = data.doors[s.side]
		if not centre then
			wall(shell, theme, inward, s.at, s.from, s.to, 0, height)
			continue
		end
		local half = settings.doorWidth / 2
		wall(shell, theme, inward, s.at, s.from, centre - half, 0, height)
		wall(shell, theme, inward, s.at, centre + half, s.to, 0, height)
		wall(shell, theme, inward, s.at, centre - half, centre + half, settings.doorHeight, height)
		local out = s.at - (inward.X + inward.Z) * THICK / 2
		local position = if inward.X ~= 0 then Vector3.new(out, 0, centre) else Vector3.new(centre, 0, out)
		table.insert(shell.doors, {
			cframe = CFrame.lookAt(position, position + inward),
			width = settings.doorWidth,
			height = settings.doorHeight,
			theme = theme,
			room = data.id,
		})
	end

	local columns = math.max(1, math.floor((r.x1 - r.x0) / 20 + 0.5))
	local rows = math.max(1, math.floor((r.z1 - r.z0) / 20 + 0.5))
	for column = 1, columns do
		for row = 1, rows do
			local x = r.x0 + (r.x1 - r.x0) * (column - 0.5) / columns
			local z = r.z0 + (r.z1 - r.z0) * (row - 0.5) / rows
			table.insert(shell.lights, { cframe = CFrame.new(x, height, z), theme = theme, room = data.id })
		end
	end
end

local function corridor(shell: Shell, settings: Options.Settings, data: Layout.Corridor, theme: string)
	local r, height = data.rect, settings.height
	slabs(shell, r, theme, height)
	-- It stops at the walls of the rooms; a dead end closes itself.
	local lowRoom, highRoom = true, true
	if data.b == 0 then
		local forward = data.side == "south" or data.side == "east"
		lowRoom, highRoom = forward, not forward
	end
	local start = (if data.alongX then r.x0 else r.z0) + (if lowRoom then THICK else 0)
	local finish = (if data.alongX then r.x1 else r.z1) - (if highRoom then THICK else 0)
	if data.alongX then
		wall(shell, theme, INWARD.north, r.z0, start, finish, 0, height)
		wall(shell, theme, INWARD.south, r.z1, start, finish, 0, height)
	else
		wall(shell, theme, INWARD.west, r.x0, start, finish, 0, height)
		wall(shell, theme, INWARD.east, r.x1, start, finish, 0, height)
	end
	if data.b == 0 then
		local side: Layout.Side = if data.alongX
			then (if lowRoom then "east" else "west")
			else (if lowRoom then "south" else "north")
		local at = if data.alongX then (if lowRoom then r.x1 else r.x0) else (if lowRoom then r.z1 else r.z0)
		local from, to = if data.alongX then r.z0 else r.x0, if data.alongX then r.z1 else r.x1
		wall(shell, theme, INWARD[side], at, from - THICK, to + THICK, 0, height)
	end
	local x, z = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	table.insert(shell.lights, { cframe = CFrame.new(x, height, z), theme = theme, room = 0 })
end

function Shell.build(settings: Options.Settings, layout: Layout.Layout): Shell
	local shell: Shell = { walls = {}, floors = {}, ceilings = {}, doors = {}, lights = {} }
	for _, data in layout.rooms do
		room(shell, settings, data)
	end
	for _, data in layout.corridors do
		corridor(shell, settings, data, layout.rooms[data.a].theme)
	end
	return shell
end

return Shell
