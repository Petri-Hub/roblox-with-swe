--!strict

-- Moves a place on the floor along a route, turning as it goes.

export type Walker = {
	position: Vector3, -- on the floor
	heading: number, -- radians; 0 looks along -Z
	route: { Vector3 },
}

local Walk = {}

function Walk.facing(walker: Walker): Vector3
	return Vector3.new(-math.sin(walker.heading), 0, -math.cos(walker.heading))
end

-- The heading that looks along `offset`.
function Walk.heading(offset: Vector3): number
	return math.atan2(-offset.X, -offset.Z)
end

local function turn(walker: Walker, wanted: number, most: number): number
	local gap = (wanted - walker.heading + math.pi) % (2 * math.pi) - math.pi
	local step = math.clamp(gap, -most, most)
	walker.heading += step
	return math.abs(gap - step)
end

-- Returns how far it moved.
function Walk.step(walker: Walker, speed: number, turnRate: number, dt: number): number
	local budget = speed * dt
	local moved = 0
	while budget > 0 and #walker.route > 0 do
		local offset = walker.route[1] - walker.position
		local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
		if distance < 0.05 then
			table.remove(walker.route, 1)
			continue
		end
		if turn(walker, Walk.heading(offset), turnRate * dt) > math.rad(80) then
			break -- turns on the spot before setting off backwards
		end
		local step = math.min(budget, distance)
		walker.position += offset * (step / distance)
		budget -= step
		moved += step
		if step >= distance then
			table.remove(walker.route, 1)
		end
	end
	return moved
end

return Walk
