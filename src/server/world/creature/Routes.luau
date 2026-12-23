--!strict

-- The two ready ways to find a way. A game may pass any function of this shape.

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Graph = require(ReplicatedStorage.Shared.world.creature.Graph)
local Eyes = require(script.Parent.Eyes)

-- Floor places to walk through, or nil when there is no way. It may yield.
export type Route = (from: Vector3, to: Vector3) -> { Vector3 }?

local Routes = {}

-- Roblox's own pathfinding over whatever is in the world.
function Routes.pathfinding(agent: { radius: number?, height: number? }?): Route
	local parameters = {
		AgentRadius = (agent and agent.radius) or 2,
		AgentHeight = (agent and agent.height) or 6,
		AgentCanJump = false,
		WaypointSpacing = math.huge,
	}
	return function(from: Vector3, to: Vector3): { Vector3 }?
		if (to - from).Magnitude < 1 then
			return {} -- already there, which Roblox calls no path
		end
		local path = PathfindingService:CreatePath(parameters)
		local ok = pcall(path.ComputeAsync, path, from, to)
		if not ok or path.Status ~= Enum.PathStatus.Success then
			return nil
		end
		local route: { Vector3 } = {}
		for index, waypoint in path:GetWaypoints() do
			if index > 1 then
				table.insert(route, waypoint.Position)
			end
		end
		return route
	end
end

-- Points on the floor that the level provides, such as room middles and both sides of
-- every door. They join wherever a body of `radius` can walk straight, unless `joins`
-- lists the pairs. Make a new one after the level changes.
function Routes.graph(points: { Vector3 }, joins: { { number } }?, radius: number?): Route
	local thick = radius or 1.5
	local function clear(from: Vector3, to: Vector3): boolean
		-- at knee height, and wide enough for the body to pass
		local start = Vector3.new(from.X, from.Y + thick + 0.5, from.Z)
		local offset = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		return offset.Magnitude < 0.1 or workspace:Spherecast(start, thick, offset, Eyes.params()) == nil
	end
	local links: Graph.Links? = nil
	return function(from: Vector3, to: Vector3): { Vector3 }?
		-- joined on first use, when the level is surely built
		local joined = links or Graph.link(points, clear, joins)
		links = joined
		return Graph.route(points, joined, from, to, clear)
	end
end

return Routes
