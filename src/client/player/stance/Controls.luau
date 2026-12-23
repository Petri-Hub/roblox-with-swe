--!strict

-- The two buttons and the stamina bar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Look = require(ReplicatedStorage.Shared.core.ui.ButtonLook)
local UI = require(script.Parent.Parent.Parent.core.ui)

local player = Players.LocalPlayer

local Controls = {}

function Controls.start(folder: Instance)
	-- looked up here, so `make check` can tell which remote is fired
	local remote = ReplicatedStorage:WaitForChild("StanceIntent", math.huge) :: RemoteEvent
	local sprint, crouch = false, false
	local sprintButton: UI.ActionButton, crouchButton: UI.ActionButton

	local function send()
		remote:FireServer(sprint, crouch)
		sprintButton.lit(sprint)
		crouchButton.lit(crouch)
	end
	local function setSprint(on: boolean)
		sprint = on
		if on then
			crouch = false
		end
		send()
	end
	local function toggleCrouch()
		crouch = not crouch
		if crouch then
			sprint = false
		end
		send()
	end

	-- the key is held to sprint; a tap on the button switches it
	sprintButton = UI.action({
		name = "Sprint",
		look = Look.read(folder:WaitForChild("Sprint")),
		onClick = function()
			setSprint(not sprint)
		end,
		onDown = function()
			setSprint(true)
		end,
		onUp = function()
			setSprint(false)
		end,
	})
	crouchButton =
		UI.action({ name = "Crouch", look = Look.read(folder:WaitForChild("Crouch")), onClick = toggleCrouch })

	local hud = UI.hud({ place = "bottom" })
	local bar = UI.bar({ parent = hud.body, label = "Stamina", icon = "stamina", value = 1 })

	local connections: { RBXScriptConnection } = {}
	local function follow(character: Model)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		sprint, crouch = false, false
		sprintButton.lit(false)
		crouchButton.lit(false)
		local function draw()
			local value = character:GetAttribute("Stamina")
			local max = character:GetAttribute("MaxStamina")
			local hidden = character:GetAttribute("Hidden") == true
			local canSprint = character:GetAttribute("CanSprint") == true
			sprintButton.show(canSprint and not hidden)
			crouchButton.show(character:GetAttribute("CanCrouch") == true and not hidden)
			if type(value) == "number" and type(max) == "number" then
				-- a full bar says nothing, so it shows only while there is something to watch
				hud.set({ visible = canSprint and not hidden and value < max })
				bar.set({
					value = value / max,
					text = if character:GetAttribute("Exhausted") then "Out of breath" else false,
				})
			else
				hud.set({ visible = false })
			end
		end
		table.insert(connections, character.AttributeChanged:Connect(draw))
		draw()
	end

	player.CharacterAdded:Connect(follow)
	if player.Character then
		follow(player.Character)
	end
end

return Controls
