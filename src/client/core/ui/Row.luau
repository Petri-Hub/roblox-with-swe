--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Button = require(script.Parent.Button)
local Icon = require(script.Parent.Icon)
local Text = require(script.Parent.Text)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Action = {
	text: string,
	kind: Button.Kind?,
	name: string?,
	disabled: string?,
	onActivate: () -> (),
}

export type Options = {
	parent: Instance,
	title: string,
	subtitle: string?,
	icon: Icon.Name?,
	right: string?, -- a short value on the right
	button: Action?, -- or a button there
}

export type Row = {
	instance: Frame,
	button: Button.Button?,
	set: (change: { title: string?, subtitle: string?, right: string? }) -> (),
}

return function(options: Options): Row
	local row = Base.frame(options.parent, options.title, Theme.panel)
	row.Size = UDim2.new(1, 0, 0, Theme.touch + 2 * Theme.gap)
	row.AutomaticSize = Enum.AutomaticSize.Y
	Base.corner(row)
	Base.pad(row, Theme.gap + 2, Theme.gap)
	Base.stack(row, Enum.FillDirection.Horizontal, Theme.gap + 4)

	if options.icon then
		local tile = Base.frame(row, "Tile", Theme.background)
		tile.Size = UDim2.fromOffset(Theme.touch, Theme.touch)
		Base.corner(tile)
		local image = Icon({ parent = tile, name = options.icon, size = 26, color = Theme.accent })
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
	end

	local column = Base.frame(row, "Words")
	column.AutomaticSize = Enum.AutomaticSize.Y
	Base.fill(column)
	Base.stack(column, Enum.FillDirection.Vertical, 2)
	local title = Text({ parent = column, text = options.title })
	title.instance.Font = Theme.strong
	local subtitle = Text({ parent = column, text = options.subtitle or "", style = "muted" })
	subtitle.instance.Visible = options.subtitle ~= nil

	local right: Text.Text? = nil
	if options.right then
		local value = Text({ parent = row, text = options.right, color = Theme.accent })
		value.instance.Font = Theme.strong
		value.instance.AutomaticSize = Enum.AutomaticSize.XY
		value.instance.Size = UDim2.new()
		value.instance.TextWrapped = false
		right = value
	end

	local button: Button.Button? = nil
	local action = options.button
	if action then
		local made = Button.new({
			parent = row,
			text = action.text,
			kind = action.kind,
			name = action.name,
			disabled = action.disabled,
			onActivate = action.onActivate,
		})
		made.instance.Size = UDim2.new(0.3, 0, 0, Theme.touch)
		button = made
	end

	return {
		instance = row,
		button = button,
		set = function(change)
			if change.title then
				title.set(change.title)
			end
			if change.subtitle then
				subtitle.set(change.subtitle)
				subtitle.instance.Visible = true
			end
			if change.right and right then
				right.set(change.right)
			end
		end,
	}
end
