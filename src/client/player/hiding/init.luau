--!strict

-- Inside a hiding spot: the view from in there, and the button that gets you out.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Look = require(ReplicatedStorage.Shared.core.ui.ButtonLook)
local UI = require(script.Parent.Parent.core.ui)

local player = Players.LocalPlayer

local function start()
	-- looked up here, so `make check` can tell which remote is fired
	local remote = ReplicatedStorage:WaitForChild("HidingRemote", math.huge) :: RemoteEvent
	local button: UI.ActionButton? = nil
	local inside = false
	local yaw = 0
	local restore = 70

	local function leave()
		remote:FireServer()
	end

	local function makeButton()
		local defaults: Look.ButtonLook = {
			label = "Get out",
			icon = "log-out",
			key = Enum.KeyCode.F,
			pad = Enum.KeyCode.ButtonY,
			at = Vector2.new(70, 190),
		}
		return UI.action({ name = "Leave", look = Look.merge(defaults, Look.read(remote)), onClick = leave })
	end

	remote.OnClientEvent:Connect(function(why: string)
		UI.toast({ text = why, good = false })
	end)

	UserInputService.InputChanged:Connect(function(input)
		local moved = input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		local character = player.Character
		if inside and moved and character then
			local limit = math.rad((character:GetAttribute("HideTurn") :: number?) or 40)
			yaw = math.clamp(yaw - input.Delta.X * 0.005, -limit, limit)
		end
	end)

	RunService:BindToRenderStep("Hiding", Enum.RenderPriority.Camera.Value + 1, function()
		local character = player.Character
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local view = character and character:GetAttribute("HideView")
		local hidden = character ~= nil and character:GetAttribute("Hidden") == true
		if hidden ~= inside then
			inside = hidden
			if not hidden then
				ProximityPromptService.Enabled = not UI.screenOpen()
			end
			yaw = 0
			if hidden then
				restore = camera.FieldOfView
				local shown = button or makeButton()
				button = shown
				shown.show(true)
			else
				if button then
					button.show(false)
				end
				camera.CameraType = Enum.CameraType.Custom
				camera.FieldOfView = restore
				if typeof(view) == "CFrame" then
					-- out in front, looking back: behind the player is the inside of the spot
					local at = character and character:GetPivot().Position or camera.CFrame.Position
					camera.CFrame = CFrame.lookAt(at + view.LookVector * 9 + Vector3.new(0, 4, 0), at)
				end
			end
		end
		if hidden then
			-- inside one spot, no other prompt is any use: it would only refuse. Every frame,
			-- because a screen that closes turns prompts back on.
			ProximityPromptService.Enabled = false
		end
		if hidden and character and typeof(view) == "CFrame" then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.FieldOfView = (character:GetAttribute("HideFieldOfView") :: number?) or 70
			camera.CFrame = view * CFrame.Angles(0, yaw, 0)
		end
	end)
end

task.spawn(start)

return {}
