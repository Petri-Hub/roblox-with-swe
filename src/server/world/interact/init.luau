--!strict

-- Public surface: make any model open and close. One ProximityPrompt (keyboard and
-- touch) goes Open, then Take if something is inside, then Close. The server owns the
-- state (model attribute Open); every client animates it (client/world/interact).
-- Call it after the model stands where it belongs.
--
--   Interact.openable({
--       model = door, name = "Door", frame = door.CFrame,
--       prompt = Vector3.zero, lineOfSight = false,
--       movers = { { parts = { door }, hinge = { at = Vector3.new(-3, 0, 0), angle = 100 } } },
--   })

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Steps = require(ReplicatedStorage.Shared.world.interact.Steps)

export type Hinge = { at: Vector3, angle: number, axis: Vector3? }
export type Mover = { parts: { BasePart }, slide: Vector3?, hinge: Hinge? }
export type Item = { name: string, visual: PVInstance? }

export type Options = {
	model: Instance,
	name: string, -- shown on the prompt
	frame: CFrame, -- `prompt`, slides and hinges are measured from here
	prompt: Vector3, -- where the prompt hangs
	movers: { Mover },
	item: Item?, -- inside; its visual is destroyed when taken
	seconds: number?, -- how long opening takes, 0.4
	distance: number?, -- how close the player must be, 8
	lineOfSight: boolean?, -- false for a door, which would hide its own prompt
	openText: string?,
	closeText: string?,
	sound: ("wood" | "metal")?,
	canOpen: ((player: Player) -> boolean)?, -- false keeps it shut: a lock
	canTake: ((player: Player, item: Item) -> boolean)?, -- false leaves the item: full bag
	onOpened: ((player: Player?) -> ())?,
	onClosed: ((player: Player?) -> ())?,
	onTaken: ((player: Player, item: Item) -> ())?,
}

export type Handle = {
	model: Instance,
	isOpen: () -> boolean,
	setOpen: (open: boolean) -> (), -- opens or closes it without a player
}

local SOUNDS = {
	wood = { open = 9125757128, close = 213037068 },
	metal = { open = 140635119444127, close = 85470900138963 },
}
local TAKE_SOUND = 140562468516526

local Interact = {}

local function sound(parent: Instance, id: number): Sound
	local effect = Instance.new("Sound")
	effect.SoundId = `rbxassetid://{id}`
	effect.Volume = 0.5
	effect.RollOffMaxDistance = 50
	effect.Parent = parent
	return effect
end

local function rootOf(player: Player): BasePart?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
end

local function mark(mover: Mover, frame: CFrame)
	for _, part in mover.parts do
		part:SetAttribute("Closed", part.CFrame)
		if mover.slide then
			part:SetAttribute("Slide", frame:VectorToWorldSpace(mover.slide))
		elseif mover.hinge then
			part:SetAttribute("HingeAt", frame:PointToWorldSpace(mover.hinge.at))
			part:SetAttribute("HingeAxis", frame:VectorToWorldSpace(mover.hinge.axis or Vector3.yAxis))
			part:SetAttribute("HingeAngle", mover.hinge.angle)
		end
	end
end

local function occupied(part: BasePart): boolean
	local characters = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = characters
	return #workspace:GetPartsInPart(part, params) > 0
end

function Interact.openable(options: Options): Handle
	local model = options.model
	local seconds = options.seconds or 0.4
	local distance = options.distance or 8
	local item = options.item

	local anchor = Instance.new("Part")
	anchor.Name = "Prompt"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = options.frame * CFrame.new(options.prompt)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = options.name
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = options.lineOfSight ~= false
	prompt.Parent = anchor

	local sounds = SOUNDS[options.sound or "wood"]
	local opening, closing = sound(anchor, sounds.open), sound(anchor, sounds.close)
	local taking = sound(anchor, TAKE_SOUND)

	-- Parts that are solid when shut let the player through while open.
	local solid: { BasePart } = {}
	for _, mover in options.movers do
		mark(mover, options.frame)
		for _, part in mover.parts do
			if part.CanCollide then
				table.insert(solid, part)
			end
		end
	end

	local function isOpen(): boolean
		return model:GetAttribute("Open") == true
	end

	local function label()
		local step = Steps.next(isOpen(), item ~= nil)
		prompt.ActionText = if step == "open"
			then options.openText or "Open"
			elseif step == "take" and item then `Take {item.name}`
			else options.closeText or "Close"
		model:SetAttribute("Item", if item then item.name else nil)
	end

	-- A part turns solid again only once nobody stands in it: closing never shoves.
	local turn = 0
	local function harden(mine: number)
		for _, part in solid do
			task.spawn(function()
				while turn == mine and part.Parent do
					if not occupied(part) then
						part.CanCollide = true
						return
					end
					task.wait(0.2)
				end
			end)
		end
	end

	local function setOpen(open: boolean, player: Player?)
		if open == isOpen() then
			return
		end
		model:SetAttribute("Open", open)
		turn += 1
		if open then
			for _, part in solid do
				part.CanCollide = false
			end
		else
			harden(turn)
		end
		(if open then opening else closing):Play()
		label()
		local callback = if open then options.onOpened else options.onClosed
		if callback then
			task.spawn(callback, player)
		end
	end

	local function act(player: Player)
		local step = Steps.next(isOpen(), item ~= nil)
		if step == "open" then
			if not options.canOpen or options.canOpen(player) then
				setOpen(true, player)
			end
		elseif step == "take" and item then
			local taken = item
			if options.canTake and not options.canTake(player, taken) then
				return
			end
			item = nil
			if taken.visual then
				taken.visual:Destroy()
			end
			taking:Play()
			label()
			if options.onTaken then
				task.spawn(options.onTaken, player, taken)
			end
		else
			setOpen(false, player)
		end
	end

	local busy = false -- one user at a time, until the movement is over
	prompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if busy or not root or (root.Position - anchor.Position).Magnitude > distance + 5 then
			return
		end
		busy = true
		local ok, message = pcall(act, player)
		if not ok then
			warn(`[interact] {model:GetFullName()}: {message}`)
		end
		task.wait(seconds)
		busy = false
	end)

	-- While someone hides inside (player/hiding), the model stays as it is.
	local function guard()
		prompt.Enabled = model:GetAttribute("Occupied") ~= true
	end
	model:GetAttributeChangedSignal("Occupied"):Connect(guard)
	guard()

	model:SetAttribute("Seconds", seconds)
	model:SetAttribute("Open", false)
	label()
	CollectionService:AddTag(model, "Openable") -- last, so clients find the rest in place

	return {
		model = model,
		isOpen = isOpen,
		setOpen = function(open: boolean)
			setOpen(open, nil)
		end,
	}
end

return Interact
