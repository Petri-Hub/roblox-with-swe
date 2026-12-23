--!strict

-- Draws every example walker (tag "CreatureWalker"): smooth between the server's
-- places, planting its feet, with eyes and sounds that follow its State.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Look = require(script.Look)

local walkers: { [Instance]: Look.Walker } = {}

local function add(model: Instance)
	task.spawn(function()
		if model:IsA("Model") then
			local walker = Look.new(model)
			if model:IsDescendantOf(workspace) then
				walkers[model] = walker
			end
		end
	end)
end

CollectionService:GetInstanceAddedSignal("CreatureWalker"):Connect(add)
CollectionService:GetInstanceRemovedSignal("CreatureWalker"):Connect(function(model)
	walkers[model] = nil
end)
for _, model in CollectionService:GetTagged("CreatureWalker") do
	add(model)
end

RunService.PreRender:Connect(function(dt)
	for _, walker in walkers do
		Look.step(walker, dt)
	end
end)

return {}
