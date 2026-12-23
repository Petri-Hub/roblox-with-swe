--!strict

-- The example body: a hunched mechanical walker with two eyes that show what it is
-- doing. The server moves only its root; `client/world/creature` draws it walking, so
-- it stays smooth on every screen.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anatomy = require(ReplicatedStorage.Shared.world.creature.Anatomy)

export type Body = {
	model: Model,
	-- called every frame with the place on the floor, facing where it goes
	pose: ((floor: CFrame, state: string, moved: number, dt: number) -> ())?,
}

local TONES: { [string]: Color3 } = {
	dark = Color3.fromRGB(34, 31, 32),
	rust = Color3.fromRGB(92, 48, 32),
	bone = Color3.fromRGB(178, 170, 150),
	eye = Color3.fromRGB(150, 205, 255),
}

local function part(model: Model, name: string, size: Vector3, frame: CFrame): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.Size = size
	made.CFrame = frame
	made.Material = Enum.Material.Metal
	made.Parent = model
	return made
end

return function(): Body
	local model = Instance.new("Model")
	model.Name = "Walker"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = part(model, "Root", Vector3.one, CFrame.identity)
	root.Transparency = 1
	model.PrimaryPart = root

	local at = Anatomy.pose({ phase = 0, stride = 0, time = 0, chase = 0 })
	for _, piece in Anatomy.pieces do
		local made = part(model, piece.name, piece.size, at[piece.name])
		made.Color = TONES[piece.tone]
		if piece.tone == "eye" then
			made.Material = Enum.Material.Neon
			local glow = Instance.new("PointLight")
			glow.Range = 9
			glow.Brightness = 2
			glow.Color = made.Color
			glow.Parent = made
		end
	end
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 80
	beam.Range = 40
	beam.Brightness = 3
	beam.Color = TONES.eye
	beam.Shadows = true
	beam.Parent = model:FindFirstChild("Head")
	CollectionService:AddTag(model, "CreatureWalker")

	return {
		model = model,
		pose = function(floor: CFrame)
			root.CFrame = floor
		end,
	}
end
