--!strict

-- `onHover` and `onLeave` for parts that nothing presses.

local UserInputService = game:GetService("UserInputService")

local Base = require(script.Parent.Base)

local Hover = {}

function Hover.watch(object: GuiObject, self: any, props: any)
	local over = false
	object:GetPropertyChangedSignal("GuiState"):Connect(function()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local now = not touch and object.GuiState ~= Enum.GuiState.Idle
		if now ~= over then
			over = now
			Base.call(if now then props.onHover else props.onLeave, self)
		end
	end)
end

return Hover
