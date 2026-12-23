--!strict

-- Stance, hiding and a creature in a few rooms, to look at and to test. It starts only
-- when workspace has the attribute StealthGallery, so a normal game never sees it.
-- `make playtest PLAY=stealth-gallery` turns it on. It is also the example to copy.

local Players = game:GetService("Players")

local Creature = require(script.Parent.creature)
local Stance = require(script.Parent.Parent.player.stance)
local Characters = require(script.Parent.Parent.core.characters)
local Rooms = require(script.Rooms)

local started = false

local function send(character: Model)
	character:PivotTo(CFrame.lookAt(Rooms.start + Vector3.new(0, 3, 0), Rooms.start + Vector3.new(16, 3, -12)))
end

local function start()
	if started or not workspace:GetAttribute("StealthGallery") then
		return
	end
	started = true
	local folder, pipe = Rooms.build()

	Stance.start()
	Stance.onStep(function(_, position, gait)
		Creature.noise(position, gait)
	end)

	local hunter = Creature.new({
		body = Creature.walker(),
		patrol = Rooms.patrol,
		-- Roblox's pathfinding; a graph over the rooms' points when asked for
		route = if workspace:GetAttribute("StealthGalleryGraph") then Creature.routes.graph(Rooms.points) else nil,
		parent = folder,
		states = {
			-- a game's own state: stands still, and still sees and hears
			Stand = {
				speed = 0,
				enter = function(mind)
					mind.heardReach = 0
				end,
				think = Creature.react,
			},
		},
		onCatch = function(player)
			player:SetAttribute("GalleryCaught", ((player:GetAttribute("GalleryCaught") :: number?) or 0) + 1)
			if player.Character then
				send(player.Character)
			end
		end,
	})
	hunter.model.Name = "Hunter"
	-- setting workspace's StealthGalleryStand holds it where it is, for a playtest
	workspace:GetAttributeChangedSignal("StealthGalleryStand"):Connect(function()
		hunter.enter(if workspace:GetAttribute("StealthGalleryStand") then "Stand" else "Patrol")
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Bang"
	prompt.ObjectText = "Pipe"
	prompt.Parent = pipe
	prompt.Triggered:Connect(function()
		Creature.noise(Rooms.noise, "thrown")
	end)

	Characters.observe(function(character)
		-- after the engine has placed it at the spawn
		task.defer(send, character)
	end)
end

workspace:GetAttributeChangedSignal("StealthGallery"):Connect(start)
Players.PlayerAdded:Connect(start)
start()

return {}
