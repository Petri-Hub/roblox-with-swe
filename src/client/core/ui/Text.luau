--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Style = "title" | "heading" | "body" | "muted"

export type Options = {
	parent: Instance,
	text: string,
	style: Style?,
	color: Color3?,
	align: Enum.TextXAlignment?,
}

export type Text = {
	instance: TextLabel,
	set: (text: string, color: Color3?) -> (),
}

local STYLES: { [string]: { font: Enum.Font, size: number, color: Color3 } } = {
	title = { font = Theme.heading, size = Theme.title, color = Theme.text },
	heading = { font = Theme.strong, size = Theme.small, color = Theme.muted },
	body = { font = Theme.body, size = Theme.normal, color = Theme.text },
	muted = { font = Theme.body, size = Theme.small, color = Theme.muted },
}

-- Full width, as tall as its wrapped lines.
return function(options: Options): Text
	local style = STYLES[options.style or "body"]
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Font = style.font
	label.TextSize = style.size
	label.TextColor3 = options.color or style.color
	label.TextXAlignment = options.align or Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Text = options.text
	Base.place(label, options.parent)
	return {
		instance = label,
		set = function(text: string, color: Color3?)
			label.Text = text
			label.TextColor3 = color or options.color or style.color
		end,
	}
end
