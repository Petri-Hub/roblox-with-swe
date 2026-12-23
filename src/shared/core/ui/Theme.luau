--!strict

-- The whole look of the interface. Change this file to restyle every screen,
-- window, HUD and toast at once. Sizes are logical pixels: a phone draws them as
-- they are and a larger screen draws them up to 1.5 times bigger.

local Theme = {}

-- Surfaces, darkest first.
Theme.background = Color3.fromRGB(21, 24, 23)
Theme.panel = Color3.fromRGB(42, 47, 45)
Theme.raised = Color3.fromRGB(66, 72, 66)
Theme.line = Color3.fromRGB(96, 101, 90)

Theme.text = Color3.fromRGB(240, 234, 218)
Theme.muted = Color3.fromRGB(180, 178, 162)
Theme.accent = Color3.fromRGB(226, 160, 62)
Theme.ink = Color3.fromRGB(27, 20, 8) -- text on the accent color
Theme.good = Color3.fromRGB(134, 190, 112)
Theme.bad = Color3.fromRGB(226, 104, 88)
Theme.danger = Color3.fromRGB(128, 44, 38)

Theme.heading = Enum.Font.Oswald
Theme.body = Enum.Font.GothamMedium
Theme.strong = Enum.Font.GothamBold

Theme.small = 14
Theme.normal = 16
Theme.title = 26

Theme.gap = 8
Theme.pad = 14
Theme.radius = 4
Theme.touch = 46 -- the height of anything you tap

Theme.sounds = {
	click = "rbxassetid://84213941977708",
	deny = "rbxassetid://108297763044417",
	open = "rbxassetid://83527234876475",
	close = "rbxassetid://108777533005777",
	good = "rbxassetid://135288702041163",
} :: { [string]: string }

return Theme
