--!strict

-- From what the input says to the state of a button and the events that happened.

local Types = require(script.Parent.Types)

export type Input = {
	over: boolean, -- the pointer is on it
	down: boolean, -- it is held by a pointer or a key
	focused: boolean, -- the keyboard or gamepad cursor is on it
	selected: boolean,
	disabled: boolean,
}
export type Event = "hover" | "focus" | "press" | "release" | "blur" | "leave"

local States = {}

States.rest = table.freeze({
	hover = false,
	pressed = false,
	focused = false,
	selected = false,
	disabled = false,
}) :: Types.State

-- Hover and focus happen while disabled; a press doesn't.
function States.next(before: Types.State, input: Input): (Types.State, { Event })
	local after: Types.State = {
		hover = input.over,
		pressed = input.down and not input.disabled,
		focused = input.focused,
		selected = input.selected,
		disabled = input.disabled,
	}
	local events: { Event } = {}
	local function when(happened: boolean, event: Event)
		if happened then
			table.insert(events, event)
		end
	end
	when(after.hover and not before.hover, "hover")
	when(after.focused and not before.focused, "focus")
	when(after.pressed and not before.pressed, "press")
	when(before.pressed and not after.pressed, "release")
	when(before.focused and not after.focused, "blur")
	when(before.hover and not after.hover, "leave")
	return after, events
end

return States
