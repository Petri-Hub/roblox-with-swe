--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Cursor = require(script.Parent.Cursor)
local Icon = require(script.Parent.Icon)
local Sound = require(script.Parent.Sound)
local Toast = require(script.Parent.Toast)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Kind = "primary" | "normal" | "danger"

export type Options = {
	parent: Instance,
	text: string,
	kind: Kind?,
	icon: Icon.Name?,
	name: string?, -- for `click` in a playtest; the text when absent
	disabled: string?, -- why it can't be done now; shown on the button
	onActivate: () -> (),
}

export type Change = { text: string?, kind: Kind?, disabled: string? | false }

export type Button = {
	instance: TextButton,
	set: (change: Change) -> (),
}

local Button = {}

local presses: { [GuiButton]: () -> () } = setmetatable({}, { __mode = "k" }) :: any

local FILL: { [Kind]: Color3 } = { primary = Theme.accent, normal = Theme.raised, danger = Theme.danger }

-- Lighter under the pointer, darker while held, so every press shows.
function Button.feedback(button: GuiButton, color: () -> Color3)
	local function paint()
		local state = button.GuiState
		local base = color()
		button.BackgroundColor3 = if state == Enum.GuiState.Press
			then base:Lerp(Color3.new(), 0.35)
			elseif state == Enum.GuiState.Hover then base:Lerp(Color3.new(1, 1, 1), 0.08)
			else base
	end
	button.AutoButtonColor = false
	button.Selectable = false
	button:GetPropertyChangedSignal("GuiState"):Connect(paint)
	paint()
end

-- Registers what a press does, for the mouse, a finger and the keyboard alike.
function Button.onPress(button: GuiButton, action: () -> ())
	presses[button] = action
	button.Activated:Connect(function()
		action()
	end)
end

Cursor.onPress(function(button: GuiButton)
	local action = presses[button]
	if action then
		action()
	end
end)

local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

function Button.new(options: Options): Button
	local text, kind = options.text, options.kind or "normal"
	local disabled = options.disabled

	local button = Instance.new("TextButton")
	button.Name = options.name or options.text
	button.BorderSizePixel = 0
	button.Size = UDim2.new(1, 0, 0, Theme.touch)
	button.AutomaticSize = Enum.AutomaticSize.Y
	button.Font = Theme.strong
	button.TextSize = Theme.normal
	button.TextWrapped = true
	button.RichText = true
	Base.corner(button)
	Base.pad(button, 10, 4)
	if options.icon then
		local padding = button:FindFirstChildOfClass("UIPadding") :: UIPadding
		padding.PaddingLeft = UDim.new(0, 34)
		padding.PaddingRight = UDim.new(0, 14)
	end
	local edge = Base.stroke(button, Theme.line, 1)
	Base.place(button, options.parent)

	local icon: ImageLabel? = nil
	if options.icon then
		local image = Icon({ parent = button, name = options.icon, size = 20 })
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.new(0, -14, 0.5, 0)
		icon = image
	end

	Button.feedback(button, function()
		return if disabled then Theme.panel else FILL[kind]
	end)

	local function draw()
		local ink = if disabled then Theme.muted elseif kind == "primary" then Theme.ink else Theme.text
		button.TextColor3 = ink
		button.BackgroundColor3 = if disabled then Theme.panel else FILL[kind]
		edge.Enabled = disabled ~= nil or kind == "normal"
		button.Text = if disabled
			then `{escape(text)}\n<font size="{Theme.small}" face="GothamMedium">{escape(disabled)}</font>`
			else escape(text)
		if icon then
			icon.ImageColor3 = ink
		end
	end
	draw()

	Button.onPress(button, function()
		if disabled then
			Sound.play("deny")
			Toast.show({ text = disabled, good = false, silent = true })
		else
			Sound.play("click")
			options.onActivate()
		end
	end)

	return {
		instance = button,
		set = function(change: Change)
			text = change.text or text
			kind = change.kind or kind
			if change.disabled ~= nil then
				disabled = if change.disabled == false then nil else change.disabled
			end
			draw()
		end,
	}
end

return Button
