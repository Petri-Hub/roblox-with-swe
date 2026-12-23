--!strict

-- The gallery's workbench screen and the window it opens.

local UI = require(script.Parent.Parent.ui)

local CARRIED: { UI.Item } = {
	{ icon = "scrap", name = "Scrap", amount = 8 },
	{ icon = "cloth", name = "Cloth", amount = 4 },
	{ icon = "wood", name = "Wood", amount = 6 },
	{ icon = "wire", name = "Wire", amount = 2 },
	{ icon = "fuse", name = "Fuse", amount = 1 },
	{ icon = "water", name = "Water", amount = 3 },
	{ icon = "food", name = "Rations", amount = 2 },
	{ icon = "key", name = "Lift key" },
	{ icon = "flashlight", name = "Flashlight" },
	{ icon = "crowbar", name = "Crowbar" },
}

local function confirm(onReset: () -> (), onKeep: () -> ())
	local window = UI.window({ title = "Reset upgrades", hint = "Nothing is lost yet." })
	UI.text({
		parent = window.body,
		text = "Every level goes back to zero. The scrap and wood you spent are not returned.",
	})
	UI.text({ parent = window.body, text = "This can't be undone.", style = "muted" })
	UI.button({
		parent = window.body,
		text = "Reset everything",
		name = "Reset",
		kind = "danger",
		icon = "warning",
		onActivate = function()
			window.close()
			onReset()
		end,
	})
	UI.button({
		parent = window.body,
		text = "Keep them",
		name = "Keep",
		onActivate = function()
			window.close()
			onKeep()
		end,
	})
	return window
end

return function(bench: BasePart, player: Player)
	local screen = UI.screen({
		part = bench,
		title = "Workbench",
		hint = "Craft what you need before the next run.",
		prompt = "Workbench",
	})
	local tabs = UI.tabs({
		parent = screen.body,
		tabs = {
			{ name = "Items", icon = "backpack" },
			{ name = "Crafting", icon = "hammer" },
			{ name = "Upgrades", icon = "arrow" },
		},
	})

	local items = UI.list({ parent = tabs.pages.Items })
	UI.text({ parent = items.instance, text = "BACKPACK   10 of 12 slots", style = "heading" })
	UI.slots({
		parent = items.instance,
		items = CARRIED,
		capacity = 12,
		onActivate = function(item)
			UI.toast({ text = `{item.name} moved to the stash`, good = true })
		end,
	})

	local recipes = UI.list({ parent = tabs.pages.Crafting })
	local crafted = 0
	local function craft(name: string)
		crafted += 1
		player:SetAttribute("GalleryCrafted", crafted)
		UI.toast({ text = `{name} crafted`, good = true })
	end
	UI.row({
		parent = recipes.instance,
		icon = "medkit",
		title = "Medkit",
		subtitle = "2 cloth, 1 water. Restores half your health.",
		button = {
			text = "Craft",
			name = "CraftMedkit",
			kind = "primary",
			onActivate = function()
				craft("Medkit")
			end,
		},
	})
	UI.row({
		parent = recipes.instance,
		icon = "flashlight",
		title = "Flashlight",
		subtitle = "3 scrap, 1 wire. Lights dark floors.",
		button = {
			text = "Craft",
			name = "CraftFlashlight",
			kind = "primary",
			onActivate = function()
				craft("Flashlight")
			end,
		},
	})
	UI.row({
		parent = recipes.instance,
		icon = "wrench",
		title = "Wrench",
		subtitle = "12 scrap. Repairs the lift panel.",
		button = {
			text = "Craft",
			name = "CraftWrench",
			disabled = "Need 4 scrap",
			onActivate = function() end,
		},
	})

	local upgrades = UI.list({ parent = tabs.pages.Upgrades })
	local power = UI.bar({ parent = upgrades.instance, label = "Shelter power", value = 0.4, text = "2 of 5" })
	local racks = UI.row({ parent = upgrades.instance, icon = "gear", title = "Generator", right = "Level 2" })
	UI.row({ parent = upgrades.instance, icon = "lock", title = "Blast door", subtitle = "Needs the generator at 3" })
	local window = confirm(function()
		power.set(0, "0 of 5")
		racks.set({ right = "Level 0" })
		screen.open()
		UI.toast({ text = "Upgrades reset", good = false })
	end, screen.open)
	UI.button({
		parent = tabs.pages.Upgrades,
		text = "Reset upgrades",
		name = "ResetUpgrades",
		kind = "danger",
		onActivate = window.open,
	})
end
