-- What a game may choose about a level. Only the seed is required.

export type Options = {
	seed: number,
	rooms: number?, -- how many, 8
	roomSize: NumberRange?, -- studs along each side, NumberRange.new(24, 36)
	loops: number?, -- 0 to 1: share of the possible extra links that are made, 0.25
	deadEnds: number?, -- 0 to 1: blind corridors, as a share of the rooms, 0.2
	themes: { string }?, -- names handed to your drawing functions, { "default" }
	height: number?, -- floor to ceiling, 14
	corridorWidth: number?, -- 8
	corridorLength: number?, -- the shortest, 14
	doorWidth: number?, -- 6
	doorHeight: number?, -- 9
}

export type Settings = {
	seed: number,
	rooms: number,
	roomSize: NumberRange,
	loops: number,
	deadEnds: number,
	themes: { string },
	height: number,
	corridorWidth: number,
	corridorLength: number,
	doorWidth: number,
	doorHeight: number,
}

local Options = {}

function Options.fill(options: Options): Settings
	local settings: Settings = {
		seed = options.seed,
		rooms = options.rooms or 8,
		roomSize = options.roomSize or NumberRange.new(24, 36),
		loops = options.loops or 0.25,
		deadEnds = options.deadEnds or 0.2,
		themes = options.themes or { "default" },
		height = options.height or 14,
		corridorWidth = options.corridorWidth or 8,
		corridorLength = options.corridorLength or 14,
		doorWidth = options.doorWidth or 6,
		doorHeight = options.doorHeight or 9,
	}
	assert(settings.seed % 1 == 0, "level: seed must be a whole number")
	assert(settings.rooms >= 1 and settings.rooms % 1 == 0, "level: rooms must be 1 or more")
	assert(settings.roomSize.Min >= 16, "level: rooms must be 16 studs or more")
	assert(settings.corridorWidth >= 6, "level: corridorWidth must be 6 or more")
	assert(settings.corridorWidth <= settings.roomSize.Min - 4, "level: corridorWidth is too wide for the rooms")
	assert(settings.corridorLength >= 8, "level: corridorLength must be 8 or more")
	assert(settings.doorWidth <= settings.corridorWidth, "level: doorWidth must fit in the corridor")
	assert(settings.doorHeight < settings.height, "level: doorHeight must be under height")
	assert(#settings.themes > 0, "level: themes must name at least one theme")
	return settings
end

return Options
