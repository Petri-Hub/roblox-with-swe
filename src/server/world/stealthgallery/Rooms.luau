--!strict

-- The gallery's level, built at runtime: a corridor, three rooms, a safe room to
-- start in and two lockers. Positions below are relative to `ORIGIN`.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Rooms = {}

local ORIGIN = Vector3.new(0, 0, 200)

local function at(x: number, z: number, y: number?): Vector3
	return ORIGIN + Vector3.new(x, y or 0.2, z)
end

Rooms.start = at(46, 42)
Rooms.noise = at(68, 9)

-- Both sides of every door and the middle of every room.
Rooms.points = {
	at(8, 24),
	at(18, 24),
	at(36, 24),
	at(54, 24),
	at(62, 24),
	at(18, 18),
	at(18, 9),
	at(54, 18),
	at(54, 9),
	at(18, 30),
	at(18, 39),
	at(62, 30),
	at(58, 39),
}
Rooms.patrol = { at(8, 24), at(18, 9), at(36, 24), at(54, 9), at(62, 24), at(18, 39) }

local function part(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.Size = size
	made.CFrame = frame
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	made.Parent = parent
	return made
end

local function wall(parent: Instance, x1: number, z1: number, x2: number, z2: number)
	local size = Vector3.new(math.max(x2 - x1, 1), 12, math.max(z2 - z1, 1))
	local center = at((x1 + x2) / 2, (z1 + z2) / 2, 6)
	part(parent, "Wall", size, CFrame.new(center), Color3.fromRGB(128, 122, 112))
end

local function lamp(parent: Instance, x: number, z: number)
	local made = part(parent, "Lamp", Vector3.new(2, 0.3, 2), CFrame.new(at(x, z, 11)), Color3.fromRGB(255, 190, 120))
	made.Material = Enum.Material.Neon
	made.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = made.Color
	light.Range = 22
	light.Brightness = 0.8
	light.Shadows = true
	light.Parent = made
end

-- A locker whose front, with a slit to look through, faces `front`.
local function locker(parent: Instance, position: Vector3, front: Vector3)
	local model = Instance.new("Model")
	model.Name = "Locker"
	local frame = CFrame.lookAlong(position + Vector3.new(0, 3.5, 0), front)
	local paint = Color3.fromRGB(72, 104, 96)
	local back = part(model, "Back", Vector3.new(4, 7, 0.2), frame * CFrame.new(0, 0, 1.4), paint)
	part(model, "Left", Vector3.new(0.2, 7, 3), frame * CFrame.new(-1.9, 0, 0), paint)
	part(model, "Right", Vector3.new(0.2, 7, 3), frame * CFrame.new(1.9, 0, 0), paint)
	part(model, "Top", Vector3.new(4, 0.2, 3), frame * CFrame.new(0, 3.4, 0), paint)
	part(model, "DoorLow", Vector3.new(3.6, 4.2, 0.2), frame * CFrame.new(0, -1.4, -1.4), paint)
	part(model, "DoorHigh", Vector3.new(3.6, 1.8, 0.2), frame * CFrame.new(0, 2.4, -1.4), paint)
	model.PrimaryPart = back
	back.PivotOffset = back.CFrame:ToObjectSpace(frame)
	local view = Instance.new("Attachment")
	view.Name = "View"
	view.Parent = back
	model.Parent = parent
	view.WorldCFrame = frame * CFrame.new(0, 1.1, -0.75)
	CollectionService:AddTag(model, "HidingSpot")
end

-- Returns the folder and the part that bangs.
function Rooms.build(): (Folder, Part)
	-- night, so the lamps and its eyes are what you see by
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromRGB(52, 48, 52)
	Lighting.OutdoorAmbient = Color3.fromRGB(34, 34, 44)
	local folder = Instance.new("Folder")
	folder.Name = "StealthGallery"
	folder.Parent = workspace
	local floor = CFrame.new(at(36, 24, 0.1))
	part(folder, "Floor", Vector3.new(72, 0.2, 48), floor, Color3.fromRGB(70, 66, 62))
	wall(folder, -1, -1, 73, 0)
	wall(folder, -1, 48, 73, 49)
	wall(folder, -1, 0, 0, 48)
	wall(folder, 72, 0, 73, 48)
	-- the two sides of the corridor, each with two doors 8 wide
	for _, run in { { 0, 14 }, { 22, 50 }, { 58, 72 } } do
		wall(folder, run[1], 17.5, run[2], 18.5)
	end
	for _, run in { { 0, 14 }, { 22, 58 }, { 66, 72 } } do
		wall(folder, run[1], 29.5, run[2], 30.5)
	end
	wall(folder, 35.5, 0, 36.5, 18)
	wall(folder, 35.5, 30, 36.5, 48)
	for _, spot in { { 18, 9 }, { 54, 9 }, { 8, 24 }, { 36, 24 }, { 62, 24 }, { 18, 39 }, { 54, 39 } } do
		lamp(folder, spot[1], spot[2])
	end
	locker(folder, at(30, 2), Vector3.new(0, 0, 1))
	locker(folder, at(32, 28), Vector3.new(0, 0, -1))
	local pipe = part(
		folder,
		"Pipe",
		Vector3.new(1, 8, 1),
		CFrame.new(Rooms.noise + Vector3.new(2, 4, 0)),
		Color3.fromRGB(190, 110, 60)
	)
	return folder, pipe
end

return Rooms
