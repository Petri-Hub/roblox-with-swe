--!strict

-- The same frame as a screen, laid over the game, for what has no object in the
-- world: settings, a confirmation, the end of a run.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Modal = require(script.Parent.Modal)
local Panel = require(script.Parent.Panel)
local Viewport = require(script.Parent.Viewport)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Options = {
	title: string,
	hint: string?,
}

export type Window = {
	instance: ScreenGui,
	body: Frame,
	setTitle: (title: string) -> (),
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
}

local LARGEST = Vector2.new(520, 380)

return function(options: Options): Window
	local gui = Instance.new("ScreenGui")
	gui.Name = `Window_{options.title}`
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Enabled = false

	-- Darkens the game behind and keeps clicks off it.
	local shade = Base.frame(gui, "Shade", Color3.new())
	shade.BackgroundTransparency = 0.4
	shade.Active = true
	shade.Position = UDim2.fromOffset(-200, -200)
	shade.Size = UDim2.new(1, 400, 1, 400)

	local holder = Base.frame(gui, "Holder")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local close: () -> ()
	local panel = Panel(holder, options.title, options.hint or "", function()
		close()
	end)
	Base.stroke(panel.root, Theme.line, 1)

	local room = LARGEST
	local content: number? = nil
	local function resize()
		holder.Size = UDim2.fromOffset(room.X, math.min(room.Y, content or room.Y))
	end
	Viewport.watch(function(size)
		scale.Scale = size.scale
		room = Vector2.new(
			math.min(LARGEST.X, size.width / size.scale - 24),
			math.min(LARGEST.Y, size.height / size.scale - 16)
		)
		resize()
	end)
	panel.watchHeight(function(height)
		content = height
		resize()
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local spec: Modal.Spec
	close = function()
		if gui.Enabled then
			gui.Enabled = false
			panel.setOpen(false)
			Modal.close(spec)
		end
	end
	spec = { gui = gui :: Instance, close = close, message = panel.message }

	return {
		instance = gui,
		body = panel.body,
		setTitle = panel.setTitle,
		open = function()
			if not gui.Enabled then
				Modal.open(spec)
				panel.setOpen(true)
				gui.Enabled = true
			end
		end,
		close = close,
		isOpen = function()
			return gui.Enabled
		end,
	}
end
