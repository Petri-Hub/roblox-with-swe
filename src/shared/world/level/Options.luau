-- What a game may choose about a level. Only the seed is required.

export type Options = {
	seed: number,
	rooms: number?, -- how many, 8
	roomSize: NumberRange?, -- studs along each side, NumberRange.new(20, 44)
	corridorLength: NumberRange?, -- NumberRange.new(8, 28)
	openings: number?, -- 0 to 1: how often a room opens straight into its neighbour, 0.3
	bends: number?, -- 0 to 1: how often a corridor turns a corner, 0.4
	loops: number?, -- extra ways round, as a share of the rooms, 0.25
	deadEnds: number?, -- blind corridors, as a share of the rooms, 0.2
	pillars: number?, -- 0 to 1: how often a large room has pillars, 0.6
	longHall: number?, -- studs: one blind corridor this long, straight into nothing, 0 for none
	themes: { string }?, -- names handed to your drawing functions, { "default" }
	height: number?, -- floor to ceiling, 14
	corridorWidth: number?, -- 8
	doorWidth: number?, -- 6
	doorHeight: number?, -- 9
}

export type Settings = {
	seed: number,
	rooms: number,
	roomSize: NumberRange,
	corridorLength: NumberRange,
	openings: number,
	bends: number,
	loops: number,
	deadEnds: number,
	pillars: number,
	longHall: number,
	themes: { string },
	height: number,
	corridorWidth: number,
	doorWidth: number,
	doorHeight: number,
}

local Options = {}

function Options.fill(options: Options): Settings
	local settings: Settings = {
		seed = options.seed,
		rooms = options.rooms or 8,
		roomSize = options.roomSize or NumberRange.new(20, 44),
		corridorLength = options.corridorLength or NumberRange.new(8, 28),
		openings = options.openings or 0.3,
		bends = options.bends or 0.4,
		loops = options.loops or 0.25,
		deadEnds = options.deadEnds or 0.2,
		pillars = options.pillars or 0.6,
		longHall = options.longHall or 0,
		themes = options.themes or { "default" },
		height = options.height or 14,
		corridorWidth = options.corridorWidth or 8,
		doorWidth = options.doorWidth or 6,
		doorHeight = options.doorHeight or 9,
	}
	assert(settings.seed % 1 == 0, "level: seed must be a whole number")
	assert(settings.rooms >= 1 and settings.rooms % 1 == 0, "level: rooms must be 1 or more")
	assert(settings.roomSize.Min >= 16, "level: rooms must be 16 studs or more")
	assert(settings.corridorLength.Min >= 8, "level: corridorLength must be 8 or more")
	assert(settings.corridorWidth >= 6, "level: corridorWidth must be 6 or more")
	assert(settings.corridorWidth <= settings.roomSize.Min - 4, "level: corridorWidth is too wide for the rooms")
	assert(settings.doorWidth <= settings.corridorWidth, "level: doorWidth must fit in the corridor")
	assert(settings.doorHeight < settings.height, "level: doorHeight must be under height")
	assert(#settings.themes > 0, "level: themes must name at least one theme")
	return settings
end

return Options
