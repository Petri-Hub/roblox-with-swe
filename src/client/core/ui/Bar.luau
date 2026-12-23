--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Hover = require(script.Parent.Hover)
local Icons = require(script.Parent.Icons)
local Skin = require(script.Parent.Skin)
local Parts = require(ReplicatedStorage.Shared.core.ui.Parts)

local function bar(options: Parts.BarProps): Parts.Bar
	local props: any = table.clone(options :: any)
	local root = Base.frame(props.parent, props.name or props.label)
	if props.order then
		root.LayoutOrder = props.order
	end
	local image = Icons.image(18)
	image.Position = UDim2.new(0, 0, 0.5, -9)
	image.Parent = root
	local label = Base.label(root, "Label")
	label.TextXAlignment = Enum.TextXAlignment.Left
	local value = Base.label(root, "Value")
	value.TextXAlignment = Enum.TextXAlignment.Right
	local track = Base.frame(root, "Track")
	local fill = Base.frame(track, "Fill")

	local function amount(): UDim2
		return UDim2.fromScale(math.clamp(props.value, 0, 1), 1)
	end

	local function draw()
		local skin = Skin.of(root)
		local look = Box.look(skin, { "bar" }, props.look)
		local inset = if props.icon then 26 else 0
		root.Visible = props.visible ~= false
		root.Size = props.size or UDim2.new(1, 0, 0, 30)
		image.Visible = not not props.icon
		image.ImageColor3 = props.color or look.icon or look.text or skin.tokens.text
		if props.icon then
			Icons.draw(image, props.icon, skin, 18)
		end
		for _, words in { label, value } do
			words.Position = UDim2.fromOffset(inset, 0)
			words.Size = UDim2.new(1, -inset, 0, 18)
			words.FontFace = look.font or skin.tokens.strong
			words.TextSize = look.textSize or skin.tokens.small
			words.TextColor3 = look.text or skin.tokens.text
			Box.glow(words, look)
		end
		value.TextColor3 = skin.tokens.muted
		label.Text = if look.uppercase then string.upper(props.label) else props.label
		value.Text = props.text or ""
		track.Position = UDim2.new(0, inset, 1, -8)
		track.Size = UDim2.new(1, -inset, 0, 6)
		Box.flat(track, Box.look(skin, { "track" }))
		local filled = Box.look(skin, { "fill" })
		if props.color then
			filled.fill = props.color
		end
		Box.flat(fill, filled)
	end

	fill.Size = amount()
	Skin.watch(root, draw)
	local self = {} :: any
	self.instance = root
	Hover.watch(root, self, props)

	self.set = function(change: Parts.BarChange)
		Base.change(props, change)
		if props.order then
			root.LayoutOrder = props.order
		end
		draw()
		if Skin.of(root).motion.state > 0 then
			TweenService:Create(fill, TweenInfo.new(0.2), { Size = amount() }):Play()
		else
			fill.Size = amount()
		end
	end
	self.destroy = function()
		root:Destroy()
	end
	return self
end

return bar
