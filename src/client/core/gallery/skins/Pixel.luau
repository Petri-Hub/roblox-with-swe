--!strict

-- A pixel skin: square, hard bordered, one bitmap font and no easing.

local UI = require(script.Parent.Parent.Parent.ui)

local function bar(parent: Instance, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	return frame
end

-- Four 3 px bars with open corners, a lighter edge on top and a darker one below.
local function border(canvas: UI.Canvas)
	local front = canvas.front
	local sides = {
		bar(front, UDim2.fromOffset(3, 0), UDim2.new(1, -6, 0, 3)),
		bar(front, UDim2.new(0, 3, 1, -3), UDim2.new(1, -6, 0, 3)),
		bar(front, UDim2.fromOffset(0, 3), UDim2.new(0, 3, 1, -6)),
		bar(front, UDim2.new(1, -3, 0, 3), UDim2.new(0, 3, 1, -6)),
	}
	local top = bar(front, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 0, 3))
	local bottom = bar(front, UDim2.new(0, 3, 1, -6), UDim2.new(1, -6, 0, 3))
	canvas.draw(function(state)
		local t = canvas.tokens
		local color = if state.focused then t.text elseif state.selected then t.accent else t.ink
		for _, side in sides do
			side.BackgroundColor3 = color
		end
		for _, edge in { { frame = top, light = not state.pressed }, { frame = bottom, light = state.pressed } } do
			edge.frame.BackgroundColor3 = if edge.light then Color3.new(1, 1, 1) else Color3.new()
			edge.frame.BackgroundTransparency = if edge.light then 0.7 else 0.55
		end
	end)
end

local arcade = Font.fromEnum(Enum.Font.Arcade)

return UI.skin({
	name = "Pixel",
	tokens = {
		background = Color3.fromRGB(34, 32, 52),
		panel = Color3.fromRGB(69, 40, 60),
		raised = Color3.fromRGB(91, 110, 225),
		line = Color3.fromRGB(15, 14, 24),
		text = Color3.fromRGB(255, 255, 255),
		muted = Color3.fromRGB(203, 219, 252),
		accent = Color3.fromRGB(251, 242, 54),
		ink = Color3.fromRGB(15, 14, 24),
		heading = arcade,
		body = arcade,
		strong = arcade,
		small = 14,
		normal = 14,
		title = 18,
		radius = 0,
	},
	motion = { state = 0, open = 0 },
	sounds = { hover = "rbxassetid://6787582810" },
	styles = function(_: UI.Tokens): UI.Styles
		return {
			button = {
				lineWidth = 0,
				focused = { lineWidth = 0 },
				selected = { lineWidth = 0 },
				disabled = { lineWidth = 0 },
				pressed = { offset = Vector2.new(0, 3) },
				decorate = border,
			},
		}
	end,
})
