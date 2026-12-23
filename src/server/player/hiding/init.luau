--!strict

-- Hiding spots: any Model tagged "HidingSpot" gets a prompt and can be entered and
-- left. `Hiding.configure` changes the defaults. See docs/player.md.
--
-- Attributes: the character gets Hidden; the spot gets Occupied, and may set
-- MaxSeconds for itself.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Characters = require(script.Parent.Parent.core.characters)
local Config = require(ReplicatedStorage.Shared.player.hiding.Config)
local Look = require(ReplicatedStorage.Shared.core.ui.ButtonLook)
local Spot = require(script.Spot)

export type Options = Config.Options

local TAG = "HidingSpot"

local Hiding = {}

type Stay = { spot: Model, faded: { [Instance]: number }, since: number }

local settings = Config.settings(nil)
local stays: { [Model]: Stay } = {} -- by character
local taken: { [Model]: Model } = {} -- spot to character
local prompts: { [Model]: ProximityPrompt } = {}
local ready: { [Player]: number } = {}
local listeners: { (player: Player, spot: Model, hidden: boolean) -> () } = {}

local remote = Instance.new("RemoteEvent")
remote.Name = "HidingRemote"
remote.Parent = ReplicatedStorage

local function announce(player: Player, spot: Model, hidden: boolean)
	for _, callback in listeners do
		task.spawn(callback, player, spot, hidden)
	end
end

-- Called whenever a player gets in or out.
function Hiding.onChange(callback: (player: Player, spot: Model, hidden: boolean) -> ())
	table.insert(listeners, callback)
end

function Hiding.spotOf(player: Player): Model?
	local stay = player.Character and stays[player.Character]
	return if stay then stay.spot else nil
end

local function free(character: Model): Stay?
	local stay = stays[character]
	if not stay then
		return nil
	end
	stays[character] = nil
	taken[stay.spot] = nil
	stay.spot:SetAttribute("Occupied", false)
	local prompt = prompts[stay.spot]
	if prompt then
		prompt.Enabled = true
	end
	return stay
end

function Hiding.leave(player: Player)
	local character = player.Character
	local stay = character and free(character)
	if not character or not stay then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		if stay.spot.Parent then
			character:PivotTo(Spot.outside(stay.spot))
		end
		root.Anchored = false
	end
	for item, transparency in stay.faded do
		(item :: Decal).Transparency = transparency
	end
	character:SetAttribute("Hidden", false)
	ready[player] = os.clock() + settings.cooldown
	announce(player, stay.spot, false)
end

local function fade(character: Model): { [Instance]: number }
	local faded: { [Instance]: number } = {}
	for _, item in character:GetDescendants() do
		-- parts and decals both have a Transparency
		if item:IsA("BasePart") or item:IsA("Decal") then
			local visual = item :: Decal
			faded[item] = visual.Transparency
			visual.Transparency = 1
		end
	end
	return faded
end

-- Puts a player into a spot. False and why when it can't.
function Hiding.enter(player: Player, spot: Model): (boolean, string?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return false, "You can't hide now"
	end
	if stays[character] then
		return false, "You are already hiding"
	end
	if taken[spot] then
		return false, "Someone is in there"
	end
	if os.clock() < (ready[player] or 0) then
		return false, "Catch your breath first"
	end
	if settings.canEnter then
		local allowed, why = settings.canEnter(player, spot)
		if not allowed then
			return false, why or "You can't hide there"
		end
	end
	local since = os.clock()
	taken[spot] = character
	spot:SetAttribute("Occupied", true)
	if prompts[spot] then
		prompts[spot].Enabled = false
	end
	character:SetAttribute("HideView", Spot.view(spot))
	character:SetAttribute("HideFieldOfView", settings.fieldOfView)
	character:SetAttribute("HideTurn", settings.turn)
	character:SetAttribute("Hidden", true)
	root.Anchored = true
	character:PivotTo(Spot.inside(spot))
	stays[character] = { spot = spot, faded = fade(character), since = since }
	announce(player, spot, true)

	local limit = (spot:GetAttribute("MaxSeconds") :: number?) or settings.maxSeconds
	if limit > 0 then
		task.delay(limit, function()
			local stay = stays[character]
			if stay and stay.since == since then
				Hiding.leave(player)
			end
		end)
	end
	return true, nil
end

-- A model that also opens (world/interact) keeps E for that, so hiding takes F and
-- sits under it: both show, and neither steals the other's key.
local function dress(prompt: ProximityPrompt, spot: Model)
	local shared = CollectionService:HasTag(spot, "Openable")
	prompt.ActionText = settings.prompt
	prompt.HoldDuration = settings.holdSeconds
	prompt.KeyboardKeyCode = settings.key or (if shared then Enum.KeyCode.F else Enum.KeyCode.E)
	prompt.GamepadKeyCode = if shared then Enum.KeyCode.ButtonY else Enum.KeyCode.ButtonX
	prompt.UIOffset = if shared then Vector2.new(0, 80) else Vector2.zero
end

local function add(instance: Instance)
	if not instance:IsA("Model") or prompts[instance] then
		return
	end
	local handle = Spot.handle(instance)
	if not handle then
		warn(`[hiding] {instance:GetFullName()} has no part yet; tag it after its parts are in it`)
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HidePrompt"
	dress(prompt, instance)
	prompt.ObjectText = instance.Name
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		if Hiding.spotOf(player) == instance then
			return -- one press can reach the server twice
		end
		local entered, why = Hiding.enter(player, instance)
		if not entered then
			remote:FireClient(player, why)
		end
	end)
	prompts[instance] = prompt
	instance:SetAttribute("Occupied", false)
	prompt.Parent = handle
end

local function remove(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local character = taken[instance]
	local player = character and Players:GetPlayerFromCharacter(character)
	if player then
		Hiding.leave(player)
	end
	local prompt = prompts[instance]
	if prompt then
		prompts[instance] = nil
		prompt:Destroy()
	end
end

-- Changes the options, for every spot. Call it once when the game starts.
function Hiding.configure(options: Options)
	settings = Config.settings(options)
	for spot, prompt in prompts do
		dress(prompt, spot)
	end
	if options.leave then
		Look.write(remote, options.leave)
	end
end

remote.OnServerEvent:Connect(Hiding.leave)
-- a model may be made to open after it was tagged as a spot
CollectionService:GetInstanceAddedSignal("Openable"):Connect(function(instance)
	local prompt = prompts[instance :: Model]
	if prompt then
		dress(prompt, instance :: Model)
	end
end)
CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, instance in CollectionService:GetTagged(TAG) do
	add(instance)
end

Characters.observe(function(character, _, cleanup)
	character:SetAttribute("Hidden", false)
	cleanup.add(function()
		free(character)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	ready[player] = nil
end)

return Hiding
