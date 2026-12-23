--!strict

-- A round button for something the player does while walking, such as sprint or
-- crouch. It sits by the bottom right corner, above the jump button, and the same
-- functions run for the button, the key and the gamepad. It is a `UI.button`
-- wearing a round look, so it follows the game's skin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Button = require(script.Parent.Button)
local Icon = require(script.Parent.Icon)
local Modal = require(script.Parent.Modal)
local Text = require(script.Parent.Text)
local Look = require(ReplicatedStorage.Shared.core.ui.ButtonLook)
local Parts = require(ReplicatedStorage.Shared.core.ui.Parts)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

export type Options = {
	name: string, -- for `click Hud_actions.<name>` in a playtest
	look: Look.ButtonLook,
	onClick: () -> (), -- the button was tapped or clicked
	onDown: (() -> ())?, -- the key went down; `onClick` when absent
	onUp: (() -> ())?, -- the key came up
}

export type Button = {
	instance: TextButton,
	show: (visible: boolean) -> (),
	lit: (on: boolean) -> (), -- draw it as switched on
	destroy: () -> (),
}

local SIZE = 68

local gui: ScreenGui? = nil

local function screen(): ScreenGui
	if gui then
		return gui
	end
	local made = Instance.new("ScreenGui")
	made.Name = "Hud_actions"
	made.ResetOnSpawn = false
	made.DisplayOrder = 2
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Modal.watch(made, function(open)
		made.Enabled = not open
	end)
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = made
	return made
end

return function(options: Options): Button
	local chosen = options.look
	local at = chosen.at or Vector2.new(70, 190)
	local image: Parts.IconPart? = nil
	local words: Parts.Text? = nil

	local function label(): string
		local name = chosen.label or options.name
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local key = chosen.key
		return if touch or not key then name else `{name}\n{(key.Name:gsub("Left", ""):gsub("Right", ""))}`
	end

	local function round(on: boolean): Types.Style
		return {
			radius = SIZE / 2,
			fill = if on then chosen.color else nil,
			line = chosen.color,
			lineWidth = 2,
			-- what `content` draws doesn't repaint itself, so it takes the button's colors here
			decorate = function(canvas)
				canvas.draw(function(_, drawn)
					if image then
						image.set({ color = drawn.icon or drawn.text })
					end
					if words then
						words.set({ color = drawn.text })
					end
				end)
			end,
		}
	end

	local button = Button({
		parent = screen(),
		name = options.name,
		text = chosen.label or options.name,
		onClick = options.onClick,
		sound = false,
		size = UDim2.fromOffset(SIZE, SIZE),
		look = round(false),
		content = function(frame)
			local layout = frame:FindFirstChildOfClass("UIListLayout")
			if layout then
				layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			end
			if chosen.icon then
				image = Icon({ parent = frame, icon = chosen.icon, size = 20 })
			end
			words = Text({
				parent = frame,
				text = label(),
				kind = "muted",
				align = Enum.TextXAlignment.Center,
				look = { textSize = 14 },
			})
		end,
	})
	button.instance.AnchorPoint = Vector2.new(0.5, 0.5)
	button.instance.Position = UDim2.new(1, -at.X, 1, -at.Y)

	local context = Instance.new("InputContext")
	context.Name = `Action_{options.name}`
	local action = Instance.new("InputAction")
	action.Name = options.name
	action.Parent = context
	for _, code in { chosen.key, chosen.pad } do
		if code then
			local binding = Instance.new("InputBinding")
			binding.KeyCode = code
			binding.Parent = action
		end
	end
	action.Pressed:Connect(function()
		if button.instance.Visible and screen().Enabled then
			(options.onDown or options.onClick)()
		end
	end)
	action.Released:Connect(function()
		if options.onUp then
			options.onUp()
		end
	end)
	local inputs = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if words then
			words.set({ text = label() })
		end
	end)
	context.Parent = button.instance

	local lit = false
	return {
		instance = button.instance,
		show = function(visible: boolean)
			button.set({ visible = visible })
		end,
		lit = function(on: boolean)
			if on ~= lit then
				lit = on
				button.set({ kind = if on then "primary" else "normal", look = round(on) })
			end
		end,
		destroy = function()
			inputs:Disconnect()
			button.destroy()
		end,
	}
end
