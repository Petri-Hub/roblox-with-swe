--!strict

-- A ready style: flat walls, floor and ceiling, door frames and ceiling lamps.
-- Take it, then replace any function, or add `furnish`.

local Types = require(script.Parent.Style)

export type Look = {
	wall: Color3?,
	wallMaterial: Enum.Material?,
	floor: Color3?,
	floorMaterial: Enum.Material?,
	ceiling: Color3?,
	ceilingMaterial: Enum.Material?,
	trim: Color3?, -- door frames
	light: Color3?,
	brightness: number?, -- 1
	range: number?, -- 24
}

local Plain = {}

local function part(parent: Instance, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material): Part
	local made = Instance.new("Part")
	made.Anchored = true
	made.Size = size
	made.CFrame = cframe
	made.Color = color
	made.Material = material
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.CanTouch = false
	made.Parent = parent
	return made
end

function Plain.style(look: Look): Types.Style
	local wall = look.wall or Color3.fromRGB(188, 184, 170)
	local trim = look.trim or Color3.fromRGB(84, 70, 52)
	local light = look.light or Color3.fromRGB(255, 236, 200)
	return {
		wall = function(data: Types.Slab, parent: Instance)
			part(parent, data.cframe, data.size, wall, look.wallMaterial or Enum.Material.SmoothPlastic)
		end,
		pillar = function(data: Types.Slab, parent: Instance)
			part(parent, data.cframe, data.size, wall, look.wallMaterial or Enum.Material.SmoothPlastic)
		end,
		floor = function(data: Types.Slab, parent: Instance)
			local color = look.floor or Color3.fromRGB(110, 100, 86)
			part(parent, data.cframe, data.size, color, look.floorMaterial or Enum.Material.WoodPlanks)
		end,
		ceiling = function(data: Types.Slab, parent: Instance)
			local color = look.ceiling or Color3.fromRGB(200, 198, 190)
			part(parent, data.cframe, data.size, color, look.ceilingMaterial or Enum.Material.SmoothPlastic)
		end,
		door = function(data: Types.Door, parent: Instance)
			-- A frame standing just outside the opening's sides, a little proud of the wall.
			local half, height = data.width / 2, data.height
			for _, side in { -1, 1 } do
				local at = data.cframe * CFrame.new(side * (half - 0.15), height / 2, 0)
				part(parent, at, Vector3.new(0.3, height, data.depth + 0.3), trim, Enum.Material.Wood)
			end
			local top = data.cframe * CFrame.new(0, height - 0.15, 0)
			part(parent, top, Vector3.new(data.width - 0.6, 0.3, data.depth + 0.3), trim, Enum.Material.Wood)
		end,
		light = function(data: Types.Light, parent: Instance)
			local size = Vector3.new(3, 0.2, 1.2)
			local lamp = part(parent, data.cframe * CFrame.new(0, -0.1, 0), size, light, Enum.Material.Neon)
			lamp.CastShadow = false
			local glow = Instance.new("PointLight")
			glow.Color = light
			glow.Brightness = look.brightness or 1
			glow.Range = look.range or 24
			local below = Instance.new("Attachment")
			below.Position = Vector3.new(0, -2, 0)
			below.Parent = lamp
			glow.Parent = below
		end,
	}
end

return Plain
