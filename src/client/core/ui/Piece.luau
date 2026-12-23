--!strict

-- A place inside a part that a game's function fills. It runs once, and again only
-- when `set` gives a new function.

local Base = require(script.Parent.Base)

export type Piece = { frame: Frame, set: (fill: any) -> () }

local Piece = {}

local function make(frame: Frame): Piece
	local filled: any = nil
	frame.Visible = false
	return {
		frame = frame,
		set = function(fill: any)
			frame.Visible = not not fill
			if fill == filled then
				return
			end
			filled = fill
			Base.clear(frame)
			if fill then
				task.spawn(fill, frame)
			end
		end,
	}
end

-- As wide as what goes in, so that needs offset sizes.
function Piece.beside(parent: Instance, name: string, at: number): Piece
	local frame = Base.frame(parent, name)
	frame.LayoutOrder = at
	frame.AutomaticSize = Enum.AutomaticSize.XY
	Base.stack(frame, Enum.FillDirection.Horizontal, 4)
	return make(frame)
end

-- The full width, as tall as what goes in.
function Piece.across(parent: Instance, name: string, at: number): Piece
	local frame = Base.frame(parent, name)
	frame.LayoutOrder = at
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	Base.stack(frame, Enum.FillDirection.Vertical, 4)
	return make(frame)
end

return Piece
