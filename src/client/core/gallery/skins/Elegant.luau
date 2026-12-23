--!strict

-- An elegant skin: ivory on dark blue, serif headings and fine lines inside buttons.

local UI = require(script.Parent.Parent.Parent.ui)

local function line(parent: Instance, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.Parent = parent
	return frame
end

-- Two upright lines near the sides, and one underneath that grows under the pointer.
local function lines(canvas: UI.Canvas)
	local accent = canvas.tokens.accent
	for _, x in { UDim.new(0, 6), UDim.new(1, -7) } do
		local side = line(canvas.back, accent)
		side.BackgroundTransparency = 0.5
		side.Position = UDim2.new(x, UDim.new(0, 8))
		side.Size = UDim2.new(0, 1, 1, -16)
	end
	local under = line(canvas.back, accent)
	under.AnchorPoint = Vector2.new(0.5, 1)
	under.Position = UDim2.new(0.5, 0, 1, -5)
	under.Size = UDim2.fromOffset(0, 1)
	canvas.draw(function(state)
		canvas.tween(under, { Size = UDim2.new(if state.hover or state.focused then 0.8 else 0.2, 0, 0, 1) })
	end)
end

return UI.skin({
	name = "Elegant",
	tokens = {
		background = Color3.fromRGB(16, 22, 38),
		panel = Color3.fromRGB(24, 32, 54),
		raised = Color3.fromRGB(32, 42, 68),
		line = Color3.fromRGB(122, 112, 86),
		text = Color3.fromRGB(244, 238, 220),
		muted = Color3.fromRGB(176, 172, 160),
		accent = Color3.fromRGB(201, 170, 102),
		ink = Color3.fromRGB(20, 18, 10),
		heading = Font.fromEnum(Enum.Font.Garamond),
		title = 28,
		radius = 2,
	},
	motion = { state = 0.2 },
	styles = function(_: UI.Tokens): UI.Styles
		return {
			header = { uppercase = false },
			button = { hover = { offset = Vector2.new(0, -1) }, decorate = lines },
		}
	end,
})
