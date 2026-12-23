--!strict

-- Icons by name: the skin's, the ones a game adds, the kit's, then any Lucide name
-- (MIT and ISC). Lucide has no crowbar, so a pickaxe stands in for it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lucide = require(ReplicatedStorage.Packages.Lucide)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

local NAMES: { [string]: string } = {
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

local Icons = {}

local added: { [string]: Types.Icon } = {}

function Icons.add(icons: { [string]: Types.Icon })
	for name, icon in icons do
		added[name] = icon
	end
end

local function lucide(name: string, size: number): any
	-- Twice the size picks the sharper sheet for anything large.
	local ok, asset = pcall(Lucide.GetAsset, name :: any, size * 2)
	return if ok then asset else nil
end

local function plain(image: ImageLabel, icon: Types.IconImage)
	image.Image = icon.image
	image.ImageRectOffset = icon.offset or Vector2.zero
	image.ImageRectSize = icon.size or Vector2.zero
	image.ResampleMode = if icon.pixelated then Enum.ResamplerMode.Pixelated else Enum.ResamplerMode.Default
end

function Icons.draw(image: ImageLabel, icon: Types.Icon, skin: Types.Skin, size: number)
	local at = icon
	for _ = 1, 5 do
		if type(at) == "table" then
			plain(image, at)
			return
		elseif string.find(at, "://", 1, true) then
			plain(image, { image = at })
			return
		end
		local next = skin.icons[at] or added[at]
		if not next then
			break
		end
		at = next
	end
	local name = at :: string
	local asset = lucide(NAMES[name] or name, size)
	if not asset then
		task.spawn(error, `UI icon "{name}" does not exist; use a Lucide name, an asset id or UI.addIcons`)
		asset = lucide("circle-help", size)
	end
	if asset then
		plain(image, { image = asset.Url, offset = asset.ImageRectOffset, size = asset.ImageRectSize })
	end
end

-- An image for an icon inside another part.
function Icons.image(size: number): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromOffset(size, size)
	return image
end

return Icons
