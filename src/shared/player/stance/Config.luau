--!strict

-- The stance feature's options and their defaults.

local Look = require(script.Parent.Parent.Parent.core.ui.ButtonLook)
local Stamina = require(script.Parent.Stamina)

export type Ability = "sprint" | "crouch"

export type SpeedOptions = { walk: number?, sprint: number?, crouch: number? }

export type StaminaOptions = {
	max: number?,
	drain: number?,
	recover: number?,
	recoverDelay: number?,
	resume: number?,
}

export type Buttons = { sprint: Look.ButtonLook?, crouch: Look.ButtonLook? }

export type Options = {
	speeds: SpeedOptions?,
	stamina: StaminaOptions?,
	sprint: boolean?, -- false turns sprinting off for everyone
	crouch: boolean?,
	stepSeconds: number?, -- how often `onStep` fires while moving
	buttons: Buttons?,
}

export type Settings = {
	speeds: { walk: number, sprint: number, crouch: number },
	stamina: Stamina.Rules,
	sprint: boolean,
	crouch: boolean,
	stepSeconds: number,
}

local Config = {}

function Config.settings(options: Options?): Settings
	local chosen: Options = options or {}
	local speeds: SpeedOptions = chosen.speeds or {}
	local stamina: StaminaOptions = chosen.stamina or {}
	return {
		speeds = {
			walk = speeds.walk or 11,
			sprint = speeds.sprint or 19,
			crouch = speeds.crouch or 6,
		},
		stamina = {
			max = stamina.max or 100,
			drain = stamina.drain or 18,
			recover = stamina.recover or 13,
			recoverDelay = stamina.recoverDelay or 1,
			resume = stamina.resume or 25,
		},
		sprint = chosen.sprint ~= false,
		crouch = chosen.crouch ~= false,
		stepSeconds = chosen.stepSeconds or 0.4,
	}
end

return Config
