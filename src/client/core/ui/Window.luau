--!strict

-- The same frame as a screen, laid over the game, for what has no object in the
-- world: settings, a confirmation, the end of a run.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Base = require(script.Parent.Base)
local Modal = require(script.Parent.Modal)
local Panel = require(script.Parent.Panel)
local Press = require(script.Parent.Press)
local Skin = require(script.Parent.Skin)
local Viewport = require(script.Parent.Viewport)
local Roots = require(ReplicatedStorage.Shared.core.ui.Roots)

local LARGEST = Vector2.new(520, 380)
local CENTRE = UDim2.fromScale(0.5, 0.5)

local function window(options: Roots.WindowProps): Roots.Window
	local props: any = table.clone(options :: any)
	local gui = Instance.new("ScreenGui")
	gui.Name = props.name or `Window_{props.title}`
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	Skin.give(gui, props.skin)

	-- Darkens the game behind and keeps clicks off it.
	local shade = Base.frame(gui, "Shade")
	shade.BackgroundColor3 = Color3.new()
	shade.BackgroundTransparency = 0.4
	shade.Active = true
	shade.Position = UDim2.fromOffset(-200, -200)
	shade.Size = UDim2.new(1, 400, 1, 400)

	local holder = Base.frame(gui, "Holder")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = CENTRE
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local close: () -> ()
	local panel = Panel(holder, props, function()
		close()
	end)

	local room = LARGEST
	local content: number? = nil
	local function resize()
		holder.Size = UDim2.fromOffset(room.X, math.min(room.Y, content or room.Y))
	end
	Viewport.watch(gui, function(size)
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

	local self = {} :: any
	local spec: Modal.Spec
	close = function()
		if gui.Enabled then
			gui.Enabled = false
			panel.setOpen(false)
			Modal.close(spec)
			Press.release(gui)
			Base.call(props.onClose, self)
		end
	end
	spec = { gui = gui :: Instance, close = close, message = panel.message }
	Base.onDestroy(gui, function()
		close()
	end)

	self.instance = gui
	self.body = panel.body
	self.close = close
	self.open = function()
		if gui.Enabled then
			return
		end
		Modal.open(spec)
		panel.setOpen(true)
		local seconds = Skin.of(gui).motion.open / 2
		if seconds > 0 then
			holder.Position = CENTRE + UDim2.fromOffset(0, 12)
			TweenService:Create(holder, TweenInfo.new(seconds), { Position = CENTRE }):Play()
		end
		gui.Enabled = true
		Base.call(props.onOpen, self)
	end
	self.isOpen = function()
		return gui.Enabled
	end
	self.set = function(change: Roots.WindowChange)
		local given = change :: any
		Base.change(props, given)
		if given.skin then
			Skin.give(gui, given.skin)
		end
		panel.set(given)
	end
	self.destroy = function()
		close()
		gui:Destroy()
	end
	return self
end

return window
