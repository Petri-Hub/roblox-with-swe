--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Hover = require(script.Parent.Hover)
local Skin = require(script.Parent.Skin)
local Parts = require(ReplicatedStorage.Shared.core.ui.Parts)

-- Full width, as tall as its wrapped lines.
local function text(options: Parts.TextProps): Parts.Text
	local props: any = table.clone(options :: any)
	local label = Instance.new("TextLabel")
	label.Name = props.name or "Text"
	label.BorderSizePixel = 0
	label.TextWrapped = true
	Base.place(label, props.parent, props.order)
	local self = {} :: any
	self.instance = label

	local function draw()
		local skin = Skin.of(label)
		local look = Box.look(skin, { props.kind or "body" }, props.look)
		if props.color then
			look.text = props.color
		end
		Box.flat(label, look)
		label.TextXAlignment = props.align or Enum.TextXAlignment.Left
		label.Text = if look.uppercase then string.upper(props.text) else props.text
		label.Visible = props.visible ~= false
		local size: UDim2? = props.size or nil
		label.AutomaticSize = if size then Enum.AutomaticSize.None else Enum.AutomaticSize.Y
		label.Size = size or UDim2.fromScale(1, 0)
	end

	Skin.watch(label, draw)
	Hover.watch(label, self, props)

	self.set = function(change: Parts.TextChange)
		Base.change(props, change)
		if props.order then
			label.LayoutOrder = props.order
		end
		draw()
	end
	self.destroy = function()
		label:Destroy()
	end
	return self
end

return text
