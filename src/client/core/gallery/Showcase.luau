--!strict

-- The same screen for every skin: only the skin differs.

local Players = game:GetService("Players")

local UI = require(script.Parent.Parent.ui)

return function(skin: UI.Skin, part: BasePart)
	local screen = UI.screen({
		part = part,
		name = `Supplies{skin.name}`,
		title = "Supplies",
		hint = "Take what you need.",
		prompt = skin.name,
		skin = skin,
	})
	local list = UI.list({ parent = screen.body })
	UI.text({ parent = list.body, text = "STORAGE", kind = "heading" })
	UI.row({
		parent = list.body,
		icon = "medkit",
		title = "Medkit",
		subtitle = "Restores half your health.",
		button = {
			text = "Take",
			name = "Take",
			kind = "primary",
			onClick = function()
				Players.LocalPlayer:SetAttribute(`Taken_{skin.name}`, true)
			end,
		},
	})
	UI.row({ parent = list.body, icon = "battery", title = "Batteries", right = "3" })
	UI.row({
		parent = list.body,
		icon = "lock",
		title = "Locker",
		subtitle = "Click to open.",
		onClick = function()
			UI.toast({ text = "The locker is empty", good = false })
		end,
	})
	UI.button({ parent = list.body, text = "Sort", onClick = function() end })
	UI.button({ parent = list.body, text = "Discard", kind = "danger", icon = "warning", onClick = function() end })
	UI.button({ parent = list.body, text = "Locked", disabled = "Needs a key", onClick = function() end })
	UI.slots({
		parent = list.body,
		items = {
			{ icon = "scrap", name = "Scrap", amount = 8 },
			{ icon = "fuse", name = "Fuse", amount = 1, selected = true },
			{ icon = "water", name = "Water", amount = 3 },
			{ icon = "key", name = "Key" },
		},
	})
	UI.bar({ parent = list.body, label = "Shelter power", value = 0.4, text = "2 of 5" })
end
