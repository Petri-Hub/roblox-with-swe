--!strict

-- The game's own look. Change it here: every screen, window, HUD and toast follows.

local UI = require(script.Parent.ui)

UI.setSkin(UI.skin({
	name = "Game",
	tokens = {
		-- accent = Color3.fromRGB(226, 160, 62),
		-- ink = Color3.fromRGB(27, 20, 8), -- text on the accent color
		-- background = Color3.fromRGB(21, 24, 23),
		-- panel = Color3.fromRGB(42, 47, 45),
		-- raised = Color3.fromRGB(66, 72, 66),
		-- line = Color3.fromRGB(96, 101, 90),
		-- text = Color3.fromRGB(240, 234, 218),
		-- muted = Color3.fromRGB(180, 178, 162),
		-- good = Color3.fromRGB(134, 190, 112),
		-- bad = Color3.fromRGB(226, 104, 88),
		-- danger = Color3.fromRGB(128, 44, 38),
		-- heading = Font.fromEnum(Enum.Font.Oswald),
		-- body = Font.fromEnum(Enum.Font.GothamMedium),
		-- strong = Font.fromEnum(Enum.Font.GothamBold),
		-- small = 14,
		-- normal = 16,
		-- title = 26,
		-- gap = 8,
		-- pad = 14,
		-- radius = 4,
		-- touch = 46, -- the height of anything you tap, 44 at least
	},
}))

return {}
