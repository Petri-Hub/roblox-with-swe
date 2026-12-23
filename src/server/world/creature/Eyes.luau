--!strict

-- Who can be sensed right now, and what stands in the way.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Brain = require(ReplicatedStorage.Shared.world.creature.Brain)
local Config = require(ReplicatedStorage.Shared.world.creature.Config)
local Senses = require(ReplicatedStorage.Shared.world.creature.Senses)

export type Prey = { player: Player, character: Model, root: BasePart }

local Eyes = {}

local bodies: { [Model]: boolean } = {} -- creatures, which block nobody's view

function Eyes.addBody(model: Model, added: boolean)
	bodies[model] = if added then true else nil
end

-- Only what you would walk into counts. Characters and creatures never do.
function Eyes.params(): RaycastParams
	local ignore: { Instance } = {}
	for model in bodies do
		table.insert(ignore, model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return params
end

function Eyes.blocked(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, Eyes.params()) ~= nil
end

-- Living, not hidden, past their grace, and allowed by the game.
function Eyes.prey(canSense: ((player: Player) -> boolean)?): { Prey }
	local found: { Prey } = {}
	local now = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local safeUntil = (player:GetAttribute("CreatureSafeUntil") :: number?) or 0
		if
			character
			and root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
			and not character:GetAttribute("Hidden")
			and now >= safeUntil
			and (not canSense or canSense(player))
		then
			table.insert(found, { player = player, character = character, root = root })
		end
	end
	return found
end

function Eyes.look(
	sight: Config.Sight,
	eye: Vector3,
	facing: Vector3,
	canSense: ((player: Player) -> boolean)?
): { Brain.Sighting }
	local seen: { Brain.Sighting } = {}
	for _, prey in Eyes.prey(canSense) do
		local at = prey.root.Position
		local crouching = prey.character:GetAttribute("Crouching") == true
		if not Senses.inCone(sight, eye, facing, at, crouching) then
			continue
		end
		-- standing, the head can give you away over low cover
		local heights = if crouching then { -0.6 } else { 0, 1.7 }
		for _, height in heights do
			if not Eyes.blocked(eye, at + Vector3.new(0, height, 0)) then
				table.insert(seen, {
					id = prey.player.UserId,
					position = at,
					distance = ((at - eye) * Vector3.new(1, 0, 1)).Magnitude,
				})
				break
			end
		end
	end
	return seen
end

return Eyes
