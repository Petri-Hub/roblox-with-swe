--!strict

-- The one place that turns input into states and events: a mouse, a finger and
-- the keyboard cursor alike. Buttons, rows, slots, tabs and `wrap` all use it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Base = require(script.Parent.Base)
local Cursor = require(script.Parent.Cursor)
local Sound = require(script.Parent.Sound)
local Toast = require(script.Parent.Toast)
local States = require(ReplicatedStorage.Shared.core.ui.States)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

export type Press = {
	state: () -> Types.State,
	refresh: () -> (), -- after the options changed
	click: () -> (), -- what a tap does, for a key bound to the part
	destroy: () -> (),
}

local HANDLERS = {
	hover = "onHover",
	focus = "onFocus",
	press = "onPress",
	release = "onRelease",
	blur = "onBlur",
	leave = "onLeave",
}

local Press = {}

local live: { [GuiButton]: (closing: boolean) -> () } = {}

-- `props` is the part's options, read each time, so a `set` takes effect at once.
function Press.attach(button: GuiButton, self: any, props: any, paint: (state: Types.State) -> ()): Press
	local state = States.rest
	local focused, keyed, closing, gone = false, false, false, false

	local function update()
		if gone then
			return
		end
		local at = button.GuiState
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		-- Without `onClick` a row still hovers, and is never pressed.
		local clickable = props.onClick
		local after, events = States.next(state, {
			over = not closing and not touch and (at == Enum.GuiState.Hover or at == Enum.GuiState.Press),
			down = not closing and not not clickable and (keyed or at == Enum.GuiState.Press),
			focused = not closing and focused,
			selected = props.selected == true,
			disabled = not not props.disabled,
		})
		state = after
		paint(state)
		for _, event in events do
			if event == "hover" then
				Sound.play(button, "hover")
			end
			Base.call(props[HANDLERS[event]], self)
		end
	end

	local function click()
		if not props.onClick then
			return
		end
		if props.disabled then
			Sound.play(button, "deny")
			Toast({ text = props.disabled, good = false, silent = true })
			Base.call(props.onDeny, self)
			return
		end
		if props.sound then
			Sound.id(props.sound)
		elseif props.sound ~= false then
			Sound.play(button, props.cue or "click")
		end
		Base.call(props.onClick, self)
	end

	local connections = {
		button:GetPropertyChangedSignal("GuiState"):Connect(update),
		button.Activated:Connect(click),
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(update),
	}

	local function destroy()
		gone = true
		for _, connection in connections do
			connection:Disconnect()
		end
		live[button] = nil
		Cursor.remove(button)
	end

	Cursor.add(button, {
		focus = function(on: boolean)
			focused = on
			update()
		end,
		press = function()
			keyed = true
			update()
			click()
			task.delay(0.1, function()
				keyed = false
				update()
			end)
		end,
		clickable = function()
			return not not props.onClick
		end,
	})
	live[button] = function(on: boolean)
		closing = on
		if on then
			focused, keyed = false, false
		end
		update()
		closing = false
	end
	Base.onDestroy(button, destroy)
	update()

	return {
		state = function()
			return state
		end,
		refresh = update,
		click = click,
		destroy = destroy,
	}
end

-- A screen or window closed: every button in it is left, so `onLeave` follows `onHover`.
function Press.release(gui: Instance)
	for button, close in table.clone(live) do
		if button:IsDescendantOf(gui) then
			close(true)
		end
	end
end

return Press
