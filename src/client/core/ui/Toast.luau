--!strict

-- A short message. It goes to the foot of the open screen or window, where it
-- covers nothing, and floats low in the middle when none is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Modal = require(script.Parent.Modal)
local Sound = require(script.Parent.Sound)
local Viewport = require(script.Parent.Viewport)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Options = {
	text: string,
	good: boolean,
	silent: boolean?, -- when the caller already made a sound
}

local SECONDS = 3

local Toast = {}

local label: TextLabel? = nil
local shown = 0

local function floating(): TextLabel
	if label then
		return label
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "UIToast"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	local made = Instance.new("TextLabel")
	made.Name = "Message"
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromScale(0.5, 0.7)
	made.AutomaticSize = Enum.AutomaticSize.XY
	made.BackgroundColor3 = Theme.background
	made.BackgroundTransparency = 0.08
	made.Font = Theme.strong
	made.TextSize = Theme.normal
	made.TextWrapped = true
	made.Visible = false
	Base.corner(made)
	Base.pad(made, Theme.pad, 10)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(360, math.huge)
	limit.Parent = made
	local scale = Instance.new("UIScale")
	scale.Parent = made
	Viewport.watch(function(size)
		scale.Scale = size.scale
	end)
	made.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	label = made
	return made
end

function Toast.show(options: Options)
	if not options.silent then
		Sound.play(if options.good then "good" else "deny")
	end
	local color = if options.good then Theme.good else Theme.bad
	if Modal.message(options.text, color, SECONDS) then
		return
	end
	local made = floating()
	made.Text = options.text
	made.TextColor3 = color
	made.Visible = true
	shown += 1
	local mine = shown
	task.delay(SECONDS, function()
		if mine == shown then
			made.Visible = false
		end
	end)
end

return Toast
