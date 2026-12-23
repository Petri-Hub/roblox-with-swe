--!strict

-- One generated level in two themes, with every example of furniture that opens. It
-- builds only when workspace has the attribute WorldGallery.
-- `make playtest PLAY=world-gallery` turns it on.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Builders = require(ReplicatedStorage.Shared.world.containers.Builders)
local Furniture = require(ReplicatedStorage.Shared.world.containers.Furniture)
local Plan = require(ReplicatedStorage.Shared.world.level.Plan)
local Notice = require(ServerScriptService.Server.core.notice)
local Sound = require(ServerScriptService.Server.core.sound)
local Containers = require(ServerScriptService.Server.world.containers)
local Interact = require(ServerScriptService.Server.world.interact)
local Level = require(ServerScriptService.Server.world.level)

type Theme = { name: string, look: any, furniture: { Furniture.Furniture }, origin: CFrame }

local rgb = Color3.fromRGB

local THEMES: { Theme } = {
	{
		name = "Office",
		look = {
			wall = rgb(196, 180, 122),
			floor = rgb(92, 104, 110),
			floorMaterial = Enum.Material.Carpet,
		},
		furniture = { Builders.desk(), Builders.cabinet(), Builders.locker(), Builders.cupboard() },
		origin = CFrame.new(0, 1, 0),
	},
	{
		name = "Cellar",
		look = {
			wall = rgb(126, 122, 116),
			wallMaterial = Enum.Material.Cobblestone,
			floor = rgb(96, 90, 82),
			floorMaterial = Enum.Material.Concrete,
			ceiling = rgb(90, 66, 46),
			ceilingMaterial = Enum.Material.WoodPlanks,
			trim = rgb(66, 48, 34),
			light = rgb(255, 176, 96),
		},
		furniture = {
			Builders.desk({ color = rgb(92, 64, 42) }),
			Builders.cabinet({ color = rgb(100, 82, 66) }),
			Builders.locker({ color = rgb(96, 74, 58) }),
			Builders.cupboard({ color = rgb(120, 86, 56) }),
		},
		origin = CFrame.new(600, 1, 0),
	},
}

local function spot(parent: Instance, position: Vector3, theme: string, index: number)
	local marker = Instance.new("Part")
	marker.Name = "Spot"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.Transparency = 1
	marker.Size = Vector3.new(1, 0.2, 1)
	marker.Position = position + Vector3.new(0, 0.1, 0)
	marker:SetAttribute("Room", `{theme}{index}`)
	marker.Parent = parent
	CollectionService:AddTag(marker, "GallerySpot")
end

local taken: { [Player]: number } = {}

-- A swinging door of the game's own in one doorway of the first room. It starts open.
local function swingingDoor(door: Level.Door, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Door"
	local leaf = Instance.new("Part")
	leaf.Name = "Leaf"
	leaf.Anchored = true
	leaf.Size = Vector3.new(door.width - 0.7, door.height - 0.4, 0.3)
	leaf.CFrame = door.cframe * CFrame.new(0, leaf.Size.Y / 2, -door.depth / 2 + 0.15)
	leaf.Color = rgb(128, 92, 62)
	leaf.Material = Enum.Material.WoodPlanks
	leaf.Parent = model
	model.Parent = parent.Parent
	local handle = Interact.openable({
		model = model,
		name = "Door",
		frame = door.cframe,
		prompt = Vector3.new(0, 3, -door.depth / 2),
		lineOfSight = false,
		movers = {
			{ parts = { leaf }, hinge = { at = Vector3.new(-leaf.Size.X / 2, 0, -door.depth / 2), angle = 95 } },
		},
	})
	handle.setOpen(true)
end

local function build(theme: Theme, plan: Plan.Plan): Level.Built
	local style = Level.plain(theme.look)
	local next = 0
	local drawFrame = assert(style.door, "the plain style draws doors")
	local swinging = false
	style.door = function(door: Level.Door, parent: Instance)
		drawFrame(door, parent)
		if theme.name == "Office" and door.room == 1 and not swinging then
			swinging = true
			swingingDoor(door, parent)
		end
	end
	style.furnish = function(room: Level.Room, parent: Instance)
		-- Two pieces a room, taking the four kinds in turn.
		for _ = 1, 2 do
			local furniture = theme.furniture[next % #theme.furniture + 1]
			local cframe = room.against(furniture.size.X, furniture.size.Z)
			if not cframe then
				continue
			end
			next += 1
			local handle = Containers.place(furniture, {
				cframe = cframe,
				parent = parent,
				loot = function()
					return { name = "Battery" }
				end,
				onTaken = function(player)
					taken[player] = (taken[player] or 0) + 1
					player:SetAttribute("GalleryTaken", taken[player])
					Notice.send(player, `Taken: {taken[player]}`, true)
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						Sound.at(80632084288916, root.Position)
					end
				end,
			})
			handle.model:SetAttribute("Room", `{theme.name}{room.id}`)
			handle.model.Name = `{furniture.name:gsub(" ", "")}{room.id}`
			if furniture.name == "Locker" then
				CollectionService:AddTag(handle.model, "HidingSpot") -- opens with E, hides with F
			end
		end
	end
	local built = Level.build(plan, style, { origin = theme.origin })
	built.folder.Name = `WorldGallery{theme.name}`
	for index, position in built.spots do
		spot(built.folder, position, theme.name, index)
	end
	return built
end

local started = false

local function start()
	if started or not workspace:GetAttribute("WorldGallery") then
		return
	end
	started = true
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = rgb(70, 66, 62)
	Lighting.OutdoorAmbient = rgb(40, 40, 46)

	local plan = Level.plan({ seed = 11, rooms = 10 })
	local first: Level.Built? = nil
	for _, theme in THEMES do
		local built = build(theme, plan)
		first = first or built
	end
	local entry = (first :: Level.Built).start + Vector3.new(0, 3.5, 0)
	for _, player in Players:GetPlayers() do
		if player.Character then
			player.Character:PivotTo(entry)
		end
	end
	workspace:SetAttribute("WorldGalleryReady", true)
end

workspace:GetAttributeChangedSignal("WorldGallery"):Connect(start)
task.spawn(start)

Players.PlayerRemoving:Connect(function(player)
	taken[player] = nil
end)

return {}
