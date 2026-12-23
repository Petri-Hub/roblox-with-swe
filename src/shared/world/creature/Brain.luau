--!strict

-- A creature's state machine. It is told what it senses and answers with a state and
-- a goal to walk to. States are plain tables, so a game adds or replaces them.

local Config = require(script.Parent.Config)
local Senses = require(script.Parent.Senses)

export type Sighting = { id: number, position: Vector3, distance: number }
export type Noise = { position: Vector3, reach: number }

export type Mind = {
	settings: Config.Settings,
	now: number,
	since: number, -- when this state began
	arrived: boolean, -- it reached `goal`, or there is no way there
	goal: Vector3, -- where to walk; a state writes it
	seen: Sighting?, -- the player it has noticed, this step
	heard: Noise?, -- the loudest noise of this step
	lastSeen: number,
	lastKnown: Vector3, -- where it last saw or heard something
	heardReach: number,
	heardAt: number,
	patrol: { Vector3 },
	patrolAt: number,
	waitUntil: number?,
	points: { Vector3 }, -- places left to search
	around: (center: Vector3) -> { Vector3 },
	data: { [string]: number }, -- for a game's own states
}

export type State = {
	speed: number, -- studs per second
	harmless: boolean?, -- it catches nobody while in this state
	enter: ((mind: Mind) -> ())?,
	think: (mind: Mind) -> string?, -- the next state's name, or nil to stay
}

export type Perception = { now: number, dt: number, visible: { Sighting }, heard: { Noise }, arrived: boolean }

export type Brain = {
	state: string,
	states: { [string]: State },
	mind: Mind,
	awareness: { [number]: number }, -- how noticed each player is, 0 to 1
	target: number?,
}

export type Setup = {
	settings: Config.Settings,
	states: { [string]: State },
	patrol: { Vector3 },
	around: (center: Vector3) -> { Vector3 },
	now: number,
}

local Brain = {}

local function get(brain: Brain, name: string): State
	local state = brain.states[name]
	if not state then
		local known: { string } = {}
		for key in brain.states do
			table.insert(known, key)
		end
		table.sort(known)
		error(`no creature state "{name}"; there is {table.concat(known, ", ")}`)
	end
	return state
end

function Brain.enter(brain: Brain, name: string)
	local state = get(brain, name)
	local mind = brain.mind
	brain.state = name
	mind.since = mind.now
	mind.waitUntil = nil
	mind.arrived = false
	if state.enter then
		state.enter(mind)
	end
end

function Brain.new(setup: Setup): Brain
	assert(#setup.patrol > 0, "a creature needs at least one patrol point")
	local brain: Brain = {
		state = "Patrol",
		states = setup.states,
		awareness = {},
		target = nil,
		mind = {
			settings = setup.settings,
			now = setup.now,
			since = setup.now,
			arrived = false,
			goal = setup.patrol[1],
			seen = nil,
			heard = nil,
			lastSeen = -math.huge,
			lastKnown = setup.patrol[1],
			heardReach = 0,
			heardAt = -math.huge,
			patrol = setup.patrol,
			patrolAt = 1,
			waitUntil = nil,
			points = {},
			around = setup.around,
			data = {},
		},
	}
	Brain.enter(brain, "Patrol")
	return brain
end

-- Fills awareness and returns the player it has noticed: the nearest, and it does not
-- switch for a small difference.
local function notice(brain: Brain, perception: Perception): Sighting?
	local inView: { [number]: boolean } = {}
	local best: Sighting? = nil
	local bestScore = math.huge
	local hunting = brain.state == "Chase" or brain.state == "Search"
	for _, sighting in perception.visible do
		inView[sighting.id] = true
		local rate = Senses.noticeRate(brain.mind.settings.sight, sighting.distance)
		local level = math.min(1, (brain.awareness[sighting.id] or 0) + perception.dt * rate)
		-- while already hunting, a glimpse is enough
		level = if hunting then 1 else level
		brain.awareness[sighting.id] = level
		local score = sighting.distance - (if sighting.id == brain.target then 8 else 0)
		if level >= 1 and score < bestScore then
			best, bestScore = sighting, score
		end
	end
	for id, level in brain.awareness do
		if not inView[id] then
			local left = level - perception.dt * 0.8
			brain.awareness[id] = if left > 0 then left else nil
		end
	end
	return best
end

function Brain.step(brain: Brain, perception: Perception)
	local mind = brain.mind
	mind.now = perception.now
	mind.arrived = perception.arrived
	mind.seen = notice(brain, perception)
	if mind.seen then
		brain.target = mind.seen.id
		mind.lastKnown = mind.seen.position
	end
	mind.heard = nil
	for _, noise in perception.heard do
		if not mind.heard or noise.reach > mind.heard.reach then
			mind.heard = noise
		end
	end
	local following = get(brain, brain.state).think(mind)
	if following and following ~= brain.state then
		Brain.enter(brain, following)
	end
end

-- Forget everyone and go back to the round, from the next patrol point.
function Brain.reset(brain: Brain)
	table.clear(brain.awareness)
	brain.target = nil
	brain.mind.patrolAt = brain.mind.patrolAt % #brain.mind.patrol + 1
	Brain.enter(brain, "Patrol")
end

return Brain
