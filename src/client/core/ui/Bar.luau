--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Base = require(script.Parent.Base)
local Icon = require(script.Parent.Icon)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Options = {
	parent: Instance,
	label: string,
	value: number, -- 0 to 1
	text: string?, -- what the value says, such as "3 / 5"
	icon: Icon.Name?,
	color: Color3?,
}

export type Bar = {
	instance: Frame,
	set: (value: number, text: string?) -> (),
}

return function(options: Options): Bar
	local bar = Base.frame(options.parent, options.label)
	bar.Size = UDim2.new(1, 0, 0, 30)
	local inset = 0
	if options.icon then
		inset = 26
		local image = Icon({ parent = bar, name = options.icon, size = 18, color = options.color })
		image.Position = UDim2.new(0, 0, 0.5, -9)
	end

	local function words(align: Enum.TextXAlignment, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(inset, 0)
		label.Size = UDim2.new(1, -inset, 0, 18)
		label.Font = Theme.strong
		label.TextSize = Theme.small
		label.TextColor3 = color
		label.TextXAlignment = align
		label.Parent = bar
		return label
	end
	words(Enum.TextXAlignment.Left, Theme.text).Text = options.label
	local value = words(Enum.TextXAlignment.Right, Theme.muted)

	local track = Base.frame(bar, "Track", Theme.raised)
	track.Position = UDim2.new(0, inset, 1, -8)
	track.Size = UDim2.new(1, -inset, 0, 6)
	local fill = Base.frame(track, "Fill", options.color or Theme.accent)

	local function set(amount: number, text: string?)
		local goal = UDim2.fromScale(math.clamp(amount, 0, 1), 1)
		TweenService:Create(fill, TweenInfo.new(0.2), { Size = goal }):Play()
		value.Text = text or ""
	end
	fill.Size = UDim2.fromScale(math.clamp(options.value, 0, 1), 1)
	value.Text = options.text or ""

	return { instance = bar, set = set }
end
