--!strict

-- A place at an edge of the screen for small, permanent information, clear of
-- Roblox's own buttons, chat, thumbstick and jump button. It hides while a
-- screen or window is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Modal = require(script.Parent.Modal)
local Viewport = require(script.Parent.Viewport)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Slot = "top" | "topRight" | "bottom"

export type Options = { slot: Slot }

export type Hud = {
	instance: ScreenGui,
	body: Frame, -- put parts in here; they stack
}

local EDGE = 10

-- Roblox's chat covers this much of the left, so `top` stays beside it.
local function chat(width: number): number
	return math.min(width * 0.4, 560)
end

return function(options: Options): Hud
	local slot = options.slot
	local gui = Instance.new("ScreenGui")
	gui.Name = `Hud_{slot}`
	gui.ResetOnSpawn = false

	local body = Base.frame(gui, "Body", Theme.background)
	body.BackgroundTransparency = 0.25
	body.AutomaticSize = Enum.AutomaticSize.Y
	Base.corner(body)
	Base.pad(body, 10, 8)
	Base.stack(body, Enum.FillDirection.Vertical, 6)
	local scale = Instance.new("UIScale")
	scale.Parent = body

	Viewport.watch(function(size)
		scale.Scale = size.scale
		local width = 240
		if slot == "top" then
			width = math.clamp((size.width - 2 * chat(size.width)) / size.scale - 4, 130, 300)
			body.AnchorPoint = Vector2.new(0.5, 0)
			body.Position = UDim2.new(0.5, 0, 0, EDGE)
		elseif slot == "topRight" then
			width = 190
			body.AnchorPoint = Vector2.new(1, 0)
			body.Position = UDim2.new(1, -EDGE, 0, EDGE)
		else
			body.AnchorPoint = Vector2.new(0.5, 1)
			body.Position = UDim2.new(0.5, 0, 1, -EDGE)
		end
		body.Size = UDim2.fromOffset(width, 0)
	end)
	Modal.watch(function(open)
		gui.Enabled = not open
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return { instance = gui, body = body }
end
