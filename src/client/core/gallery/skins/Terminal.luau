--!strict

-- A worn terminal: glowing green letters, scanlines, a rolling band and burn.

local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.Parent.Parent.ui)

local function box(parent: Instance, color: Color3, transparency: number, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	return frame
end

local function fade(frame: Frame, rotation: number, from: number, to: number)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new(from, to)
	gradient.Parent = frame
end

local function repeated(object: Instance, seconds: number, goal: { [string]: any }, back: boolean)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, back)
	TweenService:Create(object, info, goal):Play()
end

local function glass(canvas: UI.Canvas)
	local green, black = canvas.tokens.accent, Color3.new()
	canvas.front.ClipsDescendants = true

	-- The tube glows in the middle and darkens toward its edges.
	local shine = box(canvas.back, green, 0.9, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	local middle = Instance.new("UIGradient")
	middle.Rotation = 90
	middle.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.45, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	middle.Parent = shine
	local edge = UDim.new(0, 46)
	fade(box(canvas.front, black, 0, UDim2.fromScale(0, 0), UDim2.new(UDim.new(1, 0), edge)), 90, 0.35, 1)
	fade(box(canvas.front, black, 0, UDim2.new(0, 0, 1, -46), UDim2.new(UDim.new(1, 0), edge)), 90, 1, 0.35)
	fade(box(canvas.front, black, 0, UDim2.fromScale(0, 0), UDim2.new(edge, UDim.new(1, 0))), 0, 0.35, 1)
	fade(box(canvas.front, black, 0, UDim2.new(1, -46, 0, 0), UDim2.new(edge, UDim.new(1, 0))), 0, 1, 0.35)

	-- Wear: the same dead specks and smears every time.
	local random = Random.new(7)
	for _ = 1, 60 do
		local at = UDim2.fromScale(random:NextNumber(), random:NextNumber())
		local size = random:NextInteger(1, 3)
		box(canvas.front, green, random:NextNumber(0.55, 0.85), at, UDim2.fromOffset(size, size))
	end
	for _, y in { 0.31, 0.74 } do
		local smear = box(canvas.front, green, 0.93, UDim2.fromScale(0, y), UDim2.new(0.7, 0, 0, 2))
		fade(smear, 0, 0, 1)
	end

	for index = 0, 159 do
		box(canvas.front, black, 0.72, UDim2.fromOffset(0, index * 3), UDim2.new(1, 0, 0, 1))
	end
	local band = box(canvas.front, green, 0.93, UDim2.fromScale(0, -0.2), UDim2.fromScale(1, 0.16))
	fade(band, 90, 1, 0)
	repeated(band, 4, { Position = UDim2.fromScale(0, 1.1) }, false)

	for width, transparency in { 0.45, 0.75, 0.9 } do
		local halo =
			box(canvas.front, green, 1, UDim2.fromOffset(width, width), UDim2.new(1, -2 * width, 1, -2 * width))
		local stroke = Instance.new("UIStroke")
		stroke.Color = green
		stroke.Transparency = transparency
		stroke.Parent = halo
	end
end

-- A block cursor blinks before the title.
local function cursor(canvas: UI.Canvas)
	local green = canvas.tokens.accent
	box(canvas.back, green, 0.5, UDim2.new(0, 0, 1, -1), UDim2.new(1, 0, 0, 1))
	local block = box(canvas.back, green, 0, UDim2.new(0, 12, 0.5, -11), UDim2.fromOffset(11, 22))
	repeated(block, 0.6, { BackgroundTransparency = 0.85 }, true)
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
		background = Color3.fromRGB(10, 34, 19),
		panel = Color3.fromRGB(14, 46, 26),
		raised = Color3.fromRGB(20, 62, 36),
		line = Color3.fromRGB(46, 130, 70),
		text = Color3.fromRGB(150, 255, 170),
		muted = Color3.fromRGB(96, 200, 118),
		accent = Color3.fromRGB(110, 255, 140),
		ink = Color3.fromRGB(4, 20, 9),
		bad = Color3.fromRGB(255, 196, 92),
		danger = Color3.fromRGB(255, 196, 92),
		heading = code,
		body = code,
		strong = code,
		small = 15,
		normal = 17,
		title = 28,
		radius = 0,
	},
	styles = function(t: UI.Tokens): UI.Styles
		local halo = Color3.fromRGB(40, 190, 80)
		local lit: UI.Look = { fill = t.accent, fillTransparency = 0, text = t.ink, glow = t.accent }
		local words: UI.Style = { glow = halo }
		return {
			panel = { line = t.accent, decorate = glass },
			header = { glow = halo, decorate = cursor },
			footer = { text = t.text, glow = halo },
			toast = words,
			title = words,
			heading = words,
			body = words,
			muted = words,
			value = words,
			bar = words,
			row = { fillTransparency = 0.55, line = t.line, lineWidth = 1, glow = halo },
			clickable = { hover = { line = t.accent }, pressed = lit },
			tile = { fill = t.ink, line = t.line, lineWidth = 1 },
			slot = { fillTransparency = 0.55, line = t.line, lineWidth = 1, glow = halo },
			tab = words,
			button = {
				fill = t.accent,
				fillTransparency = 1,
				line = t.line,
				glow = halo,
				hover = lit,
				focused = lit,
				pressed = lit,
				decorate = prompt,
			},
			primary = { text = t.text, line = t.accent, lineWidth = 2, fillTransparency = 0.85 },
			danger = { fill = t.danger, text = t.danger, line = t.danger, lineWidth = 1 },
		}
	end,
})
