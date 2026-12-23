--!strict

-- Sprint and crouch controls, the stamina bar and how crouching looks. It does
-- nothing until the server calls `Stance.start`.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Controls = require(script.Controls)
local Pose = require(script.Pose)

local player = Players.LocalPlayer

local function pose(dt: number)
	for _, other in Players:GetPlayers() do
		if other.Character then
			Pose.apply(other.Character, other.Character:GetAttribute("Crouching") == true)
		end
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid then
		local low = if character:GetAttribute("Crouching") then -2 else 0
		local now = humanoid.CameraOffset.Y
		humanoid.CameraOffset = Vector3.new(0, now + (low - now) * math.min(1, dt * 10), 0)
	end
end

task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("StanceControls", math.huge) :: Folder
	Controls.start(folder)
	Players.PlayerRemoving:Connect(function(other)
		if other.Character then
			Pose.forget(other.Character)
		end
	end)
	RunService.PreSimulation:Connect(pose)
end)

return {}
