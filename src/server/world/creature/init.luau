--!strict

-- A brain for a creature that hunts. The game passes the body, the places it may walk
-- and what happens on a catch. See docs/creature.md.
--
-- Attributes: the body's model gets State and Target (a UserId, or 0). Each player
-- gets Noticed (0 to 1), Hunted, and CreatureSafeUntil (server time).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Brain = require(ReplicatedStorage.Shared.world.creature.Brain)
local Characters = require(script.Parent.Parent.core.characters)
local Senses = require(ReplicatedStorage.Shared.world.creature.Senses)
local States = require(ReplicatedStorage.Shared.world.creature.States)
local Eyes = require(script.Eyes)
local Routes = require(script.Routes)
local Unit = require(script.Unit)
local Walker = require(script.Walker)

export type State = Brain.State
export type Mind = Brain.Mind
export type Route = Routes.Route
export type Body = Walker.Body
export type Options = Unit.Options
export type Creature = Unit.Creature

local Creature = {}

local units: { [Unit.Unit]: boolean } = {}

Creature.routes = Routes
Creature.walker = Walker
Creature.react = States.react -- what a game's own calm state calls first

-- Nobody can sense or catch this player for `seconds`.
function Creature.protect(player: Player, seconds: number)
	local untilTime = workspace:GetServerTimeNow() + seconds
	local current = (player:GetAttribute("CreatureSafeUntil") :: number?) or 0
	player:SetAttribute("CreatureSafeUntil", math.max(current, untilTime))
end

-- A sound any creature may hear: a kind from its `noises`, or how far it carries.
function Creature.noise(position: Vector3, kind: string | number)
	for unit in units do
		local settings = unit.settings
		local reach = if type(kind) == "number" then kind else settings.noises[kind]
		if not reach then
			warn(`[creature] no noise "{kind}"; add it to the creature's noises or pass a distance`)
			continue
		end
		local ear = unit.walker.position + Vector3.new(0, settings.eyeHeight, 0)
		local walled = Eyes.blocked(ear, position + Vector3.new(0, 1, 0))
		if Senses.hears(ear, position, reach, walled, settings.muffle) then
			table.insert(unit.heard, { position = position, reach = reach })
		end
	end
end

local function report()
	for _, player in Players:GetPlayers() do
		local noticed, hunted = 0, false
		for unit in units do
			local brain = unit.brain
			noticed = math.max(noticed, brain.awareness[player.UserId] or 0)
			hunted = hunted or (brain.state == "Chase" and brain.target == player.UserId)
		end
		player:SetAttribute("Noticed", math.floor(noticed * 20 + 0.5) / 20)
		player:SetAttribute("Hunted", hunted)
	end
end

function Creature.new(options: Options): Creature
	local unit = Unit.new(options)
	units[unit] = true
	local grace = unit.settings.grace
	Characters.observe(function(_, player)
		if units[unit] then
			Creature.protect(player, grace)
		end
	end)
	unit.creature.destroy = function()
		units[unit] = nil
		Eyes.addBody(unit.model, false)
		unit.model:Destroy()
		report() -- or the last Noticed and Hunted would stay on every player
	end
	return unit.creature
end

RunService.Heartbeat:Connect(function(dt)
	if not next(units) then
		return
	end
	for unit in units do
		Unit.step(unit, math.min(dt, 0.1))
	end
	report()
end)

return Creature
