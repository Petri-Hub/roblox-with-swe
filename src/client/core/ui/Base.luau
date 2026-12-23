--!strict

-- The few instance helpers every part is made of. Parts stack top to bottom in
-- creation order, so a game never positions them by hand.

local Base = {}

local order = 0

-- Puts an object after everything made before it, then parents it.
function Base.place(object: GuiObject, parent: Instance, at: number?)
	order += 1
	object.LayoutOrder = at or order
	object.Parent = parent
end

function Base.frame(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	Base.place(frame, parent)
	return frame
end

function Base.label(parent: Instance, name: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	Base.place(label, parent)
	return label
end

-- A button that draws nothing itself: a Box or the game draws it.
function Base.button(name: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Selectable = false
	return button
end

function Base.pad(parent: GuiObject, x: number, y: number): UIPadding
	local padding = parent:FindFirstChildOfClass("UIPadding") or Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, x)
	padding.PaddingRight = UDim.new(0, x)
	padding.PaddingTop = UDim.new(0, y)
	padding.PaddingBottom = UDim.new(0, y)
	padding.Parent = parent
	return padding
end

function Base.stack(parent: GuiObject, direction: Enum.FillDirection, gap: number): UIListLayout
	local layout = parent:FindFirstChildOfClass("UIListLayout") or Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	if direction == Enum.FillDirection.Horizontal then
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	layout.Parent = parent
	return layout
end

-- Takes whatever room its siblings leave in a stack.
function Base.fill(object: GuiObject)
	local flex = Instance.new("UIFlexItem")
	flex.FlexMode = Enum.UIFlexMode.Fill
	flex.Parent = object
end

function Base.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function Base.onDestroy(instance: Instance, undo: () -> ())
	instance.Destroying:Connect(undo)
end

-- Writes what `set` was given into the options. `false` stays, and means none.
function Base.change(props: any, change: any)
	for name, value in change do
		props[name] = value
	end
end

-- Runs a game's function so that one that fails or waits can't block the kit.
function Base.call(handler: any, ...: any)
	if handler then
		task.spawn(handler, ...)
	end
end

return Base
