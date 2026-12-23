--!strict

-- A crouch made by bending the avatar's own joints, after the walk animation.

local BENT: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.95, 0),
	Waist = CFrame.Angles(math.rad(-28), 0, 0),
	LeftHip = CFrame.Angles(math.rad(72), 0, 0),
	RightHip = CFrame.Angles(math.rad(72), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-118), 0, 0),
	RightKnee = CFrame.Angles(math.rad(-118), 0, 0),
	LeftAnkle = CFrame.Angles(math.rad(42), 0, 0),
	RightAnkle = CFrame.Angles(math.rad(42), 0, 0),
}

local Pose = {}

local bent: { [Model]: boolean } = {}

function Pose.apply(character: Model, crouching: boolean)
	if not crouching and not bent[character] then
		return
	end
	bent[character] = if crouching then true else nil
	for _, joint in character:GetDescendants() do
		local pose = BENT[joint.Name]
		if not pose then
			continue
		end
		local transform = if crouching then pose else CFrame.identity
		-- both kinds of joint have a Transform
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			(joint :: Motor6D).Transform = transform
		end
	end
end

function Pose.forget(character: Model)
	bent[character] = nil
end

return Pose
