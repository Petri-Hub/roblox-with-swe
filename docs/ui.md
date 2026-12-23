# Interface kit

Build every interface from `src/client/core/ui`. The parts keep text readable and buttons tappable on desktop and phone, so don't position or size things by hand.

```lua
local UI = require(script.Parent.Parent.core.ui) -- from client/<family>/<feature>/init.luau
```

| You want | Use |
|---|---|
| A station in the world: bench, shop, terminal, locker | `UI.screen` |
| Something with no object: settings, confirm, run summary | `UI.window` |
| Small permanent information: health, objective, resources | `UI.hud` |
| A short answer to an action | `UI.toast` |

## A station that lists items and crafts one

The part is a flat `Part` on the object, its Front face toward the player (8 x 4.5 studs reads best), tagged or named by the server. The server checks and applies the craft; the client only asks.

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.Parent.core.ui)

local part = workspace:WaitForChild("WorkbenchScreen") :: BasePart
local craft = ReplicatedStorage:WaitForChild("CraftRequest") :: RemoteEvent
local screen = UI.screen({ part = part, title = "Workbench", prompt = "Workbench" })
local list = UI.list({ parent = screen.body })

UI.text({ parent = list.instance, text = "RECIPES", style = "heading" })
local medkit = UI.row({
	parent = list.instance,
	icon = "medkit",
	title = "Medkit",
	subtitle = "2 cloth, 1 water",
	button = {
		text = "Craft",
		kind = "primary",
		onActivate = function()
			craft:FireServer("medkit")
		end,
	},
})

craft.OnClientEvent:Connect(function(ok: boolean, message: string, missing: string?)
	UI.toast({ text = message, good = ok })
	if medkit.button then
		medkit.button.set({ disabled = missing or false })
	end
end)

return {}
```

## Parts

Every part takes one table with `parent` (a `body`, a tab page or `list.instance`) and stacks under what came before. Optional options end in `?`.

| Part | Options | Returns |
|---|---|---|
| `screen` | `part`, `title`, `hint?`, `prompt?` | `body`, `open()`, `close()`, `isOpen()`, `setTitle(t)`, `instance` |
| `window` | `title`, `hint?` | the same as `screen` |
| `hud` | `slot`: `"top"`, `"topRight"` or `"bottom"` | `body`, `instance` |
| `button` | `parent`, `text`, `onActivate`, `kind?` (`"primary"`, `"normal"`, `"danger"`), `icon?`, `name?`, `disabled?` (the reason, shown) | `set({ text?, kind?, disabled? })`, `disabled = false` enables |
| `row` | `parent`, `title`, `subtitle?`, `icon?`, `right?` (text) or `button?` | `set({ title?, subtitle?, right? })`, `button` |
| `slots` | `parent`, `items` (`{ icon, name, amount? }`), `capacity?` (draws empty slots), `onActivate?(item, index)` | `set(items)` |
| `tabs` | `parent`, `tabs` (`{ name, icon? }`) | `pages[name]`, `select(name)` |
| `list` | `parent` | `instance` (scrolls, fills the room left), `clear()` |
| `bar` | `parent`, `label`, `value` (0 to 1), `text?`, `icon?`, `color?` | `set(value, text?)` |
| `text` | `parent`, `text`, `style?` (`"title"`, `"heading"`, `"body"`, `"muted"`), `color?`, `align?` | `set(text, color?)` |
| `icon` | `parent`, `name`, `size?`, `color?` | the `ImageLabel` |
| `toast` | `text`, `good`, `silent?` | nothing |

Icons: scrap cloth wood wire battery water food medkit flashlight crowbar wrench hammer key fuse map backpack lock warning check cross arrow plus gear heart stamina eye noise elevator skull clock player. They are [Lucide](https://lucide.dev/license) icons (ISC and MIT) from `latte-soft/lucide-icons`; keep that notice in the game's credits. Lucide has no crowbar, so `crowbar` draws a pickaxe.

## What a screen or window already does

One is open at a time. While open: the player stands still, other prompts and the chat are off, the HUD is hidden, and Close, Q, Backspace, gamepad B or dying closes it. Arrows or WASD move a cursor and Return or Space presses. Put a button that must stay visible after the `list`, not inside it. On a phone about 170 logical pixels are left under the header and tabs, so put long content in a `list`.

## Restyle

`src/shared/core/ui/Theme.luau` holds every color, font, text size, spacing, corner radius and sound. Change it there; don't set colors on the parts.

## Look at it

`make playtest PLAY=ui-gallery` shows every part on desktop and phone. The gallery (`client/core/gallery`) starts only when `workspace:GetAttribute("UIGallery")` is true.
