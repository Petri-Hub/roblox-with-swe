--!strict

-- The kit's own look. A skin changes it; `core/look` is where a game does.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.core.ui.Types)

local tokens: Types.Tokens = {
	-- Surfaces, darkest first.
	background = Color3.fromRGB(21, 24, 23),
	panel = Color3.fromRGB(42, 47, 45),
	raised = Color3.fromRGB(66, 72, 66),
	line = Color3.fromRGB(96, 101, 90),

	text = Color3.fromRGB(240, 234, 218),
	muted = Color3.fromRGB(180, 178, 162),
	accent = Color3.fromRGB(226, 160, 62),
	ink = Color3.fromRGB(27, 20, 8),
	good = Color3.fromRGB(134, 190, 112),
	bad = Color3.fromRGB(226, 104, 88),
	danger = Color3.fromRGB(128, 44, 38),

	heading = Font.fromEnum(Enum.Font.Oswald),
	body = Font.fromEnum(Enum.Font.GothamMedium),
	strong = Font.fromEnum(Enum.Font.GothamBold),

	small = 14,
	normal = 16,
	title = 26,

	gap = 8,
	pad = 14,
	radius = 4,
	touch = 46,
}

-- A bar of the accent color that a skin's part keeps in place.
local function mark(canvas: Types.Canvas, parent: Frame): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Mark"
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = canvas.tokens.accent
	frame.Parent = parent
	return frame
end

local function styles(t: Types.Tokens): Types.Styles
	local hover: Types.Look = { lighten = 0.08 }
	local pressed: Types.Look = { lighten = -0.35 }
	local focused: Types.Look = { line = t.text, lineWidth = 2 }
	local selected: Types.Look = { line = t.accent, lineWidth = 2 }
	local disabled: Types.Look = { fill = t.panel, text = t.muted, line = t.line, lineWidth = 1 }
	local function words(font: Font, size: number, color: Color3): Types.Style
		return { font = font, textSize = size, text = color }
	end
	local function surface(fill: Color3?, font: Font, size: number, color: Color3): Types.Style
		return {
			fill = fill,
			radius = t.radius,
			font = font,
			textSize = size,
			text = color,
			hover = hover,
			pressed = pressed,
			focused = focused,
			selected = selected,
			disabled = { text = t.muted },
		}
	end

	local button = surface(t.raised, t.strong, t.normal, t.text)
	button.line, button.lineWidth, button.disabled = t.line, 1, disabled
	local row = surface(t.panel, t.strong, t.normal, t.text)
	row.hover, row.pressed, row.focused, row.selected = nil, nil, nil, nil
	local tab = surface(t.panel, t.strong, t.small, t.muted)
	tab.selected = { fill = t.raised, text = t.text, icon = t.accent }
	tab.decorate = function(canvas)
		local line = mark(canvas, canvas.front)
		line.AnchorPoint = Vector2.new(0, 1)
		line.Position = UDim2.fromScale(0, 1)
		line.Size = UDim2.new(1, 0, 0, 2)
		canvas.draw(function(state)
			line.Visible = state.selected
		end)
	end

	return {
		button = button,
		primary = { fill = t.accent, text = t.ink, lineWidth = 0 },
		danger = { fill = t.danger, lineWidth = 0 },
		row = row,
		clickable = { hover = hover, pressed = pressed, focused = focused, selected = selected },
		tile = { fill = t.background, radius = t.radius, icon = t.accent },
		slot = surface(t.panel, t.body, t.small, t.text),
		emptySlot = {
			line = t.line,
			lineWidth = 1,
			radius = t.radius,
			text = t.muted,
			font = t.body,
			textSize = t.small,
		},
		tab = tab,
		panel = { fill = t.background, line = t.line, lineWidth = 1 },
		footer = { fill = t.panel, text = t.muted, font = t.body, textSize = t.small },
		header = {
			fill = t.panel,
			text = t.text,
			font = t.heading,
			textSize = t.title,
			uppercase = true,
			decorate = function(canvas)
				local bar = mark(canvas, canvas.back)
				bar.Position = UDim2.new(0, t.pad, 0.5, -13)
				bar.Size = UDim2.fromOffset(4, 26)
			end,
		},
		hud = { fill = t.background, fillTransparency = 0.25, radius = t.radius },
		toast = {
			fill = t.background,
			fillTransparency = 0.08,
			radius = t.radius,
			font = t.strong,
			textSize = t.normal,
		},
		bar = words(t.strong, t.small, t.text),
		track = { fill = t.raised },
		fill = { fill = t.accent },
		scroll = { fill = t.muted },
		title = words(t.heading, t.title, t.text),
		heading = words(t.strong, t.small, t.muted),
		body = words(t.body, t.normal, t.text),
		muted = words(t.body, t.small, t.muted),
		value = words(t.strong, t.normal, t.accent),
	}
end

local spec = {
	tokens = tokens,
	styles = styles,
	motion = { state = 0.1, open = 0.35, easing = Enum.EasingStyle.Quad },
	sounds = {
		hover = false,
		click = "rbxassetid://84213941977708",
		deny = "rbxassetid://108297763044417",
		bad = "rbxassetid://108297763044417",
		change = "rbxassetid://84213941977708",
		open = "rbxassetid://83527234876475",
		close = "rbxassetid://108777533005777",
		good = "rbxassetid://135288702041163",
	} :: { [string]: string | false },
}

return spec
