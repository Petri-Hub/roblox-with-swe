--!strict

local SoundService = game:GetService("SoundService")

local Skin = require(script.Parent.Skin)

local made: { [string]: Sound } = {}

local Sounds = {}

function Sounds.id(id: string)
	local sound = made[id]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "UISound"
		sound.SoundId = id
		sound.Volume = 0.5
		sound.Parent = SoundService
		made[id] = sound
	end
	SoundService:PlayLocalSound(sound)
end

-- The sound a skin has for something that happened on `instance`.
function Sounds.play(instance: Instance?, cue: string)
	local id = Skin.of(instance).sounds[cue]
	if id then
		Sounds.id(id)
	end
end

return Sounds
