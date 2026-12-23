--!strict

-- Public surface: a sound heard once at a place, by everyone near. It removes itself.
-- IDs that work are in docs/sounds.md.
--
--   Sound.at(140562468516526, part.Position)
--   Sound.at(213037068, door, { volume = 0.8, range = 60 }) -- follows the part

export type Options = {
	volume: number?, -- 0.5
	range: number?, -- studs to silence, 50
	speed: number?, -- playback speed, 1; vary it a little so a repeat sounds new
}

local Sounds = {}

function Sounds.at(id: number, where: Vector3 | BasePart | Attachment, options: Options?): Sound
	local chosen: Options = options or {}
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{id}`
	sound.Volume = chosen.volume or 0.5
	sound.RollOffMaxDistance = chosen.range or 50
	sound.PlaybackSpeed = chosen.speed or 1

	local holder: Instance = sound
	if typeof(where) == "Vector3" then
		local point = Instance.new("Attachment")
		point.Name = "Sound"
		point.Parent = workspace.Terrain
		point.WorldPosition = where
		sound.Parent = point
		holder = point
	else
		sound.Parent = where
	end
	sound.Ended:Connect(function()
		holder:Destroy()
	end)
	sound:Play()
	-- an ID that doesn't load never ends
	task.delay(10, function()
		if not sound.IsPlaying then
			holder:Destroy()
		end
	end)
	return sound
end

return Sounds
