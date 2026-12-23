--!strict

-- Public surface: stand a piece of furniture that opens (see shared/world/containers)
-- in the world. The game says what is inside; this part knows nothing about items.
--
--   local desk = Builders.desk({ color = Color3.fromRGB(90, 60, 40) })
--   Containers.place(desk, {
--       cframe = CFrame.new(0, 0, 10), -- on the floor; its front faces -Z of this
--       loot = function() return { name = "Battery" } end,
--       onTaken = function(player, item) end,
--   })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Furniture = require(ReplicatedStorage.Shared.world.containers.Furniture)
local Interact = require(ServerScriptService.Server.world.interact)

export type Item = Interact.Item

export type Options = {
	cframe: CFrame,
	parent: Instance?, -- workspace when left out
	-- Called once, now. `visual` is the game's own model; a small box when left out.
	loot: ((model: Model) -> Item?)?,
	canOpen: ((player: Player) -> boolean)?,
	canTake: ((player: Player, item: Item) -> boolean)?,
	onOpened: ((player: Player?) -> ())?,
	onClosed: ((player: Player?) -> ())?,
	onTaken: ((player: Player, item: Item) -> ())?,
}

local Containers = {}

local function build(block: Furniture.Block, frame: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = block.size
	part.CFrame = frame * CFrame.new(block.at)
	part.Color = block.color
	part.Material = block.material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanTouch = false
	part.Parent = parent
	return part
end

local function defaultVisual(): Part
	local part = Instance.new("Part")
	part.Name = "Item"
	part.Size = Vector3.new(0.9, 0.45, 0.6)
	part.Color = Color3.fromRGB(235, 190, 60)
	part.Material = Enum.Material.Neon
	return part
end

-- Stands the item on `floor` and returns its parts.
local function rest(visual: PVInstance, floor: CFrame, parent: Instance): { BasePart }
	visual:PivotTo(floor)
	local box: CFrame, size: Vector3
	if visual:IsA("Model") then
		box, size = visual:GetBoundingBox()
	else
		local part = visual :: BasePart
		box, size = part.CFrame, part.Size
	end
	visual:PivotTo(visual:GetPivot() + Vector3.new(0, floor.Position.Y - (box.Position.Y - size.Y / 2), 0))

	local parts: { BasePart } = {}
	local all = visual:GetDescendants()
	table.insert(all, visual)
	for _, item in all do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			table.insert(parts, item)
		end
	end
	visual.Parent = parent
	return parts
end

function Containers.place(furniture: Furniture.Furniture, options: Options): Interact.Handle
	local frame = options.cframe
	local model = Instance.new("Model")
	model.Name = furniture.name
	model.WorldPivot = frame
	model:SetAttribute("Kind", furniture.name)

	for _, block in furniture.parts do
		build(block, frame, model)
	end
	local movers: { Interact.Mover } = {}
	for _, mover in furniture.movers do
		local parts: { BasePart } = {}
		for _, block in mover.parts do
			table.insert(parts, build(block, frame, model))
		end
		table.insert(movers, { parts = parts, slide = mover.slide, hinge = mover.hinge })
	end

	local item = if options.loot then options.loot(model) else nil
	if item then
		item = table.clone(item)
		local visual: PVInstance = item.visual or defaultVisual()
		item.visual = visual
		local parts = rest(visual, frame * CFrame.new(furniture.loot), model)
		local carrier = if furniture.lootMover then movers[furniture.lootMover] else nil
		if carrier then
			for _, part in parts do
				table.insert(carrier.parts, part)
			end
		end
	end
	model.Parent = options.parent or workspace

	return Interact.openable({
		model = model,
		name = furniture.name,
		frame = frame,
		prompt = Furniture.prompt(furniture),
		movers = movers,
		item = item,
		seconds = furniture.seconds,
		openText = furniture.openText,
		closeText = furniture.closeText,
		sound = furniture.sound,
		canOpen = options.canOpen,
		canTake = options.canTake,
		onOpened = options.onOpened,
		onClosed = options.onClosed,
		onTaken = options.onTaken,
	})
end

return Containers
