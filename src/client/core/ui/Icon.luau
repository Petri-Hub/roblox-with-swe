--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Icons = require(script.Parent.Icons)
local Skin = require(script.Parent.Skin)
local Parts = require(ReplicatedStorage.Shared.core.ui.Parts)

local function icon(options: Parts.IconProps): Parts.IconPart
	local props: any = table.clone(options :: any)
	local image = Icons.image(24)
	image.Name = props.name or "Icon"
	Base.place(image, props.parent, props.order)

	local function draw()
		local skin = Skin.of(image)
		local size = props.size or 24
		image.Size = UDim2.fromOffset(size, size)
		image.ImageColor3 = props.color or skin.tokens.text
		image.Visible = props.visible ~= false
		Icons.draw(image, props.icon, skin, size)
	end
	Skin.watch(image, draw)

	return {
		instance = image,
		set = function(change: Parts.IconChange)
			Base.change(props, change)
			if props.order then
				image.LayoutOrder = props.order
			end
			draw()
		end,
		destroy = function()
			image:Destroy()
		end,
	}
end

return icon
