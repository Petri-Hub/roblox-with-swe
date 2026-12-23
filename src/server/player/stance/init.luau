--!strict

-- Walking, sprinting with stamina and crouching. The server decides; it is off until
-- `Stance.start` is called. See docs/player.md.
--
-- Attributes on each character: Stamina, MaxStamina, Exhausted, Sprinting, Crouching,
-- Gait ("still", "walk", "sprint" or "crouch"), CanSprint, CanCrouch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Characters = require(script.Parent.Parent.core.characters)
local Config = require(ReplicatedStorage.Shared.player.stance.Config)
local Stamina = require(ReplicatedStorage.Shared.player.stance.Stamina)
local Controls = require(script.Controls)

export type Options = Config.Options
export type Ability = Config.Ability
export type Gait = Stamina.Gait

local Stance = {}

type Walker = {
	player: Player,
	body: Stamina.Body,
	sprint: boolean,
	crouch: boolean,
	gait: Gait,
	last: Vector3?,
	moving: number,
	sinceStep: number,
}

local walkers: { [Model]: Walker } = {}
local changed: { (player: Player, gait: Gait) -> () } = {}
local stepped: { (player: Player, position: Vector3, gait: Gait) -> () } = {}
local started = false

-- Called every time a player starts to stand still, walk, sprint or crouch-walk.
function Stance.onChange(callback: (player: Player, gait: Gait) -> ())
	table.insert(changed, callback)
end

-- Called every `stepSeconds` while a player moves: where footsteps can be heard.
function Stance.onStep(callback: (player: Player, position: Vector3, gait: Gait) -> ())
	table.insert(stepped, callback)
end

-- Turns one ability off or on for one character, until it dies.
function Stance.setEnabled(player: Player, ability: Ability, enabled: boolean)
	local character = player.Character
	if character then
		character:SetAttribute(if ability == "sprint" then "CanSprint" else "CanCrouch", enabled)
	end
end

local function step(character: Model, walker: Walker, rules: Config.Settings, dt: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return
	end
	local at = root.Position
	local travelled = if walker.last then ((at - walker.last) * Vector3.new(1, 0, 1)).Magnitude else 0
	walker.last = at
	-- a client's position arrives in bursts, so "moving" lingers; a long jump is a teleport
	if travelled > dt * 2 and travelled < 8 then
		walker.moving = 0.2
	else
		walker.moving -= dt
	end
	local crouch = walker.crouch and character:GetAttribute("CanCrouch") == true
	local gait = Stamina.step(walker.body, rules.stamina, dt, {
		sprint = walker.sprint and character:GetAttribute("CanSprint") == true,
		crouch = crouch,
		moving = walker.moving > 0 and not root.Anchored,
	})
	local speeds = rules.speeds
	humanoid.WalkSpeed = if crouch then speeds.crouch elseif gait == "sprint" then speeds.sprint else speeds.walk
	character:SetAttribute("Stamina", math.floor(walker.body.stamina + 0.5))
	character:SetAttribute("Exhausted", walker.body.exhausted)
	character:SetAttribute("Crouching", crouch)
	character:SetAttribute("Sprinting", gait == "sprint")
	character:SetAttribute("Gait", gait)
	if gait ~= walker.gait then
		walker.gait = gait
		for _, callback in changed do
			task.spawn(callback, walker.player, gait)
		end
	end
	walker.sinceStep += dt
	if gait ~= "still" and walker.sinceStep >= rules.stepSeconds then
		walker.sinceStep = 0
		for _, callback in stepped do
			task.spawn(callback, walker.player, at, gait)
		end
	end
end

-- Turns the feature on for every character. Call it once; later calls do nothing.
function Stance.start(options: Options?)
	if started then
		return
	end
	started = true
	local rules = Config.settings(options)
	local buttons: Config.Buttons = (options and options.buttons) or {}
	local sprintKey = Controls.publish(buttons.sprint, buttons.crouch)
	if sprintKey == Enum.KeyCode.LeftShift or sprintKey == Enum.KeyCode.RightShift then
		-- Roblox's shift lock would take the key
		local function free(player: Player)
			player.DevEnableMouseLock = false
		end
		Players.PlayerAdded:Connect(free)
		for _, player in Players:GetPlayers() do
			free(player)
		end
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = "StanceIntent"
	remote.Parent = ReplicatedStorage
	remote.OnServerEvent:Connect(function(player, sprint: unknown, crouch: unknown)
		local character = player.Character
		local walker = character and walkers[character]
		if walker and type(sprint) == "boolean" and type(crouch) == "boolean" then
			walker.sprint = sprint
			walker.crouch = crouch
		end
	end)

	Characters.observe(function(character, player, cleanup)
		walkers[character] = {
			player = player,
			body = Stamina.new(rules.stamina),
			sprint = false,
			crouch = false,
			gait = "still",
			last = nil,
			moving = 0,
			sinceStep = 0,
		}
		character:SetAttribute("MaxStamina", rules.stamina.max)
		character:SetAttribute("Stamina", rules.stamina.max)
		character:SetAttribute("CanSprint", rules.sprint)
		character:SetAttribute("CanCrouch", rules.crouch)
		cleanup.add(function()
			walkers[character] = nil
		end)
	end)

	RunService.Heartbeat:Connect(function(dt)
		for character, walker in walkers do
			step(character, walker, rules, dt)
		end
	end)
end

return Stance
