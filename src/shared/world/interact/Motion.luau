-- How something that opens moves. Positions are in world space.

export type Motion = {
	slide: Vector3?, -- the offset when fully open
	at: Vector3?, -- a point on the hinge
	axis: Vector3?, -- the hinge's direction, straight up when left out
	angle: number?, -- degrees the hinge turns when fully open
}

local Motion = {}

-- Where a part is when it stands `amount` of the way open, from 0 to 1.
function Motion.pose(closed: CFrame, motion: Motion, amount: number): CFrame
	if motion.slide then
		return closed + motion.slide * amount
	end
	local at = motion.at or closed.Position
	local turn = CFrame.fromAxisAngle(motion.axis or Vector3.yAxis, math.rad(motion.angle or 0) * amount)
	return CFrame.new(at) * turn * CFrame.new(-at) * closed
end

return Motion
