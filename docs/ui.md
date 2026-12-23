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
| Your own drawing that reacts and clicks like a button | `UI.wrap` |

## A station that lists items and crafts one

The part is a flat `Part` on the object, its Front face toward the player (8 x 4.5 studs reads best). The server checks and applies the craft; the client only asks.

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.Parent.core.ui)

local part = workspace:WaitForChild("WorkbenchScreen") :: BasePart
local craft = ReplicatedStorage:WaitForChild("CraftRequest") :: RemoteEvent
local screen = UI.screen({ part = part, title = "Workbench", prompt = "Workbench" })
local list = UI.list({ parent = screen.body })

UI.text({ parent = list.body, text = "RECIPES", kind = "heading" })
local medkit = UI.row({
	parent = list.body,
	icon = "medkit",
	title = "Medkit",
	subtitle = "2 cloth, 1 water",
	button = {
		text = "Craft",
		kind = "primary",
		onClick = function()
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

## How every part works

- One table in, one handle out: `{ instance, set, destroy, ... }`. `set` takes the same options, all optional, and changes only those given.
- `false` means none: `disabled = missing or false`, `icon = false`.
- Parts stack in creation order; `order` overrides it. Every part also takes `name` (for playtests), `order`, `visible`.
- `make typecheck` rejects a misspelled option at the exact word.
- A game's own component is a function that calls `UI.row` or `UI.wrap` and returns the handle.

## Events

`onClick`, `onHover`, `onLeave`, `onPress`, `onRelease`, `onFocus`, `onBlur`, `onDeny` (clicked while disabled), on buttons, rows and `wrap`. Screens and windows have `onOpen` and `onClose`, tabs `onChange(name)`, texts and bars `onHover` and `onLeave`. A handler gets the part's handle and may ignore it, so `onClick = window.open` works. One function per event. Touch never hovers. With a mouse, don't rely on the order between `onClick` and `onRelease`.

```lua
UI.button({
	parent = body,
	text = "Buy",
	onClick = buy,
	onHover = function(self)
		self.set({ text = "Buy for 20" })
	end,
})
```

## Parts

| Part | Options (besides `parent`) | Handle |
|---|---|---|
| `screen` | `part`, `title`, `hint?`, `prompt?`, `header?`, `skin?` (no `parent`) | `body`, `open`, `close`, `isOpen` |
| `window` | `title`, `hint?`, `header?`, `skin?` (no `parent`) | the same as `screen` |
| `hud` | `place`: `"top"`, `"topRight"` or `"bottom"`, `skin?` (no `parent`) | `body` |
| `button` | `text`, `onClick`, `key?` (a HUD button needs one: first person locks the mouse), `kind?` (`"primary"`, `"normal"`, `"danger"`), `icon?`, `disabled?` (the reason, shown), `selected?`, `sound?`, `before?`, `after?`, `content?` | `state` |
| `row` | `title`, `subtitle?`, `icon?`, `right?` or `button?`, `onClick?` (the whole row), `disabled?`, `before?`, `after?`, `below?` | `button`, `state` |
| `text` | `text`, `kind?` (`"title"`, `"heading"`, `"body"`, `"muted"`, `"value"`), `color?`, `align?` | |
| `icon` | `icon`, `size?`, `color?` | |
| `bar` | `label`, `value` (0 to 1), `text?`, `icon?`, `color?` | |
| `slots` | `items` (`{ icon, name, amount?, selected?, disabled? }`), `capacity?`, `onClick?(item, index)`, `onHover?`, `onLeave?` | |
| `tabs` | `tabs` (`{ name, icon? }`), `selected?`, `onChange?` | `pages[name]`, `selected()` |
| `list` | | `body` (scrolls, fills the room left), `clear` |
| `each` | `items`, `key`, `part`, `props` | |
| `toast` | `text`, `good`, `silent?` (no `parent`) | nothing |
| `wrap` | `instance` (yours), `draw?(state)`, `disabled?`, `selected?`, `onClick?` (no `parent`) | `button`, `state` |
| `action` | `name`, `look` (`label?`, `icon?`, `key?`, `pad?`, `color?`, `at?`, `keyboard?`), `onClick`, `onDown?`, `onUp?` (no `parent`): a round button by the jump button on touch; with a keyboard, a small key hint (`keyboard = "button"` for the round one, `"none"` for nothing) | `show`, `lit`, `destroy` |

`before`, `after`, `below` and `header` add to a part and `content` replaces a button's icon and text. Each is a function that receives an empty frame; give what goes in offset sizes.

## Lists that change

```lua
local rows = UI.each({
	parent = list.body,
	items = stock,
	key = function(item: Stock)
		return item.name
	end,
	part = UI.row,
	props = function(item: Stock, parent: Instance): UI.RowProps
		return { parent = parent, title = item.name, right = `{item.count}` }
	end,
})
rows.set({ items = newStock })
```

A part whose key stays is kept, with its hover and focus. Write the result type of `props` (`: UI.RowProps`), or `make typecheck` fails.

Icons: a kit name (scrap cloth wood wire battery water food medkit flashlight crowbar wrench hammer key fuse map backpack lock warning check cross arrow plus gear heart stamina eye noise elevator skull clock player), any [Lucide](https://lucide.dev/icons) name such as `"flame"`, an asset id, a piece of a sheet (`{ image, offset, size }`), or a name added with `UI.addIcons`. Lucide is ISC and MIT from `latte-soft/lucide-icons`; keep that notice in the game's credits.

## Change the look

The game's skin is in `src/client/core/look/init.luau`: uncomment a token to recolor, resize or restyle everything. One part changes with `look`, such as `look = { fill = Color3.new(1, 0, 0), hover = { lighten = 0.1 } }`. `glow = color` puts a halo around letters. A screen, window or HUD wears another skin with `skin = mySkin`.

A skin is tokens, styles by name (`button`, `primary`, `row`, `tab`, `panel`, `header`, …, see the `Styles` type), motion, sounds and icons. `decorate` adds your own instances to a part:

```lua
local elegant = UI.skin({
	name = "Elegant",
	tokens = { radius = 2, heading = Font.fromEnum(Enum.Font.Garamond) },
	styles = function(t: UI.Tokens): UI.Styles
		return {
			button = {
				hover = { offset = Vector2.new(0, -1) },
				decorate = function(canvas)
					local line = Instance.new("Frame")
					line.BorderSizePixel = 0
					line.BackgroundColor3 = t.accent
					line.AnchorPoint = Vector2.new(0.5, 1)
					line.Position = UDim2.new(0.5, 0, 1, -5)
					line.Size = UDim2.fromOffset(0, 1)
					line.Parent = canvas.back
					canvas.draw(function(state)
						canvas.tween(line, { Size = UDim2.new(if state.hover or state.focused then 0.8 else 0.2, 0, 0, 1) })
					end)
				end,
			},
		}
	end,
})
```

Write the `: UI.Styles` result type, or Luau can't tell what `canvas` is. `client/core/gallery/skins` holds three whole skins to copy.

## What a screen or window already does

One is open at a time. While open: the player stands still, other prompts and the chat are off, the HUD is hidden, and Close, Q, Backspace, gamepad B or dying closes it. Arrows or WASD move a cursor and Return or Space presses. Put a button that must stay visible after the `list`, not inside it. On a phone about 170 logical pixels are left under the header and tabs, so put long content in a `list`.

## Look at it

`make playtest PLAY=ui-gallery` shows every part, `ui-skins` the same screen in three skins and `ui-events` every event. The gallery (`client/core/gallery`) starts only when `workspace:GetAttribute("UIGallery")` is true.
