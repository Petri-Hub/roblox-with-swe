-- What the next press of the prompt does: open, then take what is inside, then close.

export type Step = "open" | "take" | "close"

local Steps = {}

function Steps.next(open: boolean, holdsItem: boolean): Step
	if not open then
		return "open"
	end
	return if holdsItem then "take" else "close"
end

return Steps
