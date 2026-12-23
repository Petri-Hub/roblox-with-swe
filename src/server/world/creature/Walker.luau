--!strict

-- The example body: a squat mechanical walker with one eye that shows what it is doing.

export type Body = {
	model: Model,
	-- called every frame with the place on the floor, facing where it goes
	pose: ((floor: CFrame, state: string, moved: number, dt: number) -> ())?,
}

local HULL = Color3.fromRGB(70, 66, 62)
local RUST = Color3.fromRGB(125, 76, 46)
local HIP = 3.2 -- the root's height above the floor

local COLORS: { [string]: Color3 } = {
	Patrol = Color3.fromRGB(150, 205, 255),
	Investigate = Color3.fromRGB(255, 190, 50),
	Chase = Color3.fromRGB(255, 35, 25),
	Search = Color3.fromRGB(255, 110, 30),
}

local function part(model: Model, name: string, size: Vector3, frame: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.Size = size
	made.CFrame = frame
	made.Color = color
	made.Material = Enum.Material.Metal
	made.Parent = model
	return made
end

return function(): Body
	local model = Instance.new("Model")
	model.Name = "Walker"
	-- built around the origin, facing -Z
	local root = part(model, "Root", Vector3.one, CFrame.identity, HULL)
	root.Transparency = 1
	model.PrimaryPart = root
	local offsets: { [BasePart]: CFrame } = {}
	local function fixed(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local made = part(model, name, size, at, color)
		offsets[made] = at
		return made
	end
	fixed("Hips", Vector3.new(2.4, 0.8, 1.6), CFrame.new(0, 0, 0), RUST)
	fixed("Chest", Vector3.new(3, 2, 2.2), CFrame.new(0, 1.4, 0), HULL)
	local head = fixed("Head", Vector3.new(1.8, 1.2, 1.6), CFrame.new(0, 3, -0.6), RUST)
	local eye = fixed("Eye", Vector3.new(1, 0.35, 0.15), CFrame.new(0, 3.1, -1.45), COLORS.Patrol)
	eye.Material = Enum.Material.Neon
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 90
	beam.Range = 46
	beam.Brightness = 3
	beam.Color = COLORS.Patrol
	beam.Parent = eye
	local glow = Instance.new("PointLight")
	glow.Range = 10
	glow.Color = COLORS.Patrol
	glow.Parent = head

	local legs: { { part: Part, side: number } } = {}
	for _, side in { -1, 1 } do
		local leg = part(model, "Leg", Vector3.new(0.7, HIP, 0.7), CFrame.new(side * 1.5, -HIP / 2, 0), HULL)
		local foot = part(model, "Foot", Vector3.new(1.2, 0.4, 1.8), CFrame.new(side * 1.5, 0.2 - HIP, -0.3), RUST)
		table.insert(legs, { part = leg, side = side })
		table.insert(legs, { part = foot, side = side })
	end

	local phase = 0
	local shown = ""
	local function pose(floor: CFrame, state: string, moved: number)
		phase += moved * 0.85
		local stride = if moved > 0 then 0.45 else 0
		local base = floor * CFrame.new(0, HIP + math.abs(math.sin(phase)) * stride * 0.5, 0)
		root.CFrame = base
		for made, offset in offsets do
			made.CFrame = base * offset
		end
		for _, leg in legs do
			local swing = CFrame.Angles(math.sin(phase) * stride * leg.side, 0, 0)
			local foot = leg.part.Name == "Foot"
			local rest = if foot then CFrame.new(0, 0.2 - HIP, -0.3) else CFrame.new(0, -HIP / 2, 0)
			leg.part.CFrame = base * CFrame.new(leg.side * 1.5, 0, 0) * swing * rest
		end
		if shown ~= state then
			shown = state
			local color = COLORS[state] or COLORS.Patrol
			eye.Color = color
			beam.Color = color
			glow.Color = color
		end
	end
	pose(CFrame.identity, "Patrol", 0)

	return { model = model, pose = pose }
end
