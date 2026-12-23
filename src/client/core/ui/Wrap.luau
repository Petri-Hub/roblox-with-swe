--!strict

-- Gives what a game draws itself the kit's clicks, events, cursor and sounds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Press = require(script.Parent.Press)
local Skin = require(script.Parent.Skin)
local Roots = require(ReplicatedStorage.Shared.core.ui.Roots)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

local LAYOUTS = { "UIListLayout", "UIGridLayout", "UIPageLayout", "UITableLayout" }

local function wrap(options: Roots.WrapProps): Roots.Wrapped
	local props: any = table.clone(options :: any)
	local instance: GuiObject = props.instance
	local added: { Instance } = {}
	local button: GuiButton

	local function atLeastTouch(object: GuiObject)
		if not object:FindFirstChildOfClass("UISizeConstraint") then
			local minimum = Instance.new("UISizeConstraint")
			local touch = Skin.of(instance).tokens.touch
			minimum.MinSize = Vector2.new(touch, touch)
			minimum.Parent = object
			table.insert(added, minimum)
		end
	end

	if instance:IsA("GuiButton") then
		button = instance
	else
		for _, class in LAYOUTS do
			if instance:FindFirstChildOfClass(class) then
				error(`UI.wrap: {instance.Name} holds a {class}; move it and what it lays out into a child Frame`, 2)
			end
		end
		if instance:FindFirstChildWhichIsA("GuiButton", true) then
			error(`UI.wrap: {instance.Name} holds a GuiButton; make {instance.Name} itself a TextButton`, 2)
		end
		local hit = Base.button("Hit")
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Position = UDim2.fromScale(0.5, 0.5)
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 0
		hit.Parent = instance
		table.insert(added, hit)
		button = hit
	end
	atLeastTouch(button)

	local self = {} :: any
	self.instance = instance
	self.button = button
	local press = Press.attach(button, self, props, function(state: Types.State)
		Base.call(props.draw, state)
	end)

	self.state = press.state
	self.set = function(change: Roots.WrapChange)
		Base.change(props, change)
		press.refresh()
	end
	self.destroy = function()
		press.destroy()
		for _, object in added do
			object:Destroy()
		end
	end
	return self
end

return wrap
