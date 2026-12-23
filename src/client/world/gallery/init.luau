--!strict

-- Says what was taken in the world gallery.

local Players = game:GetService("Players")

local UI = require(script.Parent.Parent.core.ui)

local player = Players.LocalPlayer

player:GetAttributeChangedSignal("GalleryTaken"):Connect(function()
	UI.toast({ text = `Taken: {player:GetAttribute("GalleryTaken")}`, good = true, silent = true })
end)

return {}
