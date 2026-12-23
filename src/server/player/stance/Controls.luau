--!strict

-- Tells clients how the sprint and crouch buttons look.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Look = require(ReplicatedStorage.Shared.core.ui.ButtonLook)

local Controls = {}

local function publish(folder: Folder, name: string, look: Look.ButtonLook)
	local made = Instance.new("Configuration")
	made.Name = name
	Look.write(made, look)
	made.Parent = folder
end

-- Returns the key that sprints.
function Controls.publish(sprint: Look.ButtonLook?, crouch: Look.ButtonLook?): Enum.KeyCode?
	local run = Look.merge({
		label = "Sprint",
		icon = "footprints",
		key = Enum.KeyCode.LeftShift,
		pad = Enum.KeyCode.ButtonL3,
		at = Vector2.new(70, 190),
	}, sprint)
	local low = Look.merge({
		label = "Crouch",
		icon = "chevrons-down",
		key = Enum.KeyCode.C,
		pad = Enum.KeyCode.ButtonB,
		at = Vector2.new(160, 110),
	}, crouch)
	local folder = Instance.new("Folder")
	folder.Name = "StanceControls"
	publish(folder, "Sprint", run)
	publish(folder, "Crouch", low)
	folder.Parent = ReplicatedStorage
	return run.key
end

return Controls
