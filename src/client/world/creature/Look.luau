--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anatomy = require(ReplicatedStorage.Shared.world.creature.Anatomy)

export type Walker = {
	model: Model,
	root: BasePart,
	parts: { [string]: BasePart },
	shown: CFrame, -- where it is drawn, a little behind the server's place
	phase: number,
	stride: number,
	chase: number,
	state: string,
	step: Sound,
	cry: Sound,
}

local COLORS: { [string]: Color3 } = {
	Patrol = Color3.fromRGB(150, 205, 255),
	Investigate = Color3.fromRGB(255, 190, 50),
	Chase = Color3.fromRGB(255, 25, 15),
	Search = Color3.fromRGB(255, 105, 25),
}

local Look = {}

local function sound(parent: Instance, id: number, volume: number, speed: number): Sound
	local made = Instance.new("Sound")
	made.SoundId = `rbxassetid://{id}`
	made.Volume = volume
	made.PlaybackSpeed = speed
	made.RollOffMode = Enum.RollOffMode.InverseTapered
	made.RollOffMinDistance = 10
	made.RollOffMaxDistance = 110
	made.Parent = parent
	return made
end

function Look.new(model: Model): Walker
	local root = model:WaitForChild("Root") :: BasePart
	local parts: { [string]: BasePart } = {}
	for _, piece in Anatomy.pieces do
		parts[piece.name] = model:WaitForChild(piece.name) :: BasePart
	end
	return {
		model = model,
		root = root,
		parts = parts,
		shown = root.CFrame,
		phase = 0,
		stride = 0,
		chase = 0,
		state = "",
		step = sound(root, 9125818616, 1.6, 0.75),
		cry = sound(root, 9125685549, 2, 0.8),
	}
end

local function paint(walker: Walker, state: string)
	local color = COLORS[state] or COLORS.Patrol
	for _, made in walker.parts do
		if made.Material == Enum.Material.Neon then
			made.Color = color
		end
	end
	for _, light in walker.model:GetDescendants() do
		if light:IsA("Light") then
			light.Color = color
		end
	end
	if state == "Chase" then
		walker.cry:Play()
	end
end

local function ease(from: number, to: number, rate: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-rate * dt))
end

function Look.step(walker: Walker, dt: number)
	local target = walker.root.CFrame
	local before = walker.shown.Position
	if (target.Position - before).Magnitude > 8 then
		walker.shown = target -- it was moved, not walking
		before = target.Position
	else
		walker.shown = walker.shown:Lerp(target, 1 - math.exp(-16 * dt))
	end
	local moved = ((walker.shown.Position - before) * Vector3.new(1, 0, 1)).Magnitude
	walker.stride = ease(walker.stride, if moved > dt * 1.5 then 1 else 0, 7, dt)
	local half = math.floor(walker.phase * 2)
	walker.phase += moved / (2 * Anatomy.STEP)
	if math.floor(walker.phase * 2) ~= half then
		walker.step:Play()
	end
	local state = (walker.model:GetAttribute("State") :: string?) or "Patrol"
	if state ~= walker.state then
		walker.state = state
		paint(walker, state)
	end
	walker.chase = ease(walker.chase, if state == "Chase" then 1 else 0, 5, dt)
	local at = Anatomy.pose({
		phase = walker.phase,
		stride = walker.stride,
		time = os.clock(),
		chase = walker.chase,
	})
	for name, made in walker.parts do
		made.CFrame = walker.shown * at[name]
	end
end

return Look
