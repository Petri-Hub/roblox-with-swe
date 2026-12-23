-- A whole level as data, from its options alone: the same options give the same level.
-- Positions are relative to the middle of the first room's cell, floor top at 0.

local Floor = require(script.Parent.Floor)
local Layout = require(script.Parent.Layout)
local Options = require(script.Parent.Options)
local Shell = require(script.Parent.Shell)

export type Plan = Shell.Shell & {
	settings: Options.Settings,
	rooms: { Layout.Room },
	corridors: { Layout.Corridor },
	start: CFrame, -- on the floor of room 1, facing a way out
	exit: CFrame, -- on a wall of the farthest room, facing into it
	exitRoom: number,
	spots: { Vector3 }, -- floor points that can be walked to; furnishing keeps them free
}

local Plan = {}

local DOOR_DEPTH = 6 -- how far in front of a doorway stays empty
local EXIT_WIDTH, EXIT_DEPTH = 7, 1

local function centre(rect: Floor.Rect): (number, number)
	return (rect.x0 + rect.x1) / 2, (rect.z0 + rect.z1) / 2
end

-- Corridors between two rooms, walked from room 1: how many steps to each room.
function Plan.distances(rooms: { Layout.Room }, corridors: { Layout.Corridor }): { [number]: number }
	local distance = { [1] = 0 }
	local queue = { 1 }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head += 1
		for _, corridor in corridors do
			local other = if corridor.a == current then corridor.b elseif corridor.b == current then corridor.a else 0
			if other > 0 and #rooms >= other and not distance[other] then
				distance[other] = distance[current] + 1
				table.insert(queue, other)
			end
		end
	end
	return distance
end

-- The floor of a room with its doorways and its middle kept free.
function Plan.floor(plan: Plan, id: number): Floor.Floor
	local room = plan.rooms[id]
	local r = room.rect
	local floor = Floor.new(r)
	local x, z = centre(r)
	table.insert(floor.open, { x0 = x - 2, z0 = z - 2, x1 = x + 2, z1 = z + 2 })
	table.insert(floor.points, { x = x, z = z })

	local half = plan.settings.doorWidth / 2 + 0.5
	for _, side in { "north", "south", "west", "east" } :: { Layout.Side } do
		local at = room.doors[side]
		if not at then
			continue
		end
		local rect: Floor.Rect
		if side == "north" then
			rect = { x0 = at - half, z0 = r.z0, x1 = at + half, z1 = r.z0 + DOOR_DEPTH }
		elseif side == "south" then
			rect = { x0 = at - half, z0 = r.z1 - DOOR_DEPTH, x1 = at + half, z1 = r.z1 }
		elseif side == "west" then
			rect = { x0 = r.x0, z0 = at - half, x1 = r.x0 + DOOR_DEPTH, z1 = at + half }
		else
			rect = { x0 = r.x1 - DOOR_DEPTH, z0 = at - half, x1 = r.x1, z1 = at + half }
		end
		table.insert(floor.open, rect)
		local px, pz = centre(rect)
		table.insert(floor.points, { x = px, z = pz })
	end

	if id == plan.exitRoom then
		local p = plan.exit.Position
		local _, turn = plan.exit:ToOrientation()
		local yaw = math.round(math.deg(turn)) % 360
		-- The exit was claimed when the plan was made, so it fits here again.
		Floor.claim(floor, { x = p.X, z = p.Z, yaw = yaw }, EXIT_WIDTH, EXIT_DEPTH)
	end
	return floor
end

-- The CFrame of a floor spot; its front faces into the room.
function Plan.frame(spot: Floor.Spot): CFrame
	return CFrame.new(spot.x, 0, spot.z) * CFrame.Angles(0, math.rad(spot.yaw), 0)
end

function Plan.generate(options: Options.Options): Plan
	local settings = Options.fill(options)
	local random = Random.new(settings.seed)
	local layout = Layout.generate(random, settings)
	local shell = Shell.build(settings, layout)
	local rooms = layout.rooms

	local distance = Plan.distances(rooms, layout.corridors)
	local order = table.clone(rooms)
	local sx, sz = centre(rooms[1].rect)
	local function score(room: Layout.Room): number
		local x, z = centre(room.rect)
		return distance[room.id] * 10000 + math.abs(x - sx) + math.abs(z - sz)
	end
	table.sort(order, function(a: Layout.Room, b: Layout.Room)
		return if score(a) == score(b) then a.id < b.id else score(a) > score(b)
	end)

	local start = Vector3.new(sx, 0, sz)
	local plan: Plan = {
		settings = settings,
		rooms = rooms,
		corridors = layout.corridors,
		walls = shell.walls,
		floors = shell.floors,
		ceilings = shell.ceilings,
		doors = shell.doors,
		lights = shell.lights,
		start = CFrame.new(start),
		exit = CFrame.identity,
		exitRoom = 0,
		spots = {},
	}
	for _, door in shell.doors do
		if door.room == 1 then
			local to = Vector3.new(door.cframe.Position.X, 0, door.cframe.Position.Z)
			plan.start = CFrame.lookAt(start, to)
			break
		end
	end

	for _, room in order do
		local spot = Floor.against(Plan.floor(plan, room.id), random, EXIT_WIDTH, EXIT_DEPTH)
		if spot then
			-- Flat on the wall, not half a stud out.
			plan.exit, plan.exitRoom = Plan.frame(spot), room.id
			break
		end
	end
	assert(plan.exitRoom > 0, "level: no wall is free for the exit; use larger rooms")

	for _, room in rooms do
		local x, z = centre(room.rect)
		table.insert(plan.spots, Vector3.new(x, 0, z))
	end
	for _, corridor in layout.corridors do
		local x, z = centre(corridor.rect)
		table.insert(plan.spots, Vector3.new(x, 0, z))
	end
	return plan
end

return Plan
