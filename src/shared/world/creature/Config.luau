--!strict

-- A creature's numbers. Everything is optional in `Options`; `settings` fills the rest.

export type Sight = {
	range: number, -- studs
	angle: number, -- degrees, the whole cone
	crouch: number, -- share of the range at which a crouching player is seen
	near: number, -- seconds in view before it gives chase, up close
	far: number, -- and at the edge of its range
}

export type Settings = {
	sight: Sight,
	noises: { [string]: number }, -- how far each noise carries, in studs; the louder wins
	muffle: number, -- share of that distance left behind a wall
	reach: number, -- catches from here while chasing
	touch: number, -- and from here whatever it is doing
	eyeHeight: number,
	turnRate: number, -- radians per second
	loseAfter: number, -- seconds unseen that still count as seeing
	searchSeconds: number,
	lingerSeconds: number, -- at a noise before going back
	pauseSeconds: number, -- at each patrol point
	catchPause: number, -- stands over a catch this long
	grace: number, -- nobody can be sensed or caught this long after spawning
}

export type SightOptions = { range: number?, angle: number?, crouch: number?, near: number?, far: number? }

export type Options = {
	sight: SightOptions?,
	noises: { [string]: number }?, -- added to the defaults, or replacing them by name
	muffle: number?,
	reach: number?,
	touch: number?,
	eyeHeight: number?,
	turnRate: number?,
	loseAfter: number?,
	searchSeconds: number?,
	lingerSeconds: number?,
	pauseSeconds: number?,
	catchPause: number?,
	grace: number?,
}

local Config = {}

function Config.settings(options: Options?): Settings
	local chosen: Options = options or {}
	local sight: SightOptions = chosen.sight or {}
	local noises: { [string]: number } = { walk = 20, sprint = 55, crouch = 4, thrown = 70 }
	for kind, distance in chosen.noises or {} do
		noises[kind] = distance
	end
	return {
		sight = {
			range = sight.range or 46,
			angle = sight.angle or 90,
			crouch = sight.crouch or 0.7,
			near = sight.near or 0.2,
			far = sight.far or 0.9,
		},
		noises = noises,
		muffle = chosen.muffle or 0.6,
		reach = chosen.reach or 4.5,
		touch = chosen.touch or 3,
		eyeHeight = chosen.eyeHeight or 6,
		turnRate = chosen.turnRate or 7,
		loseAfter = chosen.loseAfter or 0.8,
		searchSeconds = chosen.searchSeconds or 14,
		lingerSeconds = chosen.lingerSeconds or 3,
		pauseSeconds = chosen.pauseSeconds or 1.2,
		catchPause = chosen.catchPause or 3,
		grace = chosen.grace or 30,
	}
end

return Config
