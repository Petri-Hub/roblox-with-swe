--!strict

-- Public surface: plan a level and build it with the game's own drawing functions.
-- See docs/world.md.
--
--   local plan = Level.plan({ seed = 7, rooms = 6 })
--   local built = Level.build(plan, Level.plain({}))
--   character:PivotTo(built.start + Vector3.new(0, 3, 0))

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Floor = require(ReplicatedStorage.Shared.world.level.Floor)
local Options = require(ReplicatedStorage.Shared.world.level.Options)
local Plan = require(ReplicatedStorage.Shared.world.level.Plan)
local Plain = require(script.Plain)

local Types = require(script.Style)

export type Slab = Types.Slab
export type Door = Types.Door
export type Light = Types.Light
export type Room = Types.Room
export type Style = Types.Style

export type Built = {
	folder: Folder,
	start: CFrame, -- on the floor
	exit: CFrame, -- on a wall of the farthest room, facing into it
	spots: { Vector3 }, -- floor points that can be walked to
}

local Level = {}

Level.plan = Plan.generate
Level.plain = Plain.style

local BUDGET = 0.008 -- seconds of building per frame

local function folder(name: string, parent: Instance?): Folder
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made
end

local function roomData(plan: Plan.Plan, id: number, origin: CFrame): Room
	local data = plan.rooms[id]
	local r = data.rect
	local random = Random.new((plan.settings.seed % 1000000) * 1000 + id)
	local floor = Plan.floor(plan, id)
	local function world(spot: Floor.Spot?): CFrame?
		return if spot then origin * Plan.frame(spot) else nil
	end
	return {
		id = id,
		theme = data.theme,
		cframe = origin * CFrame.new((r.x0 + r.x1) / 2, 0, (r.z0 + r.z1) / 2),
		width = r.x1 - r.x0,
		depth = r.z1 - r.z0,
		height = plan.settings.height,
		start = id == 1,
		exit = id == plan.exitRoom,
		random = random,
		against = function(width: number, depth: number)
			return world(Floor.against(floor, random, width, depth))
		end,
		middle = function(width: number, depth: number)
			return world(Floor.middle(floor, random, width, depth))
		end,
	}
end

-- Builds over several frames (it yields) and shows the level all at once.
-- `origin` is where the floor of room 1 goes; by default 1 stud above the ground.
function Level.build(plan: Plan.Plan, style: Style, options: { parent: Instance?, origin: CFrame? }?): Built
	local origin = options and options.origin or CFrame.new(0, 1, 0)
	local level = folder("Level")

	local started = os.clock()
	local function pause()
		if os.clock() - started > BUDGET then
			task.wait()
			started = os.clock()
		end
	end

	local function each<T>(name: string, list: { T }, draw: ((T, Instance) -> ())?)
		if not draw then
			return
		end
		local into = folder(name, level)
		for _, item in list do
			local placed = table.clone(item :: any)
			placed.cframe = origin * placed.cframe
			draw(placed :: any, into)
			pause()
		end
	end
	each("Walls", plan.walls, style.wall)
	each("Floors", plan.floors, style.floor)
	each("Ceilings", plan.ceilings, style.ceiling)
	each("Pillars", plan.pillars, style.pillar)
	each("Doors", plan.doors, style.door)
	each("Lights", plan.lights, style.light)

	local furnish = style.furnish
	if furnish then
		local into = folder("Furniture", level)
		for id in plan.rooms do
			furnish(roomData(plan, id, origin), into)
			pause()
		end
	end
	level.Parent = options and options.parent or workspace

	local spots = {}
	for _, spot in plan.spots do
		local world = origin:PointToWorldSpace(spot)
		table.insert(spots, world)
	end
	return { folder = level, start = origin * plan.start, exit = origin * plan.exit, spots = spots }
end

-- One style per theme name, for a plan with several themes.
function Level.byTheme(styles: { [string]: Style }): Style
	local function pick(name: string): any
		return function(item: any, parent: Instance)
			local style = assert(styles[item.theme], `level: no style for theme {item.theme}`)
			local draw = (style :: any)[name] :: ((any, Instance) -> ())?
			if draw then
				draw(item, parent)
			end
		end
	end
	return {
		wall = pick("wall"),
		floor = pick("floor"),
		ceiling = pick("ceiling"),
		pillar = pick("pillar"),
		door = pick("door"),
		light = pick("light"),
		furnish = pick("furnish"),
	}
end

-- Options is part of the surface, for typing a game's own settings.
export type Options = Options.Options

return Level
