--!strict

-- Draws everything tagged Openable moving. The server only sets the model attribute
-- Open and describes each moving part with attributes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Motion = require(ReplicatedStorage.Shared.world.interact.Motion)

type Moving = { part: BasePart, closed: CFrame, motion: Motion.Motion }
type State = { parts: { [BasePart]: Moving }, progress: number, goal: number, speed: number }

local states: { [Instance]: { state: State, connections: { RBXScriptConnection } } } = {}
local active: { [State]: boolean } = {}

local function read(part: BasePart): Moving?
	local closed = part:GetAttribute("Closed")
	if typeof(closed) ~= "CFrame" then
		return nil
	end
	local motion: Motion.Motion = {
		slide = part:GetAttribute("Slide") :: Vector3?,
		at = part:GetAttribute("HingeAt") :: Vector3?,
		axis = part:GetAttribute("HingeAxis") :: Vector3?,
		angle = part:GetAttribute("HingeAngle") :: number?,
	}
	return { part = part, closed = closed, motion = motion }
end

local function pose(state: State, moving: Moving)
	local eased = 1 - (1 - state.progress) ^ 2
	moving.part.CFrame = Motion.pose(moving.closed, moving.motion, eased)
end

local function watch(model: Instance)
	local seconds = model:GetAttribute("Seconds")
	local open = model:GetAttribute("Open") == true
	-- A player who joins late sees what is already open, without the animation.
	local state: State = {
		parts = {},
		progress = if open then 1 else 0,
		goal = if open then 1 else 0,
		speed = 1 / math.max(if type(seconds) == "number" then seconds else 0.4, 0.05),
	}

	local function adopt(item: Instance)
		if item:IsA("BasePart") then
			local moving = read(item)
			if moving then
				state.parts[item] = moving
				pose(state, moving)
			end
		end
	end
	for _, item in model:GetDescendants() do
		adopt(item)
	end

	states[model] = {
		state = state,
		connections = {
			model.DescendantAdded:Connect(adopt),
			model.DescendantRemoving:Connect(function(item)
				state.parts[item :: BasePart] = nil
			end),
			model:GetAttributeChangedSignal("Open"):Connect(function()
				state.goal = if model:GetAttribute("Open") == true then 1 else 0
				active[state] = true
			end),
		},
	}
end

local function forget(model: Instance)
	local entry = states[model]
	if not entry then
		return
	end
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	active[entry.state] = nil
	states[model] = nil
end

RunService.PreRender:Connect(function(delta)
	for state in active do
		local step = math.clamp(state.goal - state.progress, -delta * state.speed, delta * state.speed)
		state.progress += step
		for _, moving in state.parts do
			pose(state, moving)
		end
		if state.progress == state.goal then
			active[state] = nil
		end
	end
end)

CollectionService:GetInstanceAddedSignal("Openable"):Connect(watch)
CollectionService:GetInstanceRemovedSignal("Openable"):Connect(forget)
for _, model in CollectionService:GetTagged("Openable") do
	watch(model)
end

return {}
