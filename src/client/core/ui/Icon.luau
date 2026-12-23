--!strict

-- Named icons from the Lucide set (MIT and ISC). Lucide has no crowbar, so a
-- pickaxe stands in for it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Lucide = require(ReplicatedStorage.Packages.Lucide)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

local NAMES = {
	scrap = "nut",
	cloth = "shirt",
	wood = "trees",
	wire = "cable",
	battery = "battery",
	water = "droplet",
	food = "utensils",
	medkit = "briefcase-medical",
	flashlight = "flashlight",
	crowbar = "pickaxe",
	wrench = "wrench",
	hammer = "hammer",
	key = "key-round",
	fuse = "plug",
	map = "map",
	backpack = "backpack",
	lock = "lock",
	warning = "triangle-alert",
	check = "check",
	cross = "x",
	arrow = "arrow-right",
	plus = "plus",
	gear = "cog",
	heart = "heart",
	stamina = "zap",
	eye = "eye",
	noise = "volume-2",
	elevator = "arrow-up-down",
	skull = "skull",
	clock = "clock",
	player = "user",
}

export type Name =
	"scrap"
	| "cloth"
	| "wood"
	| "wire"
	| "battery"
	| "water"
	| "food"
	| "medkit"
	| "flashlight"
	| "crowbar"
	| "wrench"
	| "hammer"
	| "key"
	| "fuse"
	| "map"
	| "backpack"
	| "lock"
	| "warning"
	| "check"
	| "cross"
	| "arrow"
	| "plus"
	| "gear"
	| "heart"
	| "stamina"
	| "eye"
	| "noise"
	| "elevator"
	| "skull"
	| "clock"
	| "player"

export type Options = {
	parent: Instance,
	name: Name,
	size: number?,
	color: Color3?,
}

return function(options: Options): ImageLabel
	local size = options.size or 24
	-- Twice the size picks the sharper sheet for anything large.
	local asset = Lucide.GetAsset(NAMES[options.name], size * 2)
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromOffset(size, size)
	image.Image = asset.Url
	image.ImageRectSize = asset.ImageRectSize
	image.ImageRectOffset = asset.ImageRectOffset
	image.ImageColor3 = options.color or Theme.text
	Base.place(image, options.parent)
	return image
end
