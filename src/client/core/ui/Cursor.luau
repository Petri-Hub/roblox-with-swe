--!strict

-- A keyboard and gamepad cursor over the buttons of the open screen or window. The
-- skin's `focused` look draws it.

export type Control = {
	focus: (focused: boolean) -> (),
	press: () -> (),
	clickable: () -> boolean,
}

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

local controls: { [GuiButton]: Control } = {}
local selected: GuiButton? = nil

function Cursor.add(button: GuiButton, control: Control)
	controls[button] = control
end

function Cursor.remove(button: GuiButton)
	controls[button] = nil
	if selected == button then
		selected = nil
	end
end

function Cursor.clear()
	local control = if selected then controls[selected] else nil
	selected = nil
	if control then
		control.focus(false)
	end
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

local function usable(within: Instance, gui: Instance): { GuiButton }
	local found: { GuiButton } = {}
	for _, object in within:GetDescendants() do
		if object:IsA("GuiButton") and controls[object] and controls[object].clickable() and shown(object, gui) then
			table.insert(found, object)
		end
	end
	return found
end

-- The nearest button that way; the first one of the body when none is selected.
function Cursor.move(gui: Instance, key: Enum.KeyCode)
	local direction = Cursor.directions[key]
	if not direction then
		return
	end
	local from = if selected and shown(selected, gui) then selected else nil
	local best: GuiButton? = nil
	if not from then
		local body = gui:FindFirstChild("Body", true)
		best = if body then usable(body, gui)[1] else nil
		best = best or usable(gui, gui)[1]
	else
		local score = math.huge
		for _, object in usable(gui, gui) do
			local offset = centre(object) - centre(from)
			local along = offset:Dot(direction)
			local across = math.abs(offset.X * direction.Y - offset.Y * direction.X)
			if along > 4 and along + across * 2.5 < score then
				best, score = object, along + across * 2.5
			end
		end
	end
	if best then
		Cursor.clear()
		selected = best
		controls[best].focus(true)
	end
end

function Cursor.press()
	local control = if selected then controls[selected] else nil
	if control then
		control.press()
	end
end

return Cursor
