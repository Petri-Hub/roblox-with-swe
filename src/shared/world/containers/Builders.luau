-- Four examples of furniture that opens. Copy one to make your own.

local Furniture = require(script.Parent.Furniture)

local block = Furniture.block
local METAL = Enum.Material.Metal
local BRASS = Color3.fromRGB(180, 150, 80)
local DARK = Color3.fromRGB(38, 40, 42)

local Builders = {}

local function shade(color: Color3, factor: number): Color3
	return Color3.new(math.min(color.R * factor, 1), math.min(color.G * factor, 1), math.min(color.B * factor, 1))
end

-- A tray that slides out: front, handle, floor and two sides.
local function drawer(
	x: number,
	y: number,
	front: number,
	w: number,
	h: number,
	deep: number,
	color: Color3,
	handle: Color3,
	material: Enum.Material
): Furniture.Mover
	local middle = front + 0.1 + deep / 2
	return {
		slide = Vector3.new(0, 0, -deep * 0.8),
		parts = {
			block(x, y, front, w, h, 0.2, color, material),
			block(x, y + h * 0.15, front - 0.175, w * 0.35, 0.15, 0.15, handle, METAL),
			block(x, y - h / 2 + 0.15, middle, w - 0.2, 0.1, deep, color, material),
			block(x - w / 2 + 0.15, y - h * 0.15, middle, 0.1, h * 0.55, deep, color, material),
			block(x + w / 2 - 0.15, y - h * 0.15, middle, 0.1, h * 0.55, deep, color, material),
		},
	}
end

-- A desk with one drawer on the right.
function Builders.desk(look: Furniture.Look?): Furniture.Furniture
	local o: Furniture.Look = look or {}
	local w, h, d = o.width or 6, o.height or 3.2, o.depth or 3
	local color = o.color or Color3.fromRGB(108, 76, 50)
	local trim = o.trim or shade(color, 0.75)
	local material = o.material or Enum.Material.Wood
	local box = 2.4 -- width of the drawer's side
	local x = -w / 2 + box / 2 + 0.2 -- -X is on the right of someone at the front
	local tall = 0.9
	local y = h - 0.3 - tall / 2 - 0.05
	return {
		name = o.name or "Desk",
		size = Vector3.new(w, h, d),
		parts = {
			block(0, h - 0.15, 0, w, 0.3, d, color, material),
			block(w / 2 - 0.15, (h - 0.3) / 2, 0, 0.3, h - 0.3, d - 0.2, trim, material),
			block(x - box / 2 - 0.05, (h - 0.3) / 2, 0.1, 0.1, h - 0.3, d - 0.4, trim, material),
			block(x + box / 2 + 0.05, (h - 0.3) / 2, 0.1, 0.1, h - 0.3, d - 0.4, trim, material),
			block(x, (h - 0.3 - tall - 0.1) / 2, 0.05, box, h - 0.3 - tall - 0.1, d - 0.5, trim, material),
			block(x, (h - 0.3) / 2, d / 2 - 0.15, box, h - 0.3, 0.1, trim, material),
		},
		movers = { drawer(x, y, -d / 2 + 0.2, box - 0.1, tall, d - 0.7, color, BRASS, material) },
		loot = Vector3.new(x, y - tall / 2 + 0.2, -0.1),
		lootMover = 1,
		sound = "wood",
	}
end

-- A filing cabinet: three drawers, the top one opens.
function Builders.cabinet(look: Furniture.Look?): Furniture.Furniture
	local o: Furniture.Look = look or {}
	local w, h, d = o.width or 2.6, o.height or 5.2, o.depth or 2.8
	local color = o.color or Color3.fromRGB(118, 124, 122)
	local trim = o.trim or shade(color, 1.15)
	local material = o.material or METAL
	local row = (h - 0.4) / 3
	local front = -d / 2 + 0.1
	local parts = {
		block(0, h / 2, d / 2 - 0.1, w, h, 0.2, color, material),
		block(-w / 2 + 0.1, h / 2, 0, 0.2, h, d - 0.4, color, material),
		block(w / 2 - 0.1, h / 2, 0, 0.2, h, d - 0.4, color, material),
		block(0, h - 0.1, 0, w - 0.4, 0.2, d - 0.4, color, material),
		block(0, 0.1, 0, w - 0.4, 0.2, d - 0.4, color, material),
	}
	for index = 0, 1 do
		local y = 0.2 + row * (index + 0.5)
		table.insert(parts, block(0, y, front, w - 0.5, row - 0.1, 0.2, trim, material))
		table.insert(parts, block(0, y + row * 0.15, front - 0.175, w * 0.35, 0.15, 0.15, DARK, METAL))
	end
	local y = 0.2 + row * 2.5
	return {
		name = o.name or "Filing cabinet",
		size = Vector3.new(w, h, d),
		parts = parts,
		movers = { drawer(0, y, front, w - 0.5, row - 0.1, d - 0.8, trim, DARK, material) },
		loot = Vector3.new(0, y - row / 2 + 0.25, -0.2),
		lootMover = 1,
		sound = "metal",
	}
end

-- Back, sides, top, bottom and one shelf, open at the front.
local function carcass(w: number, h: number, d: number, shelf: number, color: Color3, material: Enum.Material)
	local inner = d - 0.4 -- the doors take the front 0.2, the back 0.2
	return {
		block(0, h / 2, d / 2 - 0.1, w, h, 0.2, color, material),
		block(-w / 2 + 0.1, h / 2, 0, 0.2, h, inner, color, material),
		block(w / 2 - 0.1, h / 2, 0, 0.2, h, inner, color, material),
		block(0, h - 0.1, 0, w - 0.4, 0.2, inner, color, material),
		block(0, 0.15, 0, w - 0.4, 0.3, inner, color, material),
		block(0, shelf, 0, w - 0.4, 0.2, inner, color, material),
	}
end

-- A door over `x`, hinged on its -X edge (side -1) or its +X edge (side 1).
local function door(
	x: number,
	w: number,
	h: number,
	d: number,
	side: number,
	color: Color3,
	material: Enum.Material
): Furniture.Mover
	return {
		hinge = { at = Vector3.new(x + side * w / 2, 0, -d / 2), angle = -side * 100 },
		parts = {
			block(x, h / 2, -d / 2 + 0.1, w - 0.05, h - 0.05, 0.2, color, material),
			block(x - side * (w / 2 - 0.35), h * 0.55, -d / 2 - 0.1, 0.2, 0.8, 0.2, DARK, METAL),
		},
	}
end

-- A tall locker with one door.
function Builders.locker(look: Furniture.Look?): Furniture.Furniture
	local o: Furniture.Look = look or {}
	local w, h, d = o.width or 3, o.height or 7.5, o.depth or 2.4
	local color = o.color or Color3.fromRGB(70, 96, 100)
	local material = o.material or METAL
	local shelf = h * 0.45
	return {
		name = o.name or "Locker",
		size = Vector3.new(w, h, d),
		parts = carcass(w, h, d, shelf, color, material),
		movers = { door(0, w, h, d, 1, o.trim or shade(color, 1.15), material) },
		loot = Vector3.new(0, shelf + 0.1, 0),
		sound = "metal",
	}
end

-- A cupboard with two doors.
function Builders.cupboard(look: Furniture.Look?): Furniture.Furniture
	local o: Furniture.Look = look or {}
	local w, h, d = o.width or 5, o.height or 6, o.depth or 2.2
	local color = o.color or Color3.fromRGB(108, 76, 50)
	local trim = o.trim or shade(color, 0.75)
	local material = o.material or Enum.Material.Wood
	local shelf = h * 0.45
	return {
		name = o.name or "Cupboard",
		size = Vector3.new(w, h, d),
		parts = carcass(w, h, d, shelf, color, material),
		movers = {
			door(-w / 4, w / 2, h, d, -1, trim, material),
			door(w / 4, w / 2, h, d, 1, trim, material),
		},
		loot = Vector3.new(0, shelf + 0.1, 0),
		sound = "wood",
	}
end

return Builders
