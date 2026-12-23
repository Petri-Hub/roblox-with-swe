--!strict

-- Public surface: a short message on one player's screen, or on everyone's, from the
-- server. Say why something can't be done when the player tries it.
--
--   Notice.send(player, "Your bag is full.")
--   Notice.send(player, "Battery taken.", true)  -- true is good news, in green
--   Notice.all("The doors are open.", true)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notice = {}

local remote = Instance.new("RemoteEvent")
remote.Name = "Notice" -- (text, good)
remote.Parent = ReplicatedStorage

function Notice.send(player: Player, text: string, good: boolean?)
	remote:FireClient(player, text, good == true)
end

function Notice.all(text: string, good: boolean?)
	remote:FireAllClients(text, good == true)
end

return Notice
