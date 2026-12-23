--!strict

-- A button for something the player does while walking, such as sprint or crouch.
-- On touch it is round, by the bottom right corner above the jump button. With a
-- keyboard or gamepad it is a small hint of the key there, because in first person
-- the mouse is locked and can't click (`look.keyboard` changes that). The same
-- functions run for the button, the key and the gamepad. It is a `UI.button`, so
-- it follows the game's skin.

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
local HINT_HEIGHT = 28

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
	local name = chosen.label or options.name

	-- The key or gamepad button the player would press, nil on touch or without one.
	local function pressing(): string?
		local input = UserInputService.PreferredInput
		if input == Enum.PreferredInput.Touch then
			return nil
		end
		local code = if input == Enum.PreferredInput.Gamepad then chosen.pad else chosen.key
		return code and (code.Name:gsub("Left", ""):gsub("Right", ""):gsub("Button", ""))
	end

	local function hinted(): boolean
		return pressing() ~= nil and chosen.keyboard ~= "button"
	end

	local function label(): string
		local key = pressing()
		if not key then
			return name
		end
		return if hinted() then `{key}  {name}` else `{name}\n{key}`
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
		text = name,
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
	local shown = true
	-- The hint ends where the round button would, so a long label grows inwards.
	local function arrange()
		local small = hinted()
		local text = label()
		local width = if small then math.max(SIZE, 8 * #text + 24) else SIZE
		button.instance.AnchorPoint = Vector2.new(if small then 1 else 0.5, 0.5)
		button.instance.Position = UDim2.new(1, -at.X + (if small then SIZE / 2 else 0), 1, -at.Y)
		button.set({
			size = UDim2.fromOffset(width, if small then HINT_HEIGHT else SIZE),
			visible = shown and not (small and chosen.keyboard == "none"),
		})
		if image then
			image.set({ visible = not small })
		end
		if words then
			words.set({ text = text })
		end
	end
	arrange()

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
		if shown and screen().Enabled then
			(options.onDown or options.onClick)()
		end
	end)
	action.Released:Connect(function()
		if options.onUp then
			options.onUp()
		end
	end)
	local inputs = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(arrange)
	context.Parent = button.instance

	local lit = false
	return {
		instance = button.instance,
		show = function(visible: boolean)
			shown = visible
			arrange()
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
