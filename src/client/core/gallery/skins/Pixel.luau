--!strict

-- A pixel skin: square, hard bordered, one bitmap font and no easing.

local UI = require(script.Parent.Parent.Parent.ui)

local INK = Color3.fromRGB(12, 10, 22)

local function box(parent: Instance, position: UDim2, size: UDim2, color: Color3, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	return frame
end

-- Four bars with open corners, `inset` pixels inside the part.
local function sides(parent: Instance, inset: number, width: number, color: Color3): { Frame }
	local a, b = inset + width, inset * 2 + width * 2
	return {
		box(parent, UDim2.fromOffset(a, inset), UDim2.new(1, -b, 0, width), color),
		box(parent, UDim2.new(0, a, 1, -a), UDim2.new(1, -b, 0, width), color),
		box(parent, UDim2.fromOffset(inset, a), UDim2.new(0, width, 1, -b), color),
		box(parent, UDim2.new(1, -a, 0, a), UDim2.new(0, width, 1, -b), color),
	}
end

-- A light edge on top and a dark one below, as a raised block has.
local function bevel(parent: Instance): (Frame, Frame)
	local top = box(parent, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 0, 3), Color3.new(1, 1, 1), 0.65)
	local bottom = box(parent, UDim2.new(0, 3, 1, -7), UDim2.new(1, -6, 0, 4), Color3.new(), 0.55)
	return top, bottom
end

-- What can be pressed: the border lights up and the block sinks.
local function button(canvas: UI.Canvas)
	local edges = sides(canvas.front, 0, 3, INK)
	local top, bottom = bevel(canvas.front)
	canvas.draw(function(state)
		local t = canvas.tokens
		local color = if state.focused or state.hover then t.text elseif state.selected then t.accent else INK
		for _, edge in edges do
			edge.BackgroundColor3 = color
		end
		top.Visible = not state.pressed
		bottom.Size = UDim2.new(1, -6, 0, if state.pressed then 1 else 4)
	end)
end

local function block(canvas: UI.Canvas)
	sides(canvas.front, 0, 3, INK)
	bevel(canvas.front)
end

local function window(canvas: UI.Canvas)
	sides(canvas.front, 0, 4, INK)
	sides(canvas.front, 4, 2, canvas.tokens.muted)
end

-- A black rule and a row of checks under the title.
local function title(canvas: UI.Canvas)
	box(canvas.back, UDim2.new(0, 0, 1, -4), UDim2.new(1, 0, 0, 4), INK)
	for index = 0, 89 do
		local x, y = index * 8 + 8, if index % 2 == 0 then -12 else -8
		box(canvas.back, UDim2.new(0, x, 1, y), UDim2.fromOffset(4, 4), canvas.tokens.raised)
	end
	canvas.back.ClipsDescendants = true
	box(canvas.back, UDim2.new(0, 14, 0.5, -10), UDim2.fromOffset(8, 16), canvas.tokens.accent)
end

local arcade = Font.fromEnum(Enum.Font.Arcade)

return UI.skin({
	name = "Pixel",
	tokens = {
		background = Color3.fromRGB(38, 43, 68),
		panel = Color3.fromRGB(78, 54, 82),
		raised = Color3.fromRGB(58, 98, 204),
		line = INK,
		text = Color3.fromRGB(255, 255, 255),
		muted = Color3.fromRGB(192, 203, 220),
		accent = Color3.fromRGB(254, 225, 80),
		ink = INK,
		good = Color3.fromRGB(99, 199, 77),
		danger = Color3.fromRGB(162, 38, 51),
		heading = arcade,
		body = arcade,
		strong = arcade,
		small = 14,
		normal = 16,
		title = 26,
		radius = 0,
		gap = 10,
	},
	motion = { state = 0, open = 0 },
	sounds = { hover = "rbxassetid://6787582810" },
	styles = function(t: UI.Tokens): UI.Styles
		return {
			button = {
				lineWidth = 0,
				focused = { lineWidth = 0 },
				selected = { lineWidth = 0 },
				disabled = { lineWidth = 0 },
				pressed = { offset = Vector2.new(0, 3) },
				decorate = button,
			},
			panel = { line = INK, lineWidth = 4, decorate = window },
			header = { decorate = title },
			footer = { fill = INK, text = t.accent },
			row = { decorate = block },
			clickable = { decorate = button, focused = { lineWidth = 0 } },
			tile = { fill = INK, line = t.raised, lineWidth = 3 },
			slot = { lineWidth = 0, focused = { lineWidth = 0 }, selected = { lineWidth = 0 }, decorate = button },
			track = { fill = INK, line = t.muted, lineWidth = 1 },
			fill = { fill = t.good },
		}
	end,
})
