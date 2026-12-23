--!strict

-- Routes over points a level provides. `clear` says whether a body can walk straight
-- from one place to another.

export type Clear = (from: Vector3, to: Vector3) -> boolean
export type Links = { [number]: { number } }

local Graph = {}

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Joins points both ways. Without `pairs`, every two points with a clear line.
function Graph.link(points: { Vector3 }, clear: Clear, joins: { { number } }?): Links
	local links: Links = {}
	for index = 1, #points do
		links[index] = {}
	end
	local function join(a: number, b: number)
		table.insert(links[a], b)
		table.insert(links[b], a)
	end
	if joins then
		for _, pair in joins do
			join(pair[1], pair[2])
		end
		return links
	end
	for a = 1, #points do
		for b = a + 1, #points do
			if clear(points[a], points[b]) then
				join(a, b)
			end
		end
	end
	return links
end

local function nearest(points: { Vector3 }, to: Vector3, clear: Clear?): number?
	local best: number? = nil
	local distance = math.huge
	for index, point in points do
		local away = flat(point, to)
		if away < distance and (not clear or clear(point, to)) then
			best, distance = index, away
		end
	end
	return best
end

-- Dijkstra. Levels have tens of points, so a plain scan is enough.
local function search(points: { Vector3 }, links: Links, start: number, goal: number): { number }?
	local cost: { [number]: number } = { [start] = 0 }
	local from: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	while true do
		local current: number? = nil
		for index, total in cost do
			if not done[index] and (not current or total < cost[current]) then
				current = index
			end
		end
		if not current then
			return nil
		end
		if current == goal then
			local path = { goal }
			while from[path[1]] do
				table.insert(path, 1, from[path[1]])
			end
			return path
		end
		done[current] = true
		for _, neighbor in links[current] do
			local total = cost[current] + flat(points[current], points[neighbor])
			if total < (cost[neighbor] or math.huge) then
				cost[neighbor] = total
				from[neighbor] = current
			end
		end
	end
end

-- Places to walk through, not counting `from`. The last is `to` itself when a body can
-- get there from the last point, else that point. Nil when the points don't connect.
function Graph.route(points: { Vector3 }, links: Links, from: Vector3, to: Vector3, clear: Clear): { Vector3 }?
	if clear(from, to) then
		return { Vector3.new(to.X, from.Y, to.Z) }
	end
	local start = nearest(points, from, clear) or nearest(points, from)
	local goal = nearest(points, to, clear) or nearest(points, to)
	if not start or not goal then
		return nil
	end
	local path = search(points, links, start, goal)
	if not path then
		return nil
	end
	local route: { Vector3 } = {}
	for _, index in path do
		table.insert(route, points[index])
	end
	-- don't walk back to a point when the one after it is already in reach
	while #route > 1 and clear(from, route[2]) do
		table.remove(route, 1)
	end
	local last = route[#route]
	local finish = Vector3.new(to.X, last.Y, to.Z)
	if clear(last, finish) then
		table.insert(route, finish)
	end
	return route
end

return Graph
