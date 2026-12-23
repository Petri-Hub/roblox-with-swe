--!strict

-- Every part of core/ui on one bench, to look at and to test. It starts only when
-- workspace has the attribute UIGallery, so a normal game never sees it.
-- `make playtest PLAY=ui-gallery` turns it on.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local UI = require(script.Parent.ui)
local Stations = require(script.Stations)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

local player = Players.LocalPlayer

local function block(name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = material
	part.Parent = Workspace
	return part
end

local function room(): Part
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromRGB(48, 44, 40)
	Lighting.OutdoorAmbient = Color3.fromRGB(30, 30, 36)
	local wood = Color3.fromRGB(92, 68, 48)
	block("UIGalleryWall", Vector3.new(20, 12, 1), Vector3.new(0, 6, -15), wood, Enum.Material.WoodPlanks)
	local lamp = block(
		"UIGalleryLamp",
		Vector3.new(2, 0.2, 0.4),
		Vector3.new(0, 8.6, -14.4),
		Color3.fromRGB(255, 206, 140),
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Color = lamp.Color
	light.Range = 24
	light.Brightness = 1
	light.Parent = lamp
	local bench = block(
		"UIGalleryBench",
		Vector3.new(8, 4.5, 0.2),
		Vector3.new(0, 4.6, -13.6),
		Color3.fromRGB(16, 18, 18),
		Enum.Material.SmoothPlastic
	)
	bench.CFrame = CFrame.lookAt(bench.Position, bench.Position + Vector3.zAxis)
	return bench
end

local function hud()
	local objective = UI.hud({ slot = "top" })
	UI.text({ parent = objective.body, text = "OBJECTIVE", style = "heading" })
	UI.text({ parent = objective.body, text = "Restore the lift" })

	local carried = UI.hud({ slot = "topRight" })
	UI.bar({ parent = carried.body, label = "Backpack", icon = "backpack", value = 0.7, text = "7 / 10" })
	UI.bar({ parent = carried.body, label = "Battery", icon = "battery", value = 0.35, text = "35%" })

	local vitals = UI.hud({ slot = "bottom" })
	UI.bar({ parent = vitals.body, label = "Health", icon = "heart", value = 0.8, color = Theme.bad })
	UI.bar({ parent = vitals.body, label = "Stamina", icon = "stamina", value = 0.55 })
end

local started = false

local function start()
	if started or not Workspace:GetAttribute("UIGallery") then
		return
	end
	started = true
	hud()
	Stations(room(), player)
	UI.toast({ text = "Power is out. Find a fuse.", good = false })
end

Workspace:GetAttributeChangedSignal("UIGallery"):Connect(start)
start()

return {}
