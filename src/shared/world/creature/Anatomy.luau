--!strict

-- The example walker's shape and gait: which pieces it has and where each one is, in
-- the space of its place on the floor (facing -Z). Pure, so the server can build it
-- and every client can move it smoothly.

export type Piece = { name: string, size: Vector3, tone: "dark" | "rust" | "bone" | "eye" }

export type Pose = {
	phase: number, -- of the walk: one whole step of both feet is 1
	stride: number, -- 0 standing, 1 walking
	time: number,
	chase: number, -- 0 calm, 1 hunting: it leans in and reaches out
}

local Anatomy = {}

Anatomy.STEP = 3.4 -- studs a planted foot travels under the body

local THIGH, SHIN, UPPER, FORE = 2.7, 2.9, 2.5, 2.7

-- Where a foot is, ahead (-Z) or behind, and how high. A planted foot goes back
-- exactly as fast as the body goes forward, so it never slides.
function Anatomy.foot(phase: number, stride: number): (number, number)
	local turn = phase % 1
	if turn < 0.5 then
		return (turn * 2 - 0.5) * Anatomy.STEP * stride, 0
	end
	local swung = turn * 2 - 1
	return (0.5 - swung) * Anatomy.STEP * stride, math.sin(swung * math.pi) * 1.3 * stride
end

-- The middle joint of a two-bone limb from `from` to `to`, bending toward `bend`.
function Anatomy.joint(from: Vector3, to: Vector3, first: number, second: number, bend: Vector3): Vector3
	local offset = to - from
	local reach = math.clamp(offset.Magnitude, math.abs(first - second) + 0.01, first + second - 0.01)
	local along = offset.Unit
	local near = (first * first - second * second + reach * reach) / (2 * reach)
	local side = bend - along * bend:Dot(along)
	return from + along * near + side.Unit * math.sqrt(math.max(0, first * first - near * near))
end

local function beam(from: Vector3, to: Vector3): CFrame
	return CFrame.lookAt((from + to) / 2, to)
end

local list: { Piece } = {}
local function piece(name: string, x: number, y: number, z: number, tone: "dark" | "rust" | "bone" | "eye")
	table.insert(list, { name = name, size = Vector3.new(x, y, z), tone = tone })
end

piece("Hips", 2, 0.9, 1.3, "rust")
piece("Spine", 0.7, 0.7, 2.6, "bone")
piece("Chest", 3.2, 1.9, 2.1, "dark")
piece("Neck", 0.5, 0.5, 1.7, "bone")
piece("Head", 1.7, 1.1, 1.8, "dark")
piece("Jaw", 1.3, 0.25, 1.3, "rust")
for index = 1, 3 do
	piece(`Spike{index}`, 0.22, 1.9 - index * 0.3, 0.22, "bone")
	piece(`Rib{index}`, 3.35, 0.16, 0.16, "bone")
end
for index = 1, 4 do
	piece(`Tooth{index}`, 0.14, 0.6, 0.14, "bone")
end
for _, side in { "L", "R" } do
	piece("Eye" .. side, 0.42, 0.24, 0.12, "eye")
	piece("Thigh" .. side, 0.65, 0.65, THIGH, "dark")
	piece("Shin" .. side, 0.45, 0.45, SHIN, "rust")
	piece("Foot" .. side, 1, 0.35, 2, "dark")
	piece("Upper" .. side, 0.5, 0.5, UPPER, "dark")
	piece("Fore" .. side, 0.38, 0.38, FORE, "rust")
	for index = 1, 3 do
		piece(`Claw{side}{index}`, 0.14, 0.14, 1.3, "bone")
	end
end

Anatomy.pieces = list

function Anatomy.pose(pose: Pose): { [string]: CFrame }
	local at: { [string]: CFrame } = {}
	local stride, chase, time = pose.stride, pose.chase, pose.time
	local bob = math.sin(pose.phase * 4 * math.pi) * 0.22 * stride + math.sin(time * 1.6) * 0.07
	local sway = math.sin(pose.phase * 2 * math.pi) * 0.25 * stride
	local hips = Vector3.new(sway, 4.3 + bob - chase * 0.4, 0.5)
	local chest = hips + Vector3.new(sway * 0.4, 1.9 - chase * 0.7, -1.2 - chase * 0.6)
	local head = chest
		+ Vector3.new(
			math.sin(time * 0.9) * 0.5 * (1 - chase) + math.noise(time * 17, 0.5) * 0.3 * chase,
			1.1 - chase * 0.5,
			-1.9
		)
	at.Hips = CFrame.new(hips)
	at.Spine = beam(hips, chest)
	at.Chest = CFrame.new(chest) * CFrame.Angles(math.rad(-28 - chase * 15), sway * 0.25, 0)
	at.Neck = beam(chest + Vector3.new(0, 0.5, -0.6), head)
	local gaze = CFrame.new(head)
		* CFrame.Angles(math.rad(-6), math.sin(time * 0.9) * 0.7 * (1 - chase), math.sin(time * 2.3) * 0.08)
	at.Head = gaze
	at.Jaw = gaze * CFrame.new(0, -0.75 - chase * 0.45, -0.3) * CFrame.Angles(math.rad(-chase * 25), 0, 0)
	for index = 1, 3 do
		at[`Spike{index}`] = at.Chest
			* CFrame.new(0, 1.5 - index * 0.15, -1 + index * 0.6)
			* CFrame.Angles(math.rad(35), 0, 0)
		at[`Rib{index}`] = at.Chest * CFrame.new(0, 0.55 - index * 0.45, -1.08)
	end
	for index = 1, 4 do
		at[`Tooth{index}`] = gaze * CFrame.new((index - 2.5) * 0.34, -0.7, -0.8)
	end
	for order, side in { "L", "R" } do
		local x = if order == 1 then -1 else 1
		at["Eye" .. side] = gaze * CFrame.new(x * 0.42, 0.1, -0.93) * CFrame.Angles(0, 0, x * math.rad(16))

		local step = pose.phase + (order - 1) / 2
		local z, lift = Anatomy.foot(step, stride)
		local hip = hips + Vector3.new(x * 1.05, -0.1, 0)
		local ankle = Vector3.new(x * 1.35, 0.55 + lift, z)
		local knee = Anatomy.joint(hip, ankle, THIGH, SHIN, Vector3.new(x * 0.2, 0, 1)) -- backward knees
		at["Thigh" .. side] = beam(hip, knee)
		at["Shin" .. side] = beam(knee, ankle)
		at["Foot" .. side] = CFrame.new(ankle + Vector3.new(0, -0.35, -0.55))

		local shoulder = chest + Vector3.new(x * 1.75, 0.5, -0.2)
		local swing = math.sin(step * 2 * math.pi) * 0.9 * stride
		local hang = Vector3.new(x * 2.3, 2 + math.sin(time * 1.3 + order) * 0.12, -0.9 + swing)
		local reach = shoulder + Vector3.new(x * 0.1, -0.4 + math.sin(time * 9 + order * 2) * 0.35, -4.3)
		local hand = hang:Lerp(reach, chase)
		local elbow = Anatomy.joint(shoulder, hand, UPPER, FORE, Vector3.new(x, -0.3, 1))
		at["Upper" .. side] = beam(shoulder, elbow)
		at["Fore" .. side] = beam(elbow, hand)
		local ahead = (hand - elbow).Unit
		for index = 1, 3 do
			local from = hand + Vector3.new((index - 2) * 0.24, 0, 0)
			local tip = from + ahead * 1.1 + Vector3.new((index - 2) * 0.2, -0.5, -0.3)
			at[`Claw{side}{index}`] = beam(from, tip)
		end
	end
	return at
end

return Anatomy
