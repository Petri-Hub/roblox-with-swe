--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Button = require(script.Parent.Button)
local Icon = require(script.Parent.Icon)
local Sound = require(script.Parent.Sound)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Item = { icon: Icon.Name, name: string, amount: number? }

export type Options = {
	parent: Instance,
	items: { Item },
	capacity: number?, -- draws empty slots up to this many
	onActivate: ((item: Item, index: number) -> ())?,
}

export type Slots = {
	instance: Frame,
	set: (items: { Item }) -> (),
}

local CELL = Vector2.new(94, 90)

local function label(parent: GuiObject, text: string, color: Color3): TextLabel
	local made = Instance.new("TextLabel")
	made.BackgroundTransparency = 1
	made.Font = Theme.body
	made.TextSize = Theme.small
	made.TextColor3 = color
	made.TextTruncate = Enum.TextTruncate.AtEnd
	made.Text = text
	Base.place(made, parent)
	return made
end

return function(options: Options): Slots
	local grid = Base.frame(options.parent, "Slots")
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CELL.X, CELL.Y)
	layout.CellPadding = UDim2.fromOffset(Theme.gap, Theme.gap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid

	local function filled(item: Item, index: number)
		local slot = Instance.new("TextButton")
		slot.Name = item.name
		slot.Text = ""
		slot.BorderSizePixel = 0
		Base.corner(slot)
		Base.place(slot, grid)
		Button.feedback(slot, function()
			return Theme.panel
		end)
		local image = Icon({ parent = slot, name = item.icon, size = 34 })
		image.AnchorPoint = Vector2.new(0.5, 0)
		image.Position = UDim2.new(0.5, 0, 0, 20)
		local name = label(slot, item.name, Theme.text)
		name.Position = UDim2.new(0, 4, 1, -26)
		name.Size = UDim2.new(1, -8, 0, 20)
		if item.amount then
			local amount = label(slot, tostring(item.amount), Theme.accent)
			amount.Font = Theme.strong
			amount.TextSize = Theme.normal
			amount.TextXAlignment = Enum.TextXAlignment.Right
			amount.Position = UDim2.fromOffset(0, 4)
			amount.Size = UDim2.new(1, -8, 0, 18)
		end
		Button.onPress(slot, function()
			Sound.play("click")
			if options.onActivate then
				options.onActivate(item, index)
			end
		end)
	end

	local function set(items: { Item })
		Base.clear(grid)
		for index, item in items do
			filled(item, index)
		end
		for _ = #items + 1, options.capacity or #items do
			local empty = Base.frame(grid, "Empty")
			Base.corner(empty)
			Base.stroke(empty, Theme.line, 1).Transparency = 0.3
			local word = label(empty, "Empty", Theme.muted)
			word.Size = UDim2.fromScale(1, 1)
		end
	end
	set(options.items)

	return { instance = grid, set = set }
end
