--!strict

-- How looks add up. Later styles win, field by field; then the states apply.

local Types = require(script.Parent.Types)

type Fields = { [string]: any }

local ORDER = { "selected", "hover", "focused", "pressed", "disabled" } -- later ones win
local STATES: { [string]: boolean } = { selected = true, hover = true, focused = true, pressed = true, disabled = true }
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()

local Looks = {}

-- One style out of several. The inputs stay as they were.
function Looks.merge(styles: { any }): Types.Style
	local merged: Fields = {}
	for _, style in styles do
		for name, value in style :: Fields do
			if STATES[name] then
				local look: Fields = merged[name] and table.clone(merged[name]) or {}
				for field, part in value :: Fields do
					look[field] = part
				end
				merged[name] = look
			else
				merged[name] = value
			end
		end
	end
	return merged :: any
end

-- What to draw for a style in a state.
function Looks.resolve(style: Types.Style, state: Types.State): Types.Look
	local source = style :: any
	local look: Fields = {}
	for name, value in source :: Fields do
		if not STATES[name] and name ~= "decorate" then
			look[name] = value
		end
	end
	for _, name in ORDER do
		if (state :: any)[name] and source[name] then
			for field, value in source[name] :: Fields do
				look[field] = value
			end
		end
	end
	local amount: number? = look.lighten
	if amount and look.fill then
		local fill = look.fill :: any
		look.fill = fill:Lerp(if amount > 0 then WHITE else BLACK, math.abs(amount))
	end
	look.lighten = nil
	return look :: any
end

return Looks
