--!strict

-- A short message. It goes to the foot of the open screen or window, where it
-- covers nothing, and floats low in the middle when none is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Modal = require(script.Parent.Modal)
local Skin = require(script.Parent.Skin)
local Sound = require(script.Parent.Sound)
local Viewport = require(script.Parent.Viewport)
local Roots = require(ReplicatedStorage.Shared.core.ui.Roots)

local SECONDS = 3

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
	made.BorderSizePixel = 0
	made.TextWrapped = true
	made.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(360, math.huge)
	limit.Parent = made
	local scale = Instance.new("UIScale")
	scale.Parent = made
	made.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Viewport.watch(made, function(size)
		scale.Scale = size.scale
	end)
	label = made
	return made
end

local function toast(props: Roots.ToastProps)
	local open = Modal.gui()
	if not props.silent then
		Sound.play(open, if props.good then "good" else "bad")
	end
	if Modal.message(props.text, props.good, SECONDS) then
		return
	end
	local made = floating()
	local skin = Skin.of(nil)
	local look = Box.look(skin, { "toast" })
	look.text = if props.good then skin.tokens.good else skin.tokens.bad
	Box.flat(made, look)
	Base.pad(made, skin.tokens.pad, 10)
	made.Text = if look.uppercase then string.upper(props.text) else props.text
	made.Visible = true
	shown += 1
	local mine = shown
	task.delay(SECONDS, function()
		if mine == shown then
			made.Visible = false
		end
	end)
end

return toast
