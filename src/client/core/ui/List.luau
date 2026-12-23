--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Skin = require(script.Parent.Skin)
local Groups = require(ReplicatedStorage.Shared.core.ui.Groups)

-- Fills the room left in its parent and scrolls what doesn't fit.
local function list(options: Groups.ListProps): Groups.List
	local props: any = table.clone(options :: any)
	local frame = Instance.new("ScrollingFrame")
	frame.Name = props.name or "List"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 0)
	frame.CanvasSize = UDim2.new()
	frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	frame.ScrollingDirection = Enum.ScrollingDirection.Y
	frame.ScrollBarThickness = 5
	frame.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	Base.fill(frame)
	Base.pad(frame, 1, 1) -- room for the outlines of what is inside
	Base.place(frame, props.parent, props.order)

	Skin.watch(frame, function(skin)
		frame.ScrollBarImageColor3 = Box.look(skin, { "scroll" }).fill or skin.tokens.muted
		Base.stack(frame, Enum.FillDirection.Vertical, skin.tokens.gap)
	end)
	frame.Visible = props.visible ~= false

	return {
		instance = frame,
		body = frame,
		clear = function()
			Base.clear(frame)
		end,
		set = function(change: Groups.ListChange)
			Base.change(props, change)
			if props.order then
				frame.LayoutOrder = props.order
			end
			frame.Visible = props.visible ~= false
		end,
		destroy = function()
			frame:Destroy()
		end,
	}
end

return list
