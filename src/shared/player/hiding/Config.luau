--!strict

-- The hiding feature's options and their defaults.

local Look = require(script.Parent.Parent.Parent.core.ui.ButtonLook)

export type Options = {
	prompt: string?, -- the words on the prompt
	holdSeconds: number?, -- how long the prompt is held
	-- the prompt's key: E when absent, and F on a model that also opens
	key: Enum.KeyCode?,
	maxSeconds: number?, -- after this it puts you out; 0 is as long as you like
	cooldown: number?, -- seconds before the same player can hide again
	-- return false and why, and the player is told why
	canEnter: ((player: Player, spot: Model) -> (boolean, string?))?,
	fieldOfView: number?, -- of the view from inside
	turn: number?, -- degrees the player can look to each side from inside
	leave: Look.ButtonLook?, -- the button that gets you out
}

export type Settings = {
	prompt: string,
	holdSeconds: number,
	key: Enum.KeyCode?,
	maxSeconds: number,
	cooldown: number,
	canEnter: ((player: Player, spot: Model) -> (boolean, string?))?,
	fieldOfView: number,
	turn: number,
}

local Config = {}

function Config.settings(options: Options?): Settings
	local chosen: Options = options or {}
	return {
		prompt = chosen.prompt or "Hide",
		holdSeconds = chosen.holdSeconds or 0,
		key = chosen.key,
		maxSeconds = chosen.maxSeconds or 0,
		cooldown = chosen.cooldown or 0.5,
		canEnter = chosen.canEnter,
		fieldOfView = chosen.fieldOfView or 70,
		turn = chosen.turn or 40,
	}
end

return Config
