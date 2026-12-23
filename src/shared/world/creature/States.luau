--!strict

-- The four built-in states: Patrol, Investigate, Chase and Search.

local Brain = require(script.Parent.Brain)

type Mind = Brain.Mind

local States = {}

-- What any calm state does first: chase what it noticed, or turn to a noise. A quieter
-- noise does not pull it away from a louder one it heard less than 3 seconds ago.
function States.react(mind: Mind): string?
	if mind.seen then
		return "Chase"
	end
	local noise = mind.heard
	if noise and (noise.reach >= mind.heardReach or mind.now - mind.heardAt > 3) then
		mind.heardReach = noise.reach
		mind.heardAt = mind.now
		mind.lastKnown = noise.position
		return "Investigate"
	end
	return nil
end

-- True once it has stood at its goal for `seconds`.
local function waited(mind: Mind, seconds: number): boolean
	if not mind.arrived then
		return false
	end
	local untilTime = mind.waitUntil or (mind.now + seconds)
	mind.waitUntil = untilTime
	return mind.now >= untilTime
end

local function patrol(mind: Mind): string?
	local following = States.react(mind)
	if not following and waited(mind, mind.settings.pauseSeconds) then
		mind.patrolAt = mind.patrolAt % #mind.patrol + 1
		mind.goal = mind.patrol[mind.patrolAt]
		mind.waitUntil = nil
	end
	return following
end

local function investigate(mind: Mind): string?
	local following = States.react(mind)
	if following == "Investigate" then
		if (mind.goal - mind.lastKnown).Magnitude > 2 then
			mind.goal = mind.lastKnown
			mind.waitUntil = nil
		end
		return nil
	end
	if following then
		return following
	end
	return if waited(mind, mind.settings.lingerSeconds) then "Patrol" else nil
end

local function chase(mind: Mind): string?
	if mind.seen then
		mind.goal = mind.seen.position
		mind.lastSeen = mind.now
		return nil
	end
	if mind.now - mind.lastSeen <= mind.settings.loseAfter then
		return nil
	end
	if mind.heard then
		mind.goal = mind.heard.position
		mind.lastKnown = mind.heard.position
		return nil
	end
	return if mind.arrived then "Search" else nil
end

local function search(mind: Mind): string?
	local following = States.react(mind)
	if following then
		return following
	end
	if mind.now - mind.since >= mind.settings.searchSeconds then
		return "Patrol"
	end
	if waited(mind, 1.3) then
		local point = table.remove(mind.points, 1)
		if not point then
			return "Patrol"
		end
		mind.goal = point
		mind.waitUntil = nil
	end
	return nil
end

-- A fresh table of the built-in states, with a game's own added or replacing them.
function States.with(custom: { [string]: Brain.State }?): { [string]: Brain.State }
	local states: { [string]: Brain.State } = {
		Patrol = {
			speed = 7,
			enter = function(mind: Mind)
				mind.goal = mind.patrol[mind.patrolAt]
				mind.heardReach = 0
			end,
			think = patrol,
		},
		Investigate = {
			speed = 10,
			enter = function(mind: Mind)
				mind.goal = mind.lastKnown
			end,
			think = investigate,
		},
		Chase = {
			speed = 15.5,
			enter = function(mind: Mind)
				mind.goal = mind.lastKnown
				mind.lastSeen = mind.now
			end,
			think = chase,
		},
		Search = {
			speed = 9,
			enter = function(mind: Mind)
				mind.points = table.clone(mind.around(mind.lastKnown))
				mind.goal = table.remove(mind.points, 1) or mind.lastKnown
				mind.heardReach = 0
			end,
			think = search,
		},
	}
	for name, state in custom or {} do
		states[name] = state
	end
	return states
end

return States
