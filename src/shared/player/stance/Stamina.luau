--!strict

-- Stamina and what it allows. Pure rules: the server steps it once a frame.

export type Rules = {
	max: number,
	drain: number, -- per second of sprinting
	recover: number, -- per second of rest
	recoverDelay: number, -- seconds of rest before it comes back
	resume: number, -- after running dry, sprinting needs this much again
}

export type Body = { stamina: number, exhausted: boolean, rest: number }

export type Gait = "still" | "walk" | "sprint" | "crouch"

export type Input = {
	sprint: boolean, -- the player wants to
	crouch: boolean,
	moving: boolean,
}

local Stamina = {}

function Stamina.new(rules: Rules): Body
	return { stamina = rules.max, exhausted = false, rest = 0 }
end

-- Advances stamina and says how the player is moving now. Crouching wins over sprinting.
function Stamina.step(body: Body, rules: Rules, dt: number, input: Input): Gait
	local sprinting = input.sprint and input.moving and not input.crouch and not body.exhausted and body.stamina > 0
	if sprinting then
		body.stamina = math.max(0, body.stamina - rules.drain * dt)
		body.rest = 0
		if body.stamina <= 0 then
			body.exhausted = true
		end
		return "sprint"
	end
	body.rest += dt
	if body.rest >= rules.recoverDelay then
		body.stamina = math.min(rules.max, body.stamina + rules.recover * dt)
	end
	if body.stamina >= math.min(rules.resume, rules.max) then
		body.exhausted = false
	end
	if not input.moving then
		return "still"
	end
	return if input.crouch then "crouch" else "walk"
end

return Stamina
