--!strict

-- One creature, frame by frame: sense, think, walk, pose and catch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Brain = require(ReplicatedStorage.Shared.world.creature.Brain)
local Config = require(ReplicatedStorage.Shared.world.creature.Config)
local States = require(ReplicatedStorage.Shared.world.creature.States)
local Walk = require(ReplicatedStorage.Shared.world.creature.Walk)
local Eyes = require(script.Parent.Eyes)
local Routes = require(script.Parent.Routes)
local Walker = require(script.Parent.Walker)

export type Options = {
	body: Walker.Body,
	patrol: { Vector3 }, -- floor places it walks in turn; it starts at the first
	route: Routes.Route?, -- how it finds a way; `routes.pathfinding()` when absent
	around: ((center: Vector3) -> { Vector3 })?, -- where to search around a place
	speeds: { [string]: number }?, -- by state name
	states: { [string]: Brain.State }?, -- added, or replacing Patrol, Investigate, Chase, Search
	settings: Config.Options?, -- senses, noises, catch reach, grace and times
	canSense: ((player: Player) -> boolean)?,
	onCatch: ((player: Player) -> ())?, -- the player dies when absent
	parent: Instance?,
}

export type Creature = {
	model: Model,
	state: () -> string,
	enter: (state: string) -> (), -- force a state, such as a game's "Stunned"
	onState: (callback: (state: string, previous: string) -> ()) -> (),
	position: () -> Vector3, -- on the floor
	moveTo: (floor: CFrame) -> (), -- put it somewhere, looking the way the CFrame looks
	destroy: () -> (),
}

export type Unit = {
	creature: Creature,
	model: Model,
	options: Options,
	settings: Config.Settings,
	brain: Brain.Brain,
	walker: Walk.Walker,
	route: Routes.Route,
	routedTo: Vector3?,
	planning: boolean,
	plannedAt: number,
	heard: { Brain.Noise },
	holdUntil: number?,
	shown: string,
	listeners: { (state: string, previous: string) -> () },
	drawn: CFrame, -- the pivot it was last posed at
	lift: number, -- of that pivot above the floor
}

local Unit = {}

local function around(center: Vector3): { Vector3 }
	local points: { Vector3 } = {}
	local turn = math.random() * math.pi * 2
	for index = 0, 3 do
		local angle = turn + index * math.pi / 2
		table.insert(points, center + Vector3.new(math.cos(angle) * 12, 0, math.sin(angle) * 12))
	end
	return points
end

local function report(unit: Unit)
	local state, previous = unit.brain.state, unit.shown
	if state == previous then
		return
	end
	unit.shown = state
	unit.model:SetAttribute("State", state)
	for _, callback in unit.listeners do
		task.spawn(callback, state, previous)
	end
end

local function draw(unit: Unit, moved: number, dt: number)
	local walker = unit.walker
	local floor = CFrame.new(walker.position) * CFrame.Angles(0, walker.heading, 0)
	local pose = unit.options.body.pose
	if pose then
		pose(floor, unit.brain.state, moved, dt)
	else
		local box, size = unit.model:GetBoundingBox()
		local lift = unit.model:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
		unit.model:PivotTo(floor * CFrame.new(0, lift, 0))
	end
	unit.drawn = unit.model:GetPivot()
	unit.lift = unit.drawn.Position.Y - walker.position.Y
end

local function place(unit: Unit, floor: CFrame)
	local look = floor.LookVector
	unit.walker.position = floor.Position
	unit.walker.heading = Walk.heading(look)
	table.clear(unit.walker.route)
	unit.routedTo = nil
end

function Unit.new(options: Options): Unit
	local settings = Config.settings(options.settings)
	local brain = Brain.new({
		settings = settings,
		states = States.with(options.states),
		patrol = options.patrol,
		around = options.around or around,
		now = os.clock(),
	})
	local unit: Unit
	local model = options.body.model
	unit = {
		model = model,
		options = options,
		settings = settings,
		brain = brain,
		walker = { position = options.patrol[1], heading = 0, route = {} },
		route = options.route or Routes.pathfinding(),
		routedTo = nil :: Vector3?,
		planning = false,
		plannedAt = 0,
		heard = {},
		holdUntil = nil :: number?,
		shown = brain.state,
		listeners = {},
		drawn = CFrame.identity,
		lift = 0,
		creature = {
			model = model,
			state = function()
				return brain.state
			end,
			enter = function(state: string)
				Brain.enter(brain, state)
				report(unit)
			end,
			onState = function(callback)
				table.insert(unit.listeners, callback)
			end,
			position = function()
				return unit.walker.position
			end,
			moveTo = function(floor: CFrame)
				place(unit, floor)
				brain.mind.goal = floor.Position
				draw(unit, 0, 0)
			end,
			destroy = function() end,
		},
	}
	model:SetAttribute("State", brain.state)
	model:SetAttribute("Target", 0)
	Eyes.addBody(model, true)
	draw(unit, 0, 0)
	model.Parent = options.parent or workspace
	return unit
end

local function plan(unit: Unit, goal: Vector3)
	unit.planning = true
	unit.plannedAt = os.clock()
	task.spawn(function()
		local from = unit.walker.position
		local ok, found = pcall(unit.route, from, goal)
		if not ok then
			warn(`[creature] the route function failed: {found}`)
		end
		if (unit.walker.position - from).Magnitude > 8 then
			unit.planning = false -- it was moved while the route was being found
			return
		end
		unit.walker.route = if ok and found then table.clone(found) else {}
		unit.routedTo = goal
		unit.planning = false
	end)
end

local function catch(unit: Unit)
	local state = unit.brain.states[unit.brain.state]
	if state.harmless then
		return
	end
	local settings = unit.settings
	local at = unit.walker.position
	for _, prey in Eyes.prey(unit.options.canSense) do
		local offset = prey.root.Position - at
		local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
		local close = distance <= settings.touch or (unit.brain.state == "Chase" and distance <= settings.reach)
		if close and math.abs(offset.Y) < 8 and not Eyes.blocked(at + Vector3.new(0, 3, 0), prey.root.Position) then
			unit.holdUntil = os.clock() + settings.catchPause
			unit.walker.heading = Walk.heading(offset)
			local safe = workspace:GetServerTimeNow() + settings.catchPause + 5
			prey.player:SetAttribute("CreatureSafeUntil", safe)
			local onCatch = unit.options.onCatch
			if onCatch then
				task.spawn(onCatch, prey.player)
			else
				local humanoid = prey.character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.Health = 0
				end
			end
			return
		end
	end
end

function Unit.step(unit: Unit, dt: number)
	local brain, walker, settings = unit.brain, unit.walker, unit.settings
	local now = os.clock()
	if unit.holdUntil then
		if now < unit.holdUntil then
			table.clear(unit.heard)
			return
		end
		unit.holdUntil = nil
		Brain.reset(brain)
	end
	-- something else moved the model: go on from there, looking the way it was put
	local pivot = unit.model:GetPivot()
	if (pivot.Position - unit.drawn.Position).Magnitude > 0.5 or pivot.LookVector:Dot(unit.drawn.LookVector) < 0.99 then
		place(unit, CFrame.lookAlong(pivot.Position - Vector3.new(0, unit.lift, 0), pivot.LookVector))
	end
	local routed = unit.routedTo
	local eye = walker.position + Vector3.new(0, settings.eyeHeight, 0)
	Brain.step(brain, {
		now = now,
		dt = dt,
		visible = Eyes.look(settings.sight, eye, Walk.facing(walker), unit.options.canSense),
		heard = unit.heard,
		arrived = routed ~= nil and (routed - brain.mind.goal).Magnitude <= 2 and #walker.route == 0,
	})
	table.clear(unit.heard)

	local goal = brain.mind.goal
	local stale = not unit.routedTo or (unit.routedTo - goal).Magnitude > 2
	-- the level may change under it, so a long walk is planned again now and then
	if not unit.planning and (stale or (#walker.route > 0 and now - unit.plannedAt > 1.5)) then
		plan(unit, goal)
	end
	local speeds = unit.options.speeds
	local speed = (speeds and speeds[brain.state]) or brain.states[brain.state].speed
	local moved = Walk.step(walker, speed, settings.turnRate, dt)
	if moved == 0 and #walker.route == 0 and brain.state ~= "Chase" and speed > 0 then
		walker.heading += math.cos(now * 2.2) * 2.2 * dt -- looks left and right
	end
	draw(unit, moved, dt)
	report(unit)
	unit.model:SetAttribute("Target", if brain.state == "Chase" then brain.target or 0 else 0)
	catch(unit)
end

return Unit
