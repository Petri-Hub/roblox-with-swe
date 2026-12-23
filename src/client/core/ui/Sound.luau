--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Cue = "click" | "deny" | "open" | "close" | "good"

local made: { [string]: Sound } = {}

local Sounds = {}

function Sounds.play(cue: Cue)
	local sound = made[cue]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = `UI_{cue}`
		sound.SoundId = Theme.sounds[cue]
		sound.Volume = 0.5
		sound.Parent = SoundService
		made[cue] = sound
	end
	SoundService:PlayLocalSound(sound)
end

return Sounds
