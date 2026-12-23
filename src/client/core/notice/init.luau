--!strict

-- Shows what the server sends with Notice as a toast.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.ui)

task.spawn(function()
	local remote = ReplicatedStorage:WaitForChild("Notice", math.huge) :: RemoteEvent
	remote.OnClientEvent:Connect(function(text: string, good: boolean)
		UI.toast({ text = text, good = good })
	end)
end)

return {}
