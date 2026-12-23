--!strict

-- An elegant skin: ivory and gold on midnight blue, one serif and fine lines.

local UI = require(script.Parent.Parent.Parent.ui)

local function line(parent: Instance, color: Color3, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.Parent = parent
	return frame
end

local function diamond(parent: Instance, color: Color3, position: UDim2)
	local mark = line(parent, color)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = position
	mark.Size = UDim2.fromOffset(5, 5)
	mark.Rotation = 45
end

-- Two upright lines near the sides, and one underneath that grows under the
-- pointer. They take the color of the letters, so they show on any fill.
local function lines(canvas: UI.Canvas)
	local made: { Frame } = {}
	for _, x in { UDim.new(0, 5), UDim.new(1, -6) } do
		local side = line(canvas.back, canvas.tokens.accent, 0.5)
		side.Position = UDim2.new(x, UDim.new(0, 8))
		side.Size = UDim2.new(0, 1, 1, -16)
		table.insert(made, side)
	end
	local under = line(canvas.back, canvas.tokens.accent)
	under.AnchorPoint = Vector2.new(0.5, 1)
	under.Position = UDim2.new(0.5, 0, 1, -5)
	under.Size = UDim2.fromOffset(0, 1)
	table.insert(made, under)
	canvas.draw(function(state, look)
		for _, part in made do
			part.BackgroundColor3 = look.text or canvas.tokens.accent
		end
		canvas.tween(under, { Size = UDim2.new(if state.hover or state.focused then 0.7 else 0.16, 0, 0, 1) })
	end)
end

-- A thin frame set inside the edge of a window.
local function inset(canvas: UI.Canvas)
	local frame = line(canvas.front, canvas.tokens.accent, 1)
	frame.Position = UDim2.fromOffset(3, 3)
	frame.Size = UDim2.new(1, -6, 1, -6)
	local stroke = Instance.new("UIStroke")
	stroke.Color = canvas.tokens.accent
	stroke.Transparency = 0.5
	stroke.Thickness = 1
	stroke.Parent = frame
end

-- A rule under the title, broken by a diamond.
local function rule(canvas: UI.Canvas)
	local accent = canvas.tokens.accent
	for _, x in { UDim.new(0, 20), UDim.new(0.5, 10) } do
		local half = line(canvas.back, accent, 0.45)
		half.Position = UDim2.new(x, UDim.new(1, -3))
		half.Size = UDim2.new(0.5, -30, 0, 1)
	end
	diamond(canvas.back, accent, UDim2.new(0.5, 0, 1, -3))
	diamond(canvas.back, accent, UDim2.new(0, 20, 0.5, 0))
end

local serif = Font.fromEnum(Enum.Font.Garamond)

return UI.skin({
	name = "Elegant",
	tokens = {
		background = Color3.fromRGB(17, 24, 43),
		panel = Color3.fromRGB(27, 36, 61),
		raised = Color3.fromRGB(34, 45, 74),
		line = Color3.fromRGB(96, 90, 76),
		text = Color3.fromRGB(244, 238, 220),
		muted = Color3.fromRGB(180, 176, 164),
		accent = Color3.fromRGB(212, 180, 112),
		ink = Color3.fromRGB(23, 20, 12),
		danger = Color3.fromRGB(224, 142, 128),
		heading = serif,
		body = serif,
		strong = serif,
		small = 16,
		normal = 19,
		title = 32,
		radius = 2,
		gap = 10,
		pad = 22,
	},
	motion = { state = 0.2 },
	styles = function(t: UI.Tokens): UI.Styles
		return {
			panel = { line = t.accent, decorate = inset },
			header = { fill = t.background, uppercase = false, decorate = rule },
			footer = { fill = t.background },
			heading = { text = t.accent },
			row = { fillTransparency = 0.45, line = t.line, lineWidth = 1 },
			clickable = { hover = { line = t.accent }, focused = { line = t.text, lineWidth = 1 } },
			tile = { fill = t.background, line = t.line, lineWidth = 1 },
			slot = { fillTransparency = 0.45, line = t.line, lineWidth = 1 },
			button = {
				fill = t.raised,
				fillTransparency = 0.5,
				line = t.line,
				hover = { offset = Vector2.new(0, -1), line = t.accent },
				focused = { line = t.text, lineWidth = 1 },
				decorate = lines,
			},
			primary = {
				fill = t.accent,
				fillTransparency = 0.86,
				line = t.accent,
				lineWidth = 1,
				text = t.accent,
				hover = { fillTransparency = 0, text = t.ink },
			},
			danger = { fill = t.danger, fillTransparency = 0.9, line = t.danger, lineWidth = 1, text = t.danger },
		}
	end,
})
