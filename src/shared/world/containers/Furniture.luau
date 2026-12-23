-- What a piece of furniture that opens is, as data. The origin is on the floor at the
-- middle of its footprint, and its front (the side a player uses) faces -Z, so
-- `CFrame.lookAt(spot, spot + wayIntoTheRoom)` places it.

export type Block = {
	at: Vector3, -- centre
	size: Vector3,
	color: Color3,
	material: Enum.Material,
}

export type Mover = {
	parts: { Block },
	slide: Vector3?, -- a drawer: the offset when open
	hinge: { at: Vector3, angle: number, axis: Vector3? }?, -- a door or a lid
}

export type Furniture = {
	name: string, -- shown on the prompt
	size: Vector3, -- footprint and height, closed
	parts: { Block }, -- what stands still
	movers: { Mover },
	loot: Vector3, -- where an item rests (its bottom)
	lootMover: number?, -- the mover that carries the item with it
	sound: ("wood" | "metal")?,
	seconds: number?,
	openText: string?,
	closeText: string?,
}

-- Every field has a default.
export type Look = {
	name: string?,
	width: number?,
	height: number?,
	depth: number?,
	color: Color3?,
	trim: Color3?, -- fronts and handles
	material: Enum.Material?,
}

local Furniture = {}

function Furniture.block(
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material
): Block
	return { at = Vector3.new(x, y, z), size = Vector3.new(sx, sy, sz), color = color, material = material }
end

-- Where the prompt hangs: in front of everything that slides out, so that an open
-- drawer never hides it.
function Furniture.prompt(furniture: Furniture): Vector3
	local out = 0.5
	for _, mover in furniture.movers do
		if mover.slide then
			out = math.max(out, mover.slide.Magnitude + 0.4)
		end
	end
	local y = math.clamp(furniture.loot.Y + 0.5, 2.5, 4)
	return Vector3.new(0, y, -furniture.size.Z / 2 - out)
end

return Furniture
