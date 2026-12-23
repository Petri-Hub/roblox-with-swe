--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Options = { parent: Instance }

export type List = {
	instance: ScrollingFrame,
	clear: () -> (),
}

-- Fills the room left in its parent and scrolls what doesn't fit.
return function(options: Options): List
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromScale(1, 0)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = Theme.muted
	list.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	Base.fill(list)
	Base.pad(list, 1, 1) -- room for the outlines of what is inside
	Base.stack(list, Enum.FillDirection.Vertical, Theme.gap)
	Base.place(list, options.parent)
	return {
		instance = list,
		clear = function()
			Base.clear(list)
		end,
	}
end
