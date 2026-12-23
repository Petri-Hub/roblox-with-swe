--!strict

-- What a creature can perceive. Distances are flat. Walls are the caller's job.

local Config = require(script.Parent.Config)

local Senses = {}

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

function Senses.inCone(sight: Config.Sight, eye: Vector3, facing: Vector3, target: Vector3, crouching: boolean): boolean
	local offset = flat(target - eye)
	local range = if crouching then sight.range * sight.crouch else sight.range
	if offset.Magnitude > range then
		return false
	end
	if offset.Magnitude < 0.1 then
		return true
	end
	return flat(facing).Unit:Dot(offset.Unit) >= math.cos(math.rad(sight.angle / 2))
end

-- How much of "noticed" (1) one second in view adds.
function Senses.noticeRate(sight: Config.Sight, distance: number): number
	local share = math.clamp(distance / sight.range, 0, 1)
	return 1 / math.max(0.01, sight.near + (sight.far - sight.near) * share)
end

-- Whether a noise that carries `reach` studs gets from `source` to `ear`.
function Senses.hears(ear: Vector3, source: Vector3, reach: number, walled: boolean, muffle: number): boolean
	return flat(source - ear).Magnitude <= if walled then reach * muffle else reach
end

return Senses
