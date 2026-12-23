--!strict

-- A keyboard and gamepad cursor over the buttons of the open screen or window.

local Cursor = {}

Cursor.directions = {
	[Enum.KeyCode.W] = Vector2.new(0, -1),
	[Enum.KeyCode.Up] = Vector2.new(0, -1),
	[Enum.KeyCode.DPadUp] = Vector2.new(0, -1),
	[Enum.KeyCode.S] = Vector2.new(0, 1),
	[Enum.KeyCode.Down] = Vector2.new(0, 1),
	[Enum.KeyCode.DPadDown] = Vector2.new(0, 1),
	[Enum.KeyCode.A] = Vector2.new(-1, 0),
	[Enum.KeyCode.Left] = Vector2.new(-1, 0),
	[Enum.KeyCode.DPadLeft] = Vector2.new(-1, 0),
	[Enum.KeyCode.D] = Vector2.new(1, 0),
	[Enum.KeyCode.Right] = Vector2.new(1, 0),
	[Enum.KeyCode.DPadRight] = Vector2.new(1, 0),
}

local selected: GuiButton? = nil
local ring: Frame? = nil
local press: ((button: GuiButton) -> ())? = nil

-- Button.luau says what pressing does; taking it here avoids a require loop.
function Cursor.onPress(handler: (button: GuiButton) -> ())
	press = handler
end

local function shown(object: Instance, gui: Instance): boolean
	local at: Instance? = object
	while at and at ~= gui do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return at == gui
end

local function centre(button: GuiButton): Vector2
	return button.AbsolutePosition + button.AbsoluteSize / 2
end

local function choose(button: GuiButton)
	Cursor.clear()
	selected = button
	local overlay = Instance.new("Frame")
	overlay.Name = "Cursor"
	overlay.BackgroundColor3 = Color3.new(1, 1, 1)
	overlay.BackgroundTransparency = 0.88
	overlay.BorderSizePixel = 0
	overlay.Size = UDim2.fromScale(1, 1)
	-- Cover the padding too, or only the words light up.
	local pad = button:FindFirstChildOfClass("UIPadding")
	if pad then
		overlay.Position = UDim2.fromOffset(-pad.PaddingLeft.Offset, -pad.PaddingTop.Offset)
		overlay.Size = UDim2.new(
			1,
			pad.PaddingLeft.Offset + pad.PaddingRight.Offset,
			1,
			pad.PaddingTop.Offset + pad.PaddingBottom.Offset
		)
	end
	overlay.ZIndex = 10
	overlay.Parent = button
	ring = overlay
end

-- The nearest button that way; the first one when none is selected.
function Cursor.move(gui: Instance, key: Enum.KeyCode)
	local direction = Cursor.directions[key]
	if not direction then
		return
	end
	local from = if selected and shown(selected, gui) then selected else nil
	local best: GuiButton? = nil
	local score = math.huge
	for _, object in gui:GetDescendants() do
		if object:IsA("GuiButton") and shown(object, gui) then
			if not from then
				best = best or object
			else
				local offset = centre(object) - centre(from)
				local along = offset:Dot(direction)
				local across = math.abs(offset.X * direction.Y - offset.Y * direction.X)
				if along > 4 and along + across * 2.5 < score then
					best, score = object, along + across * 2.5
				end
			end
		end
	end
	if best then
		choose(best)
	end
end

function Cursor.press()
	if selected and selected.Parent and press then
		press(selected)
	end
end

function Cursor.clear()
	if ring then
		ring:Destroy()
	end
	ring, selected = nil, nil
end

return Cursor
