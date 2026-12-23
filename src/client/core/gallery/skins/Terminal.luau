--!strict

-- A worn terminal: green on almost black, one monospaced font and scanlines.

local UI = require(script.Parent.Parent.Parent.ui)

local function scanlines(canvas: UI.Canvas)
	canvas.front.ClipsDescendants = true
	for index = 0, 119 do
		local line = Instance.new("Frame")
		line.BorderSizePixel = 0
		line.BackgroundColor3 = canvas.tokens.accent
		line.BackgroundTransparency = 0.85
		line.Position = UDim2.fromOffset(0, index * 4)
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Parent = canvas.front
	end
end

local function prompt(canvas: UI.Canvas)
	local mark = Instance.new("TextLabel")
	mark.BackgroundTransparency = 1
	mark.Position = UDim2.fromOffset(8, 0)
	mark.Size = UDim2.new(0, 20, 1, 0)
	mark.FontFace = canvas.tokens.strong
	mark.TextSize = canvas.tokens.normal
	mark.Text = "> "
	mark.Parent = canvas.back
	canvas.draw(function(state, look)
		mark.Visible = state.hover or state.focused
		mark.TextColor3 = look.text or canvas.tokens.text
	end)
end

local code = Font.fromEnum(Enum.Font.Code)

return UI.skin({
	name = "Terminal",
	tokens = {
		background = Color3.fromRGB(6, 14, 8),
		panel = Color3.fromRGB(10, 24, 14),
		raised = Color3.fromRGB(14, 36, 20),
		line = Color3.fromRGB(48, 128, 66),
		text = Color3.fromRGB(120, 240, 140),
		muted = Color3.fromRGB(78, 164, 96),
		accent = Color3.fromRGB(120, 240, 140),
		ink = Color3.fromRGB(6, 14, 8),
		bad = Color3.fromRGB(240, 190, 90),
		danger = Color3.fromRGB(240, 190, 90),
		heading = code,
		body = code,
		strong = code,
		radius = 0,
	},
	styles = function(t: UI.Tokens): UI.Styles
		local lit: UI.Look = { fill = t.accent, fillTransparency = 0, text = t.ink }
		return {
			panel = { decorate = scanlines },
			button = {
				fill = t.accent,
				fillTransparency = 1,
				hover = lit,
				focused = lit,
				pressed = lit,
				decorate = prompt,
			},
			primary = { text = t.text, lineWidth = 1 },
			danger = { fill = t.danger, text = t.danger, line = t.danger, lineWidth = 1 },
		}
	end,
})
